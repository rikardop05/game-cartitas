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

# Returns {"cards", "metrics", "ok", "board_width", "board_height"}. Cards are
# [{id, type, x, y, layer}] on the quarter-card lattice, cropped so the board touches
# (0, 0); board_width/board_height are the occupied size. On failure only
# {"cards": [], "metrics": {...status "failed"}, "ok": false}.
# The geometry (grid, layers, ratio) comes from the config, already derived from the Board's
# envelope (LevelConfig.apply_envelope); board_size only feeds the fit metrics.
static func generate(config: LevelConfig, board_size: Vector2 = Vector2.ZERO) -> Dictionary:
	var best: Dictionary = {}
	var best_gap := INF
	for attempt in config.max_attempts:
		var seed_used := config.seed + attempt
		var built := BoardPipeline.generate(config.build_spec(seed_used, symbol_seed_for(seed_used)))
		if not built.ok:
			continue
		var board := _export_board(built.cards, config.card_size)
		var cards: Array = board["cards"]
		var free_ratio := float(built.metrics.get("free_cards", 0)) / float(cards.size())
		var in_band := free_ratio >= config.free_ratio_min and free_ratio <= config.free_ratio_max
		var gap := absf(free_ratio - config.free_ratio)
		if not in_band and gap >= best_gap:
			continue
		if not SolvabilityChecker.is_solvable(instantiate_level(config, cards, seed_used)):
			continue
		var result := {
			"cards": cards,
			"metrics": _metrics(config, built.metrics, board, attempt + 1, seed_used, free_ratio, in_band, board_size),
			"ok": true,
			"board_width": float(board["width"]),
			"board_height": float(board["height"]),
		}
		if in_band:
			return result
		# Solvable but outside the free_ratio band: keep as the fallback (never an
		# unsolvable board), flagged by free_ratio_ok=false.
		best = result
		best_gap = gap
	if not best.is_empty():
		return best
	push_warning("difficulty %d: no solvable board within %d attempts" % [config.difficulty, config.max_attempts])
	return {
		"cards": [],
		"metrics": {"status": "failed", "attempts": config.max_attempts, "difficulty": config.difficulty},
		"ok": false,
	}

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

static func instantiate_level(config: LevelConfig, cards: Array, seed_used: int) -> Dictionary:
	var decks := split_decks(config.deck_types, seed_used)
	return {
		"id": "generated",
		"clearing_capacity": CLEARING_CAPACITY,
		"time_thresholds": {"three_stars": 60, "two_stars": 120},
		"rewards": [],
		"cards": cards,
		"deck_a": decks["deck_a"],
		"deck_b": decks["deck_b"],
	}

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
