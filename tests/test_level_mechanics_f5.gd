extends RefCounted

# F5a: Gust (vendaval) + Invasion in the domain, solver, generator and validator.

func _thresholds() -> Dictionary:
	return {"three_stars": 60, "two_stars": 120}

func _card(card_id: String, card_type: String, x: float, y: float = 0.0, layer: int = 0) -> Dictionary:
	return {"id": card_id, "type": card_type, "x": x, "y": y, "layer": layer}

func _level(cards: Array, mechanics = null, deck_a: Array = [], deck_b: Array = [], board_width: float = 0.0, board_height: float = 0.0, seed: int = 4242) -> Dictionary:
	var level := {
		"id": "f5",
		"seed": seed,
		"clearing_capacity": 7,
		"board_width": board_width,
		"board_height": board_height,
		"card_size": 48.0,
		"cards": cards,
		"deck_a": deck_a,
		"deck_b": deck_b,
		"time_thresholds": _thresholds(),
		"rewards": [],
	}
	if mechanics != null:
		level["mechanics"] = mechanics
	return level

func _free_distinct_cards(count: int) -> Array:
	var types := ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem", "cat_mage"]
	var cards: Array = []
	for i in mini(count, types.size()):
		cards.append(_card("c_%s" % types[i], types[i], i * 48.0))
	return cards

# --- Gust ---------------------------------------------------------------------------------------

func test_gust_determinism_counter_and_reveal_state() -> void:
	var mechanics := {"gust": {"every": 2, "veil": 2}}
	var cards := _free_distinct_cards(10)
	var g1 := GameController.new()
	g1.start_level(_level(cards, mechanics, [], [], 480, 48, 4242))
	Assert.equals(g1.get_game_state().get("moves_until_gust", -1), 2, "counter starts at every")
	Assert.is_false(bool(g1.get_game_state().get("gust_next", true)), "not next at start")
	var g2 := GameController.new()
	g2.start_level(_level(cards, mechanics, [], [], 480, 48, 4242))
	var r1 := g1.select_card("c_cat")
	Assert.is_false(r1["gust_fired"], "no gust on move 1 of 2")
	Assert.equals(r1.get("moves_until_gust", -1), 1, "counter decrements")
	Assert.is_true(r1.get("gust_next", false), "next game flag pulses")
	Assert.is_true((r1.get("gust_veiled_ids", []) as Array).is_empty(), "no cards veiled before firing")
	g2.select_card("c_cat")
	var r2 := g1.select_card("c_wolf")
	var r2b := g2.select_card("c_wolf")
	Assert.is_true(r2["gust_fired"], "gust fires on move every=2")
	Assert.equals((r2.get("gust_veiled_ids", []) as Array).size(), 2, "gust re-veils K cards")
	Assert.equals(r2b.get("gust_veiled_ids", []), r2.get("gust_veiled_ids", []), "same seed + gust number gives the same result")
	Assert.equals(r2.get("moves_until_gust", -1), 2, "counter resets after firing")
	Assert.is_false(r2.get("gust_next", true), "not next right after firing")
	var veiled_types := {}
	for raw_id in r2["gust_veiled_ids"]:
		var card := g1.board.get_card(str(raw_id))
		Assert.is_true(card != null, "gust veiled id exists")
		Assert.is_true(card.veiled, "gust sets veiled")
		Assert.is_true(card.blind, "gust sets blind (I-9)")
		Assert.equals(card.state, Card.State.AVAILABLE, "gust only re-veils free cards")
		veiled_types[card.type] = true
	Assert.equals(veiled_types.size(), 2, "gust never picks two cards of the same type")
	var state := g1.get_game_state()
	Assert.equals(state.get("moves_until_gust", -1), 2, "state exposes moves_until_gust")
	Assert.equals(g1.snapshot().moves_until_gust, 2, "snapshot exposes moves_until_gust")
	# A gust-veiled card reveals on entering the zone and Undo returns it revealed.
	var target_id := str(r2["gust_veiled_ids"][0])
	g1.powers.counts["undo"] = 1
	var pick := g1.select_card(target_id)
	Assert.is_true((pick.get("revealed_ids", []) as Array).has(target_id), "gust-blind card reveals entering the zone")
	Assert.is_false(g1.board.get_card(target_id).veiled, "revealed in zone")
	g1.use_undo()
	var back := g1.board.get_card(target_id)
	Assert.is_false(back.veiled, "Undo returns gust-blind card revealed")
	Assert.is_false(back.blind, "Undo clears blind too")

func test_gust_counter_derived_from_history_and_undo_does_not_undo_event() -> void:
	var mechanics := {"gust": {"every": 2, "veil": 1}}
	var cards := _free_distinct_cards(6)
	var g := GameController.new()
	g.start_level(_level(cards, mechanics, [], [], 288, 48, 777), {"undo": 2})
	var r := g.select_card("c_cat")
	Assert.equals(r.get("moves_until_gust", -1), 1, "one card play")
	var undo1 := g.use_undo()
	Assert.equals(undo1.get("moves_until_gust", -1), 2, "Undo moves the counter back one")
	Assert.is_false(undo1.get("gust_fired", true), "Undo does not fire a gust")
	Assert.equals(g.get_game_state().get("moves_until_gust", -1), 2, "state counter also goes back")
	g.select_card("c_cat")
	var fired := g.select_card("c_wolf")
	Assert.is_true(fired["gust_fired"], "gust fires after two effective card plays")
	var veiled_id := str((fired["gust_veiled_ids"] as Array)[0])
	Assert.is_true(g.board.get_card(veiled_id).veiled, "card veiled by gust")
	var undo2 := g.use_undo()
	Assert.equals(undo2.get("moves_until_gust", -1), 1, "Undo after gust moves the counter back one")
	Assert.is_false(undo2.get("gust_fired", true), "Undo itself is not a card play")
	Assert.is_true(g.board.get_card(veiled_id).veiled, "Undo does not undo a gust that already occurred")
	Assert.is_true(g.board.get_card(veiled_id).blind, "gust blind flag stays")

func test_gust_never_duplicates_free_blind_type() -> void:
	var cards := [
		_card("cat1", "cat", 0), _card("cat2", "cat", 48),
		_card("owl1", "owl", 96), _card("owl2", "owl", 144),
		_card("wolf", "wolf", 192), _card("whale", "whale", 240),
		_card("mouse", "mouse", 288),
	]
	cards[2]["veiled"] = true
	cards[2]["blind"] = true
	var level := _level(cards, {"gust": {"every": 1, "veil": 2}}, [], [], 336, 48, 55)
	var g := GameController.new()
	g.start_level(level)
	var r := g.select_card("mouse")
	Assert.is_true(r["gust_fired"], "every=1 fires on first card play")
	var veiled_ids: Array = r.get("gust_veiled_ids", [])
	Assert.is_true(veiled_ids.size() <= 2, "at most K cards")
	var new_types := {}
	for raw_id in veiled_ids:
		var c := g.board.get_card(str(raw_id))
		Assert.is_false(new_types.has(c.type), "gust does not pick two cards of one type")
		new_types[c.type] = true
		Assert.not_equals(c.id, "owl2", "existing free blind owl's type is not picked again")
	Assert.is_false(g.board.get_card("owl2").veiled, "second free owl stays un-veiled")
	var free_blind_types := {}
	for card in g.board.cards:
		if card.location == Card.Location.BOARD and not card.is_removed() and card.state == Card.State.AVAILABLE and card.blind:
			Assert.is_false(free_blind_types.has(card.type), "never two free blind cards of the same type (%s)" % card.type)
			free_blind_types[card.type] = true

# --- Invasion -----------------------------------------------------------------------------------

func _invasion_level(seed: int, deck_a: Array, deck_b: Array, every: int = 2) -> Dictionary:
	var cards := [
		_card("g", "gem", 0), _card("h", "heart", 48),
		_card("l", "leaf", 96), _card("d", "duck", 144),
		_card("wh", "whale", 192), _card("m", "mouse", 240),
		_card("f", "frog", 288), _card("b", "boar", 336),
	]
	return _level(cards, {"invasion": {"every": every}}, deck_a, deck_b, 384, 48, seed)

func _next_available_id(g: GameController, exclude: Array) -> String:
	for card in g.board.cards:
		if card.location != Card.Location.BOARD or card.is_removed():
			continue
		if card.state != Card.State.AVAILABLE or card.is_locked():
			continue
		if exclude.has(card.id):
			continue
		return card.id
	return ""

func test_invasion_alternates_decks_warns_and_is_deterministic() -> void:
	var g1 := GameController.new()
	g1.start_level(_invasion_level(4242, ["cat", "wolf"], ["owl", "frog"]))
	var g2 := GameController.new()
	g2.start_level(_invasion_level(4242, ["cat", "wolf"], ["owl", "frog"]))
	var r0 := g1.get_game_state()
	Assert.equals(r0.get("invasion_warning_deck", "x"), "", "no warning before the last no-trio move")
	var r1 := g1.select_card("g")
	g2.select_card("g")
	Assert.equals(r1.get("invasion_warning_deck", ""), "a", "warning names deck A when the next no-trio move triggers")
	Assert.is_true((r1.get("invasion", null) as Dictionary).is_empty(), "no invasion before every moves")
	var r2 := g1.select_card("h")
	var r2b := g2.select_card("h")
	var inv1: Dictionary = r2.get("invasion", {})
	Assert.equals(inv1.get("deck", ""), "a", "first invasion uses deck A")
	Assert.equals(inv1.get("type", ""), "cat", "invader is the top card of deck A")
	Assert.equals(inv1.get("id", ""), r2b.get("invasion", {}).get("id", ""), "same seed + invasion number gives same invader")
	Assert.equals(inv1.get("position", Vector2.ZERO), r2b.get("invasion", {}).get("position", Vector2(-1, -1)), "same position deterministic")
	Assert.equals(int(inv1.get("layer", -1)), int(r2b.get("invasion", {}).get("layer", -2)), "same layer deterministic")
	Assert.equals(r2.get("invasion_warning_deck", "x"), "", "no warning right after invasion")
	var inv_card := g1.board.get_card(str(inv1.get("id", "")))
	Assert.is_true(inv_card != null, "invader exists on board")
	Assert.equals(inv_card.source, Card.Source.BOARD, "invader becomes a normal board card")
	Assert.equals(inv_card.location, Card.Location.BOARD, "invader location board")
	var pos: Vector2 = inv1.get("position", Vector2(-1, -1))
	Assert.is_true(pos.x >= -0.001 and pos.y >= -0.001 and pos.x <= 384.0 - 48.0 + 0.001 and pos.y <= 48.0 - 48.0 + 0.001, "invader inside board bounds")
	Assert.is_true(is_equal_approx(fmod(pos.x, 12.0), 0.0) and is_equal_approx(fmod(pos.y, 12.0), 0.0), "invader aligned to quarter-card grid")
	# Invader is above the highest card it covers.
	var inv_rect := Rect2(pos, Vector2(48, 48))
	var highest_covered := -1
	for card in g1.board.cards:
		if card.id == inv_card.id or card.is_removed() or card.location != Card.Location.BOARD:
			continue
		if inv_rect.intersects(card.get_display_rect()):
			highest_covered = maxi(highest_covered, card.layer)
	Assert.equals(inv_card.layer, highest_covered + 1 if highest_covered >= 0 else 0, "invader layer is above highest covered card")
	var used := ["g", "h"]
	var next_id := _next_available_id(g1, used)
	Assert.is_true(next_id != "", "another card is available after invasion 1")
	used.append(next_id)
	var r3 := g1.select_card(next_id)
	Assert.equals(r3.get("invasion_warning_deck", ""), "b", "warning alternates to deck B")
	var next_id2 := _next_available_id(g1, used)
	Assert.is_true(next_id2 != "", "another card is available for invasion 2")
	var r4 := g1.select_card(next_id2)
	var inv2: Dictionary = r4.get("invasion", {})
	Assert.equals(inv2.get("deck", ""), "b", "second invasion uses deck B")
	Assert.equals(inv2.get("type", ""), "owl", "second invader is top of deck B")

func test_invasion_layer_blocks_and_undo_does_not_remove_it() -> void:
	# One spot (48x48): C over B over A; after taking C and B, A is free and the invader falls
	# at (0,0) on layer 1, above and blocking A on layer 0.
	var cards := [
		_card("a", "leaf", 0, 0, 0),
		_card("b", "heart", 0, 0, 1),
		_card("c", "gem", 0, 0, 2),
	]
	var level := _level(cards, {"invasion": {"every": 2}}, ["duck"], ["owl"], 48, 48, 321)
	var g := GameController.new()
	g.start_level(level, {"undo": 1})
	g.select_card("c")
	var r := g.select_card("b")
	var inv: Dictionary = r.get("invasion", {})
	Assert.is_false(inv.is_empty(), "invasion fired")
	var inv_card := g.board.get_card(str(inv.get("id", "")))
	var a := g.board.get_card("a")
	Assert.equals(inv_card.layer, 1, "invader layer is above the covered card")
	Assert.equals(inv_card.position, Vector2.ZERO, "invader placed at the only quarter-grid slot")
	Assert.is_true(g.board.is_blocked(a), "invader blocks the card it covers")
	Assert.equals(a.state, Card.State.HIDDEN, "covered card becomes hidden")
	var undo := g.use_undo()
	Assert.is_true(undo["ok"], "undo accepted")
	Assert.is_true(g.board.get_card(str(inv.get("id", ""))) != null, "Undo does not undo an occurred invasion")
	Assert.equals(g.board.get_card(str(inv.get("id", ""))).location, Card.Location.BOARD, "invader stays on the board")

func test_invasion_stops_when_both_decks_empty_and_falls_back_when_preferred_empty() -> void:
	var empty_level := _level([
		_card("g", "gem", 0), _card("h", "heart", 48),
	], {"invasion": {"every": 2}}, [], [], 96, 48, 111)
	var g := GameController.new()
	g.start_level(empty_level)
	g.select_card("g")
	var r := g.select_card("h")
	Assert.is_true((r.get("invasion", null) as Dictionary).is_empty(), "no invasion when both decks are empty")
	Assert.equals(r.get("invasion_warning_deck", "x"), "", "no warning with empty decks")
	var fallback_level := _level([
		_card("g", "gem", 0), _card("h", "heart", 48),
	], {"invasion": {"every": 2}}, [], ["owl"], 96, 48, 222)
	var g2 := GameController.new()
	g2.start_level(fallback_level)
	var r1 := g2.select_card("g")
	Assert.equals(r1.get("invasion_warning_deck", ""), "b", "warning falls back to B when A is empty")
	var r2 := g2.select_card("h")
	Assert.equals(r2.get("invasion", {}).get("deck", ""), "b", "invasion uses the other deck when the preferred is empty")
	Assert.equals(r2.get("invasion", {}).get("type", ""), "owl", "draws the top of the fallback deck")

func test_invasion_trio_resets_the_counter() -> void:
	var cards := [
		_card("cat1", "cat", 0), _card("cat2", "cat", 48), _card("cat3", "cat", 96),
		_card("g", "gem", 144), _card("h", "heart", 192), _card("l", "leaf", 240),
	]
	var level := _level(cards, {"invasion": {"every": 3}}, ["duck"], ["owl"], 288, 48, 333)
	var g := GameController.new()
	g.start_level(level)
	g.select_card("cat1")
	var r2 := g.select_card("cat2")
	Assert.equals(r2.get("invasion_warning_deck", ""), "a", "two no-trio moves at every=3 warn for next")
	var trio := g.select_card("cat3")
	Assert.equals(trio["matched_ids"].size(), 3, "cat trio closed")
	Assert.is_true((trio.get("invasion", null) as Dictionary).is_empty(), "no invasion on trio move")
	Assert.equals(trio.get("invasion_warning_deck", "x"), "", "closing a trio zeroes the invasion streak")
	g.select_card("g")
	var r5 := g.select_card("h")
	Assert.is_true((r5.get("invasion", null) as Dictionary).is_empty(), "counter restarted from zero after trio")
	Assert.equals(r5.get("invasion_warning_deck", ""), "a", "warning at the last no-trio move")
	var r6 := g.select_card("l")
	Assert.is_false((r6.get("invasion", null) as Dictionary).is_empty(), "invasion fires on the third no-trio move after trio")

func test_undo_recomputes_the_invasion_streak_from_history() -> void:
	# A no trio, B trio, C no trio: undoing A must replay B and C (streak 1), not restore the
	# streak A saw when it was played (0).
	var history := [
		{"type": "SELECT_CARD", "card_id": "a"},
		{"type": "SELECT_CARD", "card_id": "b", "trio": true},
		{"type": "SELECT_CARD", "card_id": "c"},
	]
	Assert.equals(int(FieldEventRules.history_state(history, 0, 10)["invasion_streak"]), 1,
		"streak after a no-trio, a trio and a no-trio")
	history.append({"type": "USE_UNDO", "undone_card_id": "a"})
	Assert.equals(int(FieldEventRules.history_state(history, 0, 10)["invasion_streak"]), 1,
		"undoing A replays B trio then C -> 1")
	# An invasion that already happened stays a reset after its play is undone.
	var event_history := [
		{"type": "SELECT_CARD", "card_id": "a"},
		{"type": "SELECT_CARD", "card_id": "b"},
		{"type": "SELECT_CARD", "card_id": "c"},
		{"type": "SELECT_CARD", "card_id": "d"},
	]
	var fired := FieldEventRules.history_state(event_history, 0, 3)
	Assert.equals(int(fired["invasion_events"]), 1, "the third no-trio play fires an invasion")
	event_history.append({"type": "USE_UNDO", "undone_card_id": "a"})
	var after := FieldEventRules.history_state(event_history, 0, 3)
	Assert.equals(int(after["invasion_events"]), 1, "Undo never undoes the invasion event")
	Assert.equals(int(after["invasion_streak"]), 1, "after undoing A the streak is 1 (D after the event)")

# --- Solver and generator -----------------------------------------------------------------------

func test_solvability_checker_simulates_invasion() -> void:
	var cards := [
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
		_card("o1", "owl", 144), _card("o2", "owl", 192), _card("o3", "owl", 240),
	]
	var level := _level(cards, {"invasion": {"every": 2}}, ["wolf", "wolf", "wolf"], ["frog", "frog", "frog"], 288, 48, 1234)
	Assert.is_true(SolvabilityChecker.is_solvable(level), "solver solves a board with invasion")

func test_generator_with_gust_and_invasion_is_deterministic() -> void:
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	var raw := LevelLoader.read_level_file("2")
	raw["mechanics"] = {"gust": {"every": 8, "veil": 2}, "invasion": {"every": 6}}
	var first := LevelLoader.resolve(raw)
	var second := LevelLoader.resolve(raw)
	LevelLoader.deterministic = was
	Assert.is_false(first.has("error"), "resolves with gust/invasion: %s" % str(first.get("error", "")))
	Assert.equals(first["cards"], second["cards"], "same seed gives same board with gust/invasion")
	Assert.equals(first.get("mechanics", {}), raw["mechanics"], "mechanics passed through")
	var validation := LevelValidator.validate(first)
	Assert.is_true(validation["valid"], "generated level valid: %s" % str(validation["errors"]))
	Assert.is_true(SolvabilityChecker.is_solvable(first), "generated gust/invasion level solvable")

# --- Validator and unchanged Levels -------------------------------------------------------------

func test_validator_gust_limit_and_invasion_support_decks() -> void:
	var base := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
	], {"gust": {"every": 8, "veil": 3}}, [], [], 144, 48)
	var v := LevelValidator.validate(base)
	Assert.is_true(v["valid"], "gust.veil 3 is accepted: %s" % str(v["errors"]))
	var too_much := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
	], {"gust": {"every": 8, "veil": 4}}, [], [], 144, 48)
	v = LevelValidator.validate(too_much)
	Assert.is_false(v["valid"], "gust.veil above 3 is rejected")
	var no_decks := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
	], {"invasion": {"every": 5}}, [], [], 144, 48)
	v = LevelValidator.validate(no_decks)
	Assert.is_false(v["valid"], "invasion requires Support Decks")
	var with_deck := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
	], {"invasion": {"every": 5}}, ["cat", "cat", "cat"], [], 144, 48)
	v = LevelValidator.validate(with_deck)
	Assert.is_true(v["valid"], "invasion with Support Decks is valid: %s" % str(v["errors"]))

func test_level_without_mechanics_has_no_gust_or_invasion_state() -> void:
	var level := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
	], null, [], [], 144, 48)
	var g := GameController.new()
	g.start_level(level)
	var r := g.select_card("c1")
	Assert.equals(r.get("moves_until_gust", -1), 0, "no gust counter without mechanics")
	Assert.is_false(r.get("gust_next", true), "no gust_next without mechanics")
	Assert.is_false(r.get("gust_fired", true), "no gust without mechanics")
	Assert.equals(r.get("invasion_warning_deck", "x"), "", "no invasion warning without mechanics")
	Assert.is_true((r.get("invasion", null) as Dictionary).is_empty(), "no invasion without mechanics")
	var state := g.get_game_state()
	Assert.is_false(state.has("gust_fired"), "state does not invent gust events")
	Assert.equals(state.get("moves_until_gust", -1), 0, "state gust counter 0")
