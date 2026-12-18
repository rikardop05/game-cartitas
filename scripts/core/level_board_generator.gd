class_name LevelBoardGenerator
extends RefCounted

# Generator for the board of every parametric Level and Endless round: maps a
# LevelConfig (DifficultyProfile row) to a BoardSpec, builds the board with
# BoardPipeline (full-card base, upper layers scattered on a quarter-card lattice,
# pyramidal counts, one shared blocking rule) and keeps the
# fairness guarantees on top:
#  - every returned board is solvable WITH the level's Support Decks and a power
#    stock (SolvabilityChecker); an unsolvable board is never returned;
#  - boards whose share of free cards at the start lies inside the profile's
#    [free_ratio_min, free_ratio_max] band are preferred; if none is found within
#    max_attempts, the solvable board closest to free_ratio is returned instead
#    (flagged by free_ratio_ok=false).
# Attempt i uses geometry seed config.seed + i; the symbol seed and the deck
# split derive from that same attempt seed, so one seed reproduces the level.

const SYMBOL_SEED_MIX := 0x2545F491
const SYMBOL_SEED_ADD := 0x1B873593
const CLEARING_CAPACITY := 7
## Landscape frame coverage: valid boards covering at least FILL_GATE of the frame on both axes are
## taken at once; otherwise the best of the first FILL_TRIES valid boards.
const FILL_GATE := 0.93
const FILL_TRIES := 6
const FILL_TRIES_SMALL := 30
## Largest empty rectangle allowed in the frame, as a share of the frame (no big holes).
const HOLE_MAX := 0.12
## Share of the derived card a board may lose to span steering before the plain growth is tried.
const CARD_SHORTFALL_MAX := 0.02
const SMALL_BOARD_CARDS := 60
## A handful of cards (L1) is the hardest to spread without holes and the cheapest to retry (~7 ms).
const TINY_BOARD_CARDS := 20
const FILL_TRIES_TINY := 90
## Group hops (BoardSpread.refine) one generation may spend in total, and per tried board.
const LONE_REACH := 0.45  # neighbour reach used while generating (the gate checks 0.5: a margin)
const REFINE_STEPS := 1000
const REFINE_STEPS_PER_TRY := 200
const SPAN_ATTEMPTS := 20  # attempts with span steering before the plain growth takes over
const FRAME_INSET := 4.0  # 2 * the renderer's BOARD_PAD
# Small process-wide cache of BoardPipeline results: Levels sharing a DifficultyProfile row
# (and therefore a seed/spec) reuse the same base board instead of regenerating its geometry.
# Specs are immutable inputs; callers only read cards/metrics. Bounded to keep memory flat.
const PIPELINE_CACHE_MAX := 64
static var _pipeline_cache: Dictionary = {}
static var _pipeline_cache_order: Array = []

# Returns {"cards", "metrics", "ok", "board_width", "board_height"}. Cards are
# [{id, type, x, y, layer}] on the quarter-card lattice, cropped so the board touches
# (0, 0); board_width/board_height are the occupied size. On failure only
# {"cards": [], "metrics": {...status "failed"}, "ok": false}.
# The geometry (grid, layers, ratio) comes from the config, already derived from the Board's
# envelope (LevelConfig.apply_envelope); board_size only feeds the fit metrics.
static func generate(config: LevelConfig, board_size: Vector2 = Vector2.ZERO, mechanics: LevelMechanics = null, clearing_capacity: int = CLEARING_CAPACITY) -> Dictionary:
	var best: Dictionary = {}
	var best_gap := INF
	var frame := _fill_frame(config)
	var best_fill: Dictionary = {}
	var best_fill_value := -1.0
	var fill_tries := 0
	var span_ok := true
	var baseline_card := 0.0  # best rendered card among the valid boards so far
	var refine_budget := REFINE_STEPS  # group hops left for the whole generation (deterministic cost bound)
	for attempt in config.max_attempts:
		var seed_used := config.seed + attempt
		var spec := config.build_spec(seed_used, symbol_seed_for(seed_used))
		# Span steering is tried first; boards it cannot build (tiny bases) fall back to the plain growth.
		# The first valid board is plain (the card size the grid renders at, a baseline); span steering
		# follows only while it does not cost card size against that baseline.
		spec.span = spec.span and span_ok and baseline_card > 0.0 and attempt < SPAN_ATTEMPTS
		var built := _generate_pipeline_cached(spec)
		if not built.ok:
			continue
		var board := _export_board(built.cards, config.card_size)
		var cards: Array = board["cards"]
		var free_ratio := float(built.metrics.get("free_cards", 0)) / float(cards.size())
		var in_band := free_ratio >= config.free_ratio_min and free_ratio <= config.free_ratio_max
		var gap := absf(free_ratio - config.free_ratio)
		if not in_band and gap >= best_gap:
			continue
		if mechanics != null and (mechanics.has_joker() or mechanics.has_veil() or mechanics.has_locks()):
			var applied := LevelMechanicsApplier.apply(cards, mechanics, seed_used, config.deck_types, config.card_size)
			if not bool(applied.get("ok", false)):
				continue
			cards = applied["cards"]
			board["cards"] = cards
		var needs_post_layout_check := mechanics != null and mechanics.has_invasion()
		if not needs_post_layout_check and not SolvabilityChecker.is_solvable(instantiate_level(config, cards, seed_used, mechanics, clearing_capacity)):
			continue
		var spread_factor := Vector2.ONE
		var hole := 0.0
		var isolated := 0
		if frame != Vector2.ZERO:
			# Space the card groups over the whole frame (relations stay identical, so the
			# solvability just checked still holds).
			# The pile is spread to the frame at the card it renders at WITHOUT the spread (never smaller:
			# a Level keeps the card size the plain pile gives and gets gaps instead), capped like the renderer.
			var ref_card := minf(config.envelope.card_cap(), config.card_size * minf(frame.x / float(board["width"]), frame.y / float(board["height"])))
			var target := frame * config.card_size / maxf(1.0, ref_card)
			var original_cards := cards
			var spread := BoardSpread.apply(cards, config.card_size, target)
			var judged := _judge(spread["cards"], float(spread["width"]), float(spread["height"]), config, frame)
			if cards.size() <= SMALL_BOARD_CARDS:
				# Sparse boards: groups on a regular grid spanning the frame, kept when it leaves fewer
				# holes / lone cards than the monotone spread.
				var grid := BoardSpread.layout_grid(cards, config.card_size, target)
				if grid["cards"] != cards:
					var grid_judged := _judge(grid["cards"], float(grid["width"]), float(grid["height"]), config, frame)
					if _flaw(grid_judged) < _flaw(judged) - 0.005:
						spread = grid
						judged = grid_judged
				# Still holes or lone cards: let the groups hop around the frame (bounded, deterministic budget).
				var stats := BoardSpread.group_stats(cards, config.card_size) if refine_budget > 0 else Vector2.ZERO
				var frame_cards := target.x * target.y / (config.card_size * config.card_size)
				# Only boards made of several small groups can be redistributed; a blob cannot.
				var promising := stats.x >= 5.0 and stats.y <= 0.25 * frame_cards
				if promising and refine_budget > 0 and (float(judged["hole"]) > HOLE_MAX - 0.02 or int(judged["isolated"]) > 0):
					var steps := mini(REFINE_STEPS_PER_TRY, refine_budget)
					var refined := BoardSpread.refine(spread["cards"], config.card_size, target, steps, HOLE_MAX - 0.04)
					refine_budget -= maxi(1, int(refined.get("steps", steps)))
					if refined["cards"] != spread["cards"]:
						var refined_judged := _judge(refined["cards"], float(refined["width"]), float(refined["height"]), config, frame)
						if _flaw(refined_judged) < _flaw(judged) - 0.002:
							spread = refined
							judged = refined_judged
			cards = spread["cards"]
			board["cards"] = cards
			board["width"] = float(spread["width"])
			board["height"] = float(spread["height"])
			spread_factor = spread["factor"]
			if spread["cards"] != original_cards:
				# Re-laid-out boards leave the base lattice even when their box keeps its size: a factor
				# of exactly 1 would claim they are still on it.
				spread_factor = spread_factor.max(Vector2(1.001, 1.001))
			hole =float(judged["hole"])
			isolated = int(judged["isolated"])
		if needs_post_layout_check:
			# Invasion placement uses the final board bounds, so check after the spread/grid layout.
			var check_level := instantiate_level(config, cards, seed_used, mechanics, clearing_capacity)
			check_level["board_width"] = float(board["width"])
			check_level["board_height"] = float(board["height"])
			check_level["card_size"] = config.card_size
			if not SolvabilityChecker.is_solvable(check_level):
				continue
		var result := {
			"cards": cards,
			"metrics": _metrics(config, built.metrics, board, attempt + 1, seed_used, free_ratio, in_band, board_size),
			"ok": true,
			"board_width": float(board["width"]),
			"board_height": float(board["height"]),
		}
		if in_band:
			if frame == Vector2.ZERO:
				return result
			# Landscape: the pile must cover the Board frame on both axes (no empty band). Keep
			# the best covering board and stop at the first one that covers enough, or after
			# FILL_TRIES valid boards (never fails: the best covering board is returned).
			var fill := _frame_fill(float(board["width"]), float(board["height"]), config.card_size, frame, config.envelope.card_cap())
			# The pile must also render at the card the derivation promised (spanning the whole grid can
			# shrink it): a shortfall turns span steering off for the next tries (plain growth).
			var rendered := minf(config.envelope.card_cap(), config.card_size * minf(frame.x / float(board["width"]), frame.y / float(board["height"])))
			var shortfall := maxf(0.0, (baseline_card - rendered) / baseline_card) if baseline_card > 0.0 else 0.0
			baseline_card = maxf(baseline_card, rendered)
			result["metrics"]["frame_fill"] = fill
			result["metrics"]["largest_hole"] = hole
			result["metrics"]["isolated_cards"] = isolated
			result["metrics"]["spread_factor"] = spread_factor
			if shortfall > CARD_SHORTFALL_MAX:
				span_ok = false
			elif fill >= FILL_GATE and hole <= HOLE_MAX and isolated == 0:
				return result
			fill_tries += 1
			var quality := fill - 2.0 * hole - 4.0 * shortfall - 0.1 * float(isolated)  # higher is better
			if quality > best_fill_value:
				best_fill_value = quality
				best_fill = result
			# Small boards are cheap to retry: they get more tries than the 100+ card ones.
			if fill_tries >= (FILL_TRIES_TINY if cards.size() <= TINY_BOARD_CARDS else (FILL_TRIES_SMALL if cards.size() <= SMALL_BOARD_CARDS else FILL_TRIES)):
				return best_fill
			continue
		# Solvable but outside the free_ratio band: keep as the fallback (never an
		# unsolvable board), flagged by free_ratio_ok=false.
		best = result
		best_gap = gap
	if not best_fill.is_empty():
		return best_fill
	if not best.is_empty():
		return best
	push_warning("difficulty %d: no solvable board within %d attempts" % [config.difficulty, config.max_attempts])
	return {
		"cards": [],
		"metrics": {"status": "failed", "attempts": config.max_attempts, "difficulty": config.difficulty},
		"ok": false,
	}

static func _spec_signature(spec: BoardSpec) -> String:
	return "%d|%.4f|%.4f|%.4f|%d|%.6f|%s|%.6f|%.6f|%.6f|%d|%d|%s|%s|%s|%s" % [
		spec.card_count, spec.card_size, spec.board_width, spec.board_height, spec.layers,
		spec.layer_ratio, str(spec.layer_counts), spec.aspect_target, spec.aspect_min,
		spec.aspect_max, spec.geometry_seed, spec.symbol_seed, str(spec.card_types),
		str(spec.type_counts), str(spec.dense), str(spec.span),
	]

static func _generate_pipeline_cached(spec: BoardSpec) -> BoardBuildResult:
	var key := _spec_signature(spec)
	if _pipeline_cache.has(key):
		return _pipeline_cache[key]
	var built := BoardPipeline.generate(spec)
	if _pipeline_cache_order.size() >= PIPELINE_CACHE_MAX:
		var oldest = _pipeline_cache_order.pop_front()
		_pipeline_cache.erase(oldest)
	_pipeline_cache[key] = built
	_pipeline_cache_order.append(key)
	return built

# Inner area the renderer fits the pile into (container - 2 * BOARD_PAD) for a landscape envelope;
# Vector2.ZERO = no frame check (portrait or no envelope).
static func _fill_frame(config: LevelConfig) -> Vector2:
	if config.envelope == null or not config.envelope.is_valid() or not BoardEnvelope.fill_enabled:
		return Vector2.ZERO
	# Snapped size: an envelope 1 px bigger must give the very same board (same signature).
	return config.envelope.snapped_size() - Vector2(FRAME_INSET, FRAME_INSET)

# Share of the frame the pile covers on its LESS covered axis once the renderer fits it (uniform
# scale, card capped at MAX_BOARD_CARD_PX). 1.0 = the pile spans the frame on both axes.
static func _frame_fill(width: float, height: float, card: float, frame: Vector2, cap: float) -> float:
	if width <= 0.0 or height <= 0.0 or card <= 0.0:
		return 1.0
	var fit := minf(frame.x / width, frame.y / height)
	# The card never renders above the cap: a small pile then covers less than the frame and the
	# generator keeps looking for (or spreads to) one that covers it.
	fit = minf(fit, cap / card)
	return minf(width * fit / frame.x, height * fit / frame.y)

# Holes of a laid-out pile as the renderer shows it: the pile centred in the frame at the card it
# renders at (capped), largest empty rectangle as a share of the FRAME, and the lone cards.
static func _judge(cards: Array, width: float, height: float, config: LevelConfig, frame: Vector2) -> Dictionary:
	var card := config.card_size
	if cards.is_empty() or width <= 0.0 or height <= 0.0:
		return {"hole": 0.0, "isolated": 0}
	var scale := minf(minf(frame.x / width, frame.y / height), config.envelope.card_cap() / card)
	var domain_size := frame / scale
	var domain := Rect2(-(domain_size - Vector2(width, height)) * 0.5, domain_size)
	return {
		"hole": BoardSpread.frame_hole(cards, card, domain),
		"isolated": BoardSpread.isolated_cards(cards, card, LONE_REACH),
	}

static func _flaw(judged: Dictionary) -> float:
	return float(judged["hole"]) + 0.1 * float(judged["isolated"])

static func symbol_seed_for(seed_used: int) -> int:
	return (seed_used * SYMBOL_SEED_MIX + SYMBOL_SEED_ADD) & 0x7FFFFFFF

# Deterministic Support Deck split: the copies of one type stay together in a single
# deck (so its pair can be drawn back to back to complete a trio with one board card),
# and whole type groups are dealt to the deck that is currently smaller. Seeded, so the
# generator's solvability check and LevelLoader always agree.
static func split_decks(pool: Array, seed_used: int) -> Dictionary:
	var counts := {}
	var types: Array = []
	for raw in pool:
		var t := str(raw)
		if not counts.has(t):
			types.append(t)
			counts[t] = 0
		counts[t] = int(counts[t]) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_used
	for i in range(types.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = types[i]
		types[i] = types[j]
		types[j] = tmp
	var deck_a: Array = []
	var deck_b: Array = []
	for t in types:
		var group: Array = []
		for _k in int(counts[t]):
			group.append(t)
		if deck_a.size() <= deck_b.size():
			deck_a.append_array(group)
		else:
			deck_b.append_array(group)
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = (seed_used * 2 + 1) & 0x7FFFFFFF
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = (seed_used * 2 + 2) & 0x7FFFFFFF
	return {"deck_a": _shuffle_no_adjacent(deck_a, rng_a), "deck_b": _shuffle_no_adjacent(deck_b, rng_b)}

# Seeded shuffle of one deck that never puts two equal types side by side when the
# counts allow it (two copies of a type spread through the deck). Retries with the same
# generator until a clean order comes out, so the result is deterministic.
static func _shuffle_no_adjacent(items: Array, rng: RandomNumberGenerator) -> Array:
	if items.size() <= 1:
		return items.duplicate()
	var pair_types: Array = []
	var only_pairs := true
	for raw in items:
		var t := str(raw)
		if not pair_types.has(t):
			pair_types.append(t)
	for t in pair_types:
		var n := 0
		for raw in items:
			if str(raw) == t:
				n += 1
		if n != 2:
			only_pairs = false
			break
	if only_pairs and pair_types.size() > 1:
		for i in range(pair_types.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = pair_types[i]
			pair_types[i] = pair_types[j]
			pair_types[j] = tmp
		var woven: Array = []
		for i in pair_types.size():
			woven.append(pair_types[i])
			if i > 0:
				woven.append(pair_types[i - 1])
		woven.append(pair_types[pair_types.size() - 1])
		return woven
	for _attempt in 64:
		var counts := {}
		var order: Array = []
		for raw in items:
			var t := str(raw)
			if not counts.has(t):
				order.append(t)
				counts[t] = 0
			counts[t] = int(counts[t]) + 1
		var out: Array = []
		var previous := ""
		var stuck := false
		while out.size() < items.size():
			var candidates: Array = []
			for t in order:
				if int(counts[t]) > 0 and t != previous:
					candidates.append(t)
			if candidates.is_empty():
				stuck = true
				break
			var pick := str(candidates[rng.randi_range(0, candidates.size() - 1)])
			out.append(pick)
			counts[pick] = int(counts[pick]) - 1
			previous = pick
		if not stuck:
			return out
	return items.duplicate()

static func instantiate_level(config: LevelConfig, cards: Array, seed_used: int, mechanics: LevelMechanics = null, clearing_capacity: int = CLEARING_CAPACITY) -> Dictionary:
	var decks := split_decks(config.deck_types, seed_used)
	var level := {
		"id": "generated",
		"seed": seed_used,
		"clearing_capacity": clearing_capacity,
		"time_thresholds": {"three_stars": 60, "two_stars": 120},
		"rewards": [],
		"cards": cards,
		"deck_a": decks["deck_a"],
		"deck_b": decks["deck_b"],
	}
	if mechanics != null and not mechanics.is_empty():
		level["mechanics"] = mechanics.to_dict()
	return level

# Pipeline cards -> level cards, shifted so the occupied box starts at (0, 0).
# The shift is a whole number of cards (the base lattice), so the upper layers stay
# on the quarter-card lattice.
static func _export_board(pipeline_cards: Array, card_size: float) -> Dictionary:
	var min_x := INF
	var min_y := INF
	var max_x := -INF
	var max_y := -INF
	for c in pipeline_cards:
		min_x = minf(min_x, float(c["x"]))
		min_y = minf(min_y, float(c["y"]))
		max_x = maxf(max_x, float(c["x"]))
		max_y = maxf(max_y, float(c["y"]))
	var cards: Array = []
	for c in pipeline_cards:
		cards.append({
			"id": str(c["id"]),
			"type": str(c["type"]),
			"x": _plain_number(float(c["x"]) - min_x),
			"y": _plain_number(float(c["y"]) - min_y),
			"layer": int(c["layer"]),
		})
	return {"cards": cards, "width": max_x - min_x + card_size, "height": max_y - min_y + card_size}

static func _plain_number(value: float):
	return int(round(value)) if is_equal_approx(value, round(value)) else value

static func _metrics(config: LevelConfig, pipeline_metrics: Dictionary, board: Dictionary, attempts: int, seed_used: int, free_ratio: float, in_band: bool, board_size: Vector2) -> Dictionary:
	var m := config.metrics()
	var size := Vector2(float(board["width"]), float(board["height"]))
	m["status"] = "ok"
	m["solvable"] = true
	m["generator"] = "board_pipeline"
	m["attempts"] = attempts
	m["seed_used"] = seed_used
	m["geometry_seed_used"] = seed_used
	m["symbol_seed_used"] = symbol_seed_for(seed_used)
	m["pipeline_attempts"] = int(pipeline_metrics.get("attempts", 1))
	m["free_ratio"] = free_ratio
	m["free_ratio_ok"] = in_band
	m["free_cards"] = int(pipeline_metrics.get("free_cards", 0))
	m["blocked_cards"] = int(pipeline_metrics.get("blocked_cards", 0))
	m["free_per_layer"] = pipeline_metrics.get("free_per_layer", [])
	m["run_ratio"] = float(pipeline_metrics.get("run_ratio", 0.0))
	m["longest_run"] = int(pipeline_metrics.get("longest_run", 0))
	m["cards_per_layer"] = pipeline_metrics.get("cards_per_layer", [])
	m["layer_count"] = int(pipeline_metrics.get("layer_count", config.layers))
	m["max_coverage"] = float(pipeline_metrics.get("max_coverage", 0.0))
	m["same_layer_overlaps"] = int(pipeline_metrics.get("same_layer_overlaps", 0))
	m["support_edge_count"] = int(pipeline_metrics.get("support_edge_count", 0))
	m["blocking_edge_count"] = int(pipeline_metrics.get("blocking_edge_count", 0))
	m["occupied_width"] = size.x
	m["occupied_height"] = size.y
	m["base_card_count"] = int(pipeline_metrics.get("base_card_count", 0))
	# The delivered board is the occupied box, so the fit flags describe the real
	# board (not the largest board the profile allows).
	m["min_card_px_portrait"] = config.envelope_card_size(LevelConfig.canonical_portrait_envelope(), size)
	m["min_card_px_landscape"] = config.envelope_card_size(LevelConfig.canonical_landscape_envelope(), size)
	m["fits_portrait"] = float(m["min_card_px_portrait"]) >= LevelConfig.MIN_CARD_SIZE_PX
	m["fits_landscape"] = float(m["min_card_px_landscape"]) >= LevelConfig.MIN_CARD_SIZE_PX
	if board_size.x > 0.0 and board_size.y > 0.0:
		m["available_board_size"] = board_size
		m["fit_scale"] = minf(board_size.x / size.x, board_size.y / size.y)
	if config.envelope != null:
		# Card size (design px) the delivered board gets in the envelope it was derived for.
		var env_size := config.envelope.size
		m["envelope_size"] = env_size
		m["envelope_orientation"] = config.envelope.orientation()
		m["envelope_signature"] = config.envelope.signature()
		m["envelope_card_px"] = config.envelope_card_size(env_size, size)
		m["envelope_min_card_px"] = config.envelope.min_card_px
		m["meets_min_card"] = float(m["envelope_card_px"]) >= config.envelope.min_card_px
		m["geometry_feasible"] = bool(config.derived.get("feasible", true))
		m["geometry_fallback"] = bool(config.derived.get("fallback", false))
	return m
