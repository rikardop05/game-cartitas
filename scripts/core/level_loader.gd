class_name LevelLoader
extends RefCounted

# Each attempt at a difficulty level draws a fresh base seed (a new, still
# solvable board per retry). Tests and tools set this to reproduce the
# profile's fixed seed instead.
static var deterministic := false

# Test seam (W3.6): when true the parametric generator is treated as having failed, so the
# fallback board is the one returned.
static var simulate_generation_failure := false

static func level_path(level_id) -> String:
	return "res://levels/level_%s.json" % str(level_id)

static func level_exists(level_id) -> bool:
	return FileAccess.file_exists(level_path(level_id))

# board_size = the Board's real envelope (LevelLayout board_inner, Design Size px). orientation_hint
# (1 portrait / 0 landscape / -1 infer from the shape) matters only for the card-size target.
static func load_level(level_id, board_size: Vector2 = Vector2.ZERO, orientation_hint: int = -1) -> Dictionary:
	return load_file(level_path(level_id), board_size, orientation_hint)

# The first-run tutorial board (W4.1). Not named level_*.json, so it never shows up in
# load_all_level_ids() (map, Endless unlock, Collection).
const TUTORIAL_PATH := "res://levels/tutorial.json"

static func load_file(path: String, board_size: Vector2 = Vector2.ZERO, orientation_hint: int = -1) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "level not found: %s" % path}
	var f := FileAccess.open(path, FileAccess.READ)
	var text := f.get_as_text()
	var data = JSON.parse_string(text)
	if not (data is Dictionary):
		return {"error": "invalid JSON in %s" % path}
	return resolve(data, board_size, orientation_hint)

static func resolve(level: Dictionary, board_size: Vector2 = Vector2.ZERO, orientation_hint: int = -1) -> Dictionary:
	var deck_pool := _deck_pool(level)
	if level.has("difficulty") or level.get("profile") is Dictionary:
		return _resolve_from_difficulty(level, deck_pool, board_size, orientation_hint)
	if not level.has("layout"):
		var out := level.duplicate(true)
		var mechanics := _mechanics_of(level)
		if mechanics.has_joker() or mechanics.has_veil() or mechanics.has_locks():
			if not (out.get("cards", null) is Array):
				return {"error": "level %s: mechanics need explicit cards" % str(level.get("id", ""))}
			var applied := LevelMechanicsApplier.apply(out["cards"], mechanics, int(level.get("seed", 1)), deck_pool, float(level.get("card_size", 48.0)))
			if not bool(applied.get("ok", false)):
				return {"error": "level %s: %s" % [str(level.get("id", "")), str(applied.get("reason", "mechanics failed"))]}
			out["cards"] = applied["cards"]
		_assign_shuffled_decks(out, deck_pool)
		return out
	var layout: Dictionary = level["layout"]
	var mechanics := _mechanics_of(level)
	var types: Array = []
	for t in layout.get("types", []):
		types.append(str(t))
	var count := int(layout.get("count", 3))
	var params := layout.duplicate()
	if board_size.x > 0.0 and board_size.y > 0.0:
		params["width"] = board_size.x
		params["height"] = board_size.y
	var base_seed := int(layout.get("seed", 1))
	if bool(layout.get("randomize_per_attempt", true)):
		var seed_rng := RandomNumberGenerator.new()
		seed_rng.randomize()
		base_seed = seed_rng.randi()
	var max_attempts := maxi(1, int(layout.get("max_generation_attempts", 60)))
	for attempt in max_attempts:
		params["seed"] = base_seed + attempt
		var candidate := level.duplicate(true)
		candidate.erase("layout")
		candidate["cards"] = LayoutGenerator.generate(types, count, params)
		candidate["board_width"] = float(params.get("width", 240))
		candidate["board_height"] = float(params.get("height", 200))
		candidate["card_size"] = float(params.get("card_size", LayoutGenerator.CARD))
		if mechanics.has_joker() or mechanics.has_veil() or mechanics.has_locks():
			var applied := LevelMechanicsApplier.apply(candidate["cards"], mechanics, int(params["seed"]), deck_pool, float(candidate["card_size"]))
			if not bool(applied.get("ok", false)):
				continue
			candidate["cards"] = applied["cards"]
		_assign_shuffled_decks(candidate, deck_pool)
		if SolvabilityChecker.is_solvable(candidate):
			return candidate
	push_warning("level %s: no solvable layout after %d attempts" % [str(level.get("id", "")), max_attempts])
	return {"error": "no solvable layout for level %s after %d attempts" % [str(level.get("id", "")), max_attempts]}

static func _mechanics_of(level: Dictionary) -> LevelMechanics:
	var raw = level.get("mechanics", {})
	return LevelMechanics.from_dict(raw) if raw is Dictionary else LevelMechanics.new()

static func _resolve_from_difficulty(level: Dictionary, deck_pool: Array, board_size: Vector2, orientation_hint: int = -1) -> Dictionary:
	var difficulty := int(level.get("difficulty", 0))
	var mechanics := _mechanics_of(level)
	# board_size is the Board's REAL envelope (LevelLayout board_inner, Design Size px); the base
	# grid / layers / layer_ratio are derived from it. Vector2.ZERO = the canonical landscape one.
	var envelope := BoardEnvelope.from_board_size(board_size, orientation_hint)
	var config: LevelConfig
	if level.get("profile") is Dictionary:
		# An inline DifficultyProfile row carried by the data file itself (the tutorial board):
		# same pipeline and guardrails, no new row keyed by a Level number.
		config = LevelConfig.create(level["profile"])
		config.apply_envelope(envelope)
	else:
		config = DifficultyProfile.for_level(difficulty, envelope)
	if config == null:
		return {"error": "no difficulty profile for level %d" % difficulty}
	config.with_deck(deck_pool)
	if not deterministic and bool(level.get("randomize_per_attempt", true)):
		var seed_rng := RandomNumberGenerator.new()
		seed_rng.randomize()
		config.seed = seed_rng.randi_range(1, 1 << 30)
	var validation := config.validate()
	if not validation["valid"]:
		return {"error": "difficulty config invalid: %s" % "; ".join(validation["errors"])}
	var base_attempts := maxi(1, int(level.get("max_generation_attempts", config.max_attempts)))
	var clearing_capacity := maxi(1, int(level.get("clearing_capacity", 7)))
	var started := Time.get_ticks_msec()
	var result: Dictionary = {}
	for retry_round in 4:
		if simulate_generation_failure:
			result = {"ok": false}
			break
		config.max_attempts = base_attempts * (retry_round + 1)
		result = config.generate(board_size, mechanics, clearing_capacity)
		if result["ok"]:
			break
		push_warning("difficulty %d: round %d failed (%d attempts)" % [difficulty, retry_round + 1, config.max_attempts])
	if not result["ok"]:
		# W3.6: never an error in front of the player. The same config (types, counts, decks) is laid out
		# as a plain one-layer board, proven solvable like any other (LevelBoardFallback).
		push_warning("difficulty %d: generation failed after %d attempts, using the fallback board" % [difficulty, config.max_attempts])
		result = LevelBoardFallback.generate(config, board_size, mechanics, clearing_capacity)
	if not result["ok"]:
		push_error("difficulty %d: could not generate a solvable board after %d attempts" % [difficulty, config.max_attempts])
		return {"error": "could not generate a solvable board for difficulty %d after %d attempts" % [difficulty, config.max_attempts]}
	var elapsed_ms := Time.get_ticks_msec() - started
	var out := level.duplicate(true)
	out.erase("difficulty")
	out.erase("layout")
	out["cards"] = result["cards"]
	out["board_width"] = float(result["board_width"])
	out["board_height"] = float(result["board_height"])
	out["card_size"] = config.card_size
	var metrics: Dictionary = result["metrics"]
	metrics["generation_time_ms"] = elapsed_ms
	metrics["clearing_capacity"] = int(level.get("clearing_capacity", 7))
	out["generation_metrics"] = metrics
	_assign_deterministic_decks(out, deck_pool, int(metrics.get("seed_used", config.seed)))
	return out

static func _deck_pool(level: Dictionary) -> Array:
	var pool: Array = []
	if level.has("deck"):
		for t in level["deck"]:
			pool.append(str(t))
	else:
		for t in level.get("deck_a", []):
			pool.append(str(t))
		for t in level.get("deck_b", []):
			pool.append(str(t))
	return pool

static func _assign_shuffled_decks(level: Dictionary, pool: Array) -> void:
	var p := pool.duplicate()
	_shuffle(p)
	var half := int(ceil(p.size() / 2.0))
	level["deck_a"] = p.slice(0, half)
	level["deck_b"] = p.slice(half)

static func _assign_deterministic_decks(level: Dictionary, pool: Array, seed: int) -> void:
	# Same split LevelBoardGenerator used for the solvability check, so the
	# returned level matches what was proven solvable.
	var decks := LevelBoardGenerator.split_decks(pool, seed)
	level["deck_a"] = decks["deck_a"]
	level["deck_b"] = decks["deck_b"]


static func _shuffle(arr: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

# Card background themes the Collection art provides (assets/ui/collection/backgrounds/card_bg_<theme>.png).
const CARD_BACKGROUNDS := ["forest", "arcane", "kingdom"]

# Normalised Hero Card of a Level dict: {"id","hero","art","bg"} or {} when absent/malformed.
# "bg" is optional card-background theme (one of CARD_BACKGROUNDS); "" = none (painted fallback).
static func hero_card_of(level: Dictionary) -> Dictionary:
	var raw = level.get("hero_card", null)
	if not (raw is Dictionary):
		return {}
	return {
		"id": str(raw.get("id", "")),
		"hero": str(raw.get("hero", "")),
		"art": str(raw.get("art", "")),
		"bg": str(raw.get("bg", "")),
	}

# Raw JSON of a Level without generating a board (cheap; used for metadata).
static func read_level_file(level_id) -> Dictionary:
	var path := level_path(level_id)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else {}

static func hero_card_for_level(level_id) -> Dictionary:
	return hero_card_of(read_level_file(level_id))

# {level_id: hero_card} for every shipped Level that defines one, in Level order.
static func hero_cards_by_level() -> Dictionary:
	var out := {}
	for id in load_all_level_ids():
		var card := hero_card_for_level(id)
		if not card.is_empty():
			out[str(id)] = card
	return out

static func load_all_level_ids() -> Array:
	var dir := DirAccess.open("res://levels")
	var ids: Array = []
	if dir:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if fname.begins_with("level_") and fname.ends_with(".json"):
				ids.append(fname.trim_prefix("level_").trim_suffix(".json"))
			fname = dir.get_next()
		dir.list_dir_end()
	ids.sort_custom(func(a, b): return int(a) < int(b))
	return ids
