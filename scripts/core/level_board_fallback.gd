class_name LevelBoardFallback
extends RefCounted

# W3.6: the safety net under LevelBoardGenerator. When every generation round fails, LevelLoader
# asks for this board instead of showing the player an error. It is built from the same LevelConfig
# (same board types, same counts, same Support Decks), so the Level keeps its cards and rules; only
# the shape is plain: ONE layer on the full-card lattice, nothing covered, every card free. That
# shape cannot be invalid (no overlaps, no unsupported card, strictly one layer) and the trio maths
# of the deck rule still holds, so SolvabilityChecker proves it like any other board.
#
# Deterministic: attempt i uses seed FALLBACK_SEED + i for the card order, so the same config always
# yields the same board. Nothing here looks at a Level number (ADR-0001): the behaviour follows
# the config only.

const FALLBACK_SEED := 90001
const MAX_ATTEMPTS := 40
const DEFAULT_ASPECT := 1.6

# Same result shape as LevelBoardGenerator.generate: {"ok", "cards", "board_width", "board_height",
# "metrics"}; "ok" is false only if no ordering of the cards could be proven solvable.
static func generate(config: LevelConfig, board_size: Vector2 = Vector2.ZERO, mechanics: LevelMechanics = null, clearing_capacity: int = LevelBoardGenerator.CLEARING_CAPACITY) -> Dictionary:
	var types := _type_list(config)
	var card_size := config.card_size
	var total := types.size()
	if total <= 0:
		return {"ok": false, "cards": [], "board_width": 0.0, "board_height": 0.0, "metrics": {"status": "failed", "generator": "flat_fallback"}}
	var aspect := DEFAULT_ASPECT
	if board_size.x > 0.0 and board_size.y > 0.0:
		aspect = clampf(board_size.x / board_size.y, 0.5, 2.5)
	var columns := clampi(ceili(sqrt(float(total) * aspect)), 1, total)
	var rows := ceili(float(total) / float(columns))
	for attempt in MAX_ATTEMPTS:
		var seed_used := FALLBACK_SEED + attempt
		var order := types.duplicate()
		_shuffle(order, seed_used)
		var cards: Array = []
		for i in total:
			cards.append({
				"id": "c%d" % (i + 1),
				"type": order[i],
				"x": int(round((i % columns) * card_size)),
				"y": int(round((i / columns) * card_size)),
				"layer": 0,
			})
		if mechanics != null and (mechanics.has_joker() or mechanics.has_veil() or mechanics.has_locks()):
			var applied := LevelMechanicsApplier.apply(cards, mechanics, seed_used, config.deck_types, config.card_size)
			if not bool(applied.get("ok", false)):
				continue
			cards = applied["cards"]
		var check_level := LevelBoardGenerator.instantiate_level(config, cards, seed_used, mechanics, clearing_capacity)
		check_level["board_width"] = float(columns) * card_size
		check_level["board_height"] = float(rows) * card_size
		check_level["card_size"] = card_size
		if not SolvabilityChecker.is_solvable(check_level):
			continue
		var metrics := config.metrics()
		metrics["status"] = "ok"
		metrics["solvable"] = true
		metrics["generator"] = "flat_fallback"
		metrics["fallback"] = true
		metrics["attempts"] = attempt + 1
		metrics["seed_used"] = seed_used
		metrics["layers"] = 1
		return {
			"ok": true,
			"cards": cards,
			"board_width": float(columns) * card_size,
			"board_height": float(rows) * card_size,
			"metrics": metrics,
		}
	return {"ok": false, "cards": [], "board_width": 0.0, "board_height": 0.0, "metrics": {"status": "failed", "generator": "flat_fallback"}}

# The board's card types with their copies: the explicit per-type counts of the config, else the
# trios dealt to the board types in turn (as BoardPipeline assigns symbols).
static func _type_list(config: LevelConfig) -> Array:
	var out: Array = []
	if not config.board_counts.is_empty():
		for t in config.board_types:
			for _copy in int(config.board_counts.get(t, 0)):
				out.append(t)
		return out
	if config.board_types.is_empty():
		return out
	for trio in config.board_cards() / 3:
		var t: String = config.board_types[trio % config.board_types.size()]
		for _copy in 3:
			out.append(t)
	return out

static func _shuffle(items: Array, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp
