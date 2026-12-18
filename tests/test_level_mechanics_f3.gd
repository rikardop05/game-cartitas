extends RefCounted

# F3a: Joker + Veil in the domain, solver, generator and validator (no UI).

func _thresholds() -> Dictionary:
	return {"three_stars": 60, "two_stars": 120}

func _level(cards: Array, mechanics = null, capacity: int = 7, deck_a: Array = [], deck_b: Array = []) -> Dictionary:
	var level := {
		"id": "f3",
		"clearing_capacity": capacity,
		"cards": cards,
		"deck_a": deck_a,
		"deck_b": deck_b,
		"time_thresholds": _thresholds(),
		"rewards": [],
	}
	if mechanics != null:
		level["mechanics"] = mechanics
	return level

func _card(card_id: String, card_type: String, x: float, y: float, layer: int = 0) -> Dictionary:
	return {"id": card_id, "type": card_type, "x": x, "y": y, "layer": layer}

func _veil_card(card_id: String, card_type: String, x: float, y: float, layer: int, veiled: bool, blind: bool) -> Dictionary:
	var c := _card(card_id, card_type, x, y, layer)
	c["veiled"] = veiled
	c["blind"] = blind
	return c

# --- Veil ---------------------------------------------------------------------------------------

func test_buried_veil_reveals_when_card_becomes_free() -> void:
	var level := _level([
		_veil_card("a", "cat", 0, 0, 0, true, false),
		_card("top", "wolf", 0, 0, 1),
		_card("other", "owl", 96, 0, 0),
	])
	var g := GameController.new()
	g.start_level(level)
	var a := g.board.get_card("a")
	Assert.equals(a.state, Card.State.HIDDEN, "buried card starts blocked")
	Assert.is_true(a.veiled, "buried blocked card is veiled")
	var snap := g.snapshot()
	Assert.is_true(bool(snap.board_veil["a"]["veiled"]), "snapshot exposes veiled per card")
	Assert.is_false(bool(snap.board_veil["a"]["blind"]), "snapshot exposes blind per card")
	var r := g.select_card("top")
	Assert.is_true(r["ok"], "top selected")
	Assert.equals(a.state, Card.State.AVAILABLE, "card becomes free")
	Assert.is_false(a.veiled, "freeing removes the buried veil")
	Assert.is_true((r.get("revealed_ids", []) as Array).has("a"), "move result reports the revealed card id")

func test_blind_veil_reveals_only_on_entering_zone() -> void:
	var level := _level([
		_veil_card("b", "cat", 0, 0, 0, true, true),
		_card("other", "wolf", 96, 0, 0),
	])
	var g := GameController.new()
	g.start_level(level)
	var b := g.board.get_card("b")
	Assert.equals(b.state, Card.State.AVAILABLE, "blind card is free")
	Assert.is_true(b.veiled, "blind card starts veiled even when free")
	Assert.is_true(b.blind, "blind flag set")
	var state := g.get_game_state()
	Assert.is_true((state["veiled_cards"] as Array).has("b"), "get_game_state lists veiled cards")
	Assert.is_true((state["blind_cards"] as Array).has("b"), "get_game_state lists blind cards")
	Assert.equals(state["board_veil"]["b"], {"veiled": true, "blind": true}, "get_game_state exposes per-card veil")
	# Domain still knows the type; the UI is responsible for not showing it.
	Assert.equals(b.type, "cat", "domain keeps the real type of a veiled card")
	var r := g.select_card("b")
	Assert.is_true(r["ok"], "blind card selectable")
	Assert.is_false(b.veiled, "blind card reveals on entering the zone")
	Assert.is_false(b.blind, "blind flag clears on entering the zone")
	Assert.is_true((r.get("revealed_ids", []) as Array).has("b"), "move result reports blind reveal")

func test_undo_returns_blind_card_revealed() -> void:
	var level := _level([
		_veil_card("b", "cat", 0, 0, 0, true, true),
		_card("other", "wolf", 96, 0, 0),
	])
	var g := GameController.new()
	g.start_level(level, {"undo": 1})
	g.select_card("b")
	Assert.is_false(g.board.get_card("b").veiled, "revealed while in zone")
	var r := g.use_undo()
	Assert.is_true(r["ok"], "undo accepted")
	var b := g.board.get_card("b")
	Assert.equals(b.location, Card.Location.BOARD, "card back on board")
	Assert.is_false(b.blind, "undo does not restore blind")
	Assert.is_false(b.veiled, "undo returns the blind card revealed")

func test_refresh_carries_veil_with_the_card() -> void:
	var cards: Array = []
	for i in 6:
		cards.append(_card("c%d" % i, ["cat", "wolf", "owl"][i % 3], (i % 3) * 48, (i / 3) * 48, i / 3))
	cards[5]["veiled"] = true
	cards[5]["blind"] = true
	var level := _level(cards, null, 7, ["boar", "gem"], ["leaf", "mouse"])
	var g := GameController.new()
	g.set_seed(4242)
	g.start_level(level, {"refresh": 1, "hold": 1, "undo": 1})
	Assert.is_true(g.use_refresh()["ok"], "refresh accepted")
	var refreshed := g.board.get_card("c5")
	Assert.is_true(refreshed != null, "veiled card still on board")
	Assert.is_true(refreshed.veiled, "refresh keeps veiled flag on the card")
	Assert.is_true(refreshed.blind, "refresh keeps blind flag on the card")
	Assert.is_false(g.use_refresh()["ok"], "second refresh rejected (no stock)")

func test_refresh_legacy_position_shuffle_also_carries_veil() -> void:
	var cards: Array = [
		_veil_card("v", "cat", 0, 0, 0, true, true),
		_card("c1", "wolf", 48, 0, 0),
		_card("c2", "owl", 96, 0, 0),
	]
	var g := GameController.new()
	g.set_seed(123)
	g.refresh_rule = GameController.REFRESH_POSITION_SHUFFLE
	g.start_level(_level(cards), {"refresh": 1})
	Assert.is_true(g.use_refresh()["ok"], "legacy refresh accepted")
	var v := g.board.get_card("v")
	Assert.is_true(v.veiled and v.blind, "position shuffle keeps veil on the card object")

func test_deck_cards_are_never_veiled() -> void:
	var level := _level([
		_veil_card("b", "cat", 0, 0, 0, true, true),
		_card("other", "wolf", 96, 0, 0),
	], null, 7, ["cat"], [])
	var g := GameController.new()
	g.start_level(level)
	g.use_deck("a")
	var drawn: Card = null
	for c in g.zone.cards:
		if c.source == Card.Source.DECK_A:
			drawn = c
	Assert.is_true(drawn != null, "deck card drawn into zone")
	Assert.is_false(drawn.veiled, "drawn deck card is not veiled")
	Assert.is_false(drawn.blind, "drawn deck card is not blind")

# --- Joker --------------------------------------------------------------------------------------

func test_joker_completes_pair_entering_after_pair() -> void:
	var level := _level([
		_card("cat1", "cat", 0, 0),
		_card("cat2", "cat", 48, 0),
		_card("j", "joker", 96, 0),
	])
	var g := GameController.new()
	g.start_level(level)
	Assert.equals(g.select_card("cat1")["matched_ids"].size(), 0, "first cat waits")
	Assert.equals(g.select_card("cat2")["matched_ids"].size(), 0, "pair waits without Joker")
	var r := g.select_card("j")
	Assert.equals(r["matched_ids"].size(), 3, "pair + Joker closes trio")
	Assert.equals(g.zone.size(), 0, "zone empty after trio")
	Assert.equals(r.get("joker_id", ""), "j", "result reports the Joker used")
	Assert.equals(r.get("joker_as_type", ""), "cat", "result reports the assumed type")

func test_joker_waits_and_closes_when_pair_forms_later() -> void:
	var level := _level([
		_card("j", "joker", 0, 0),
		_card("cat1", "cat", 48, 0),
		_card("cat2", "cat", 96, 0),
	])
	var g := GameController.new()
	g.start_level(level)
	var r := g.select_card("j")
	Assert.equals(r["matched_ids"].size(), 0, "Joker alone waits")
	r = g.select_card("cat1")
	Assert.equals(r["matched_ids"].size(), 0, "Joker + one cat waits")
	r = g.select_card("cat2")
	Assert.equals(r["matched_ids"].size(), 3, "pair that forms later closes with waiting Joker")
	Assert.equals(g.zone.size(), 0, "zone empty")
	Assert.equals(r.get("joker_id", ""), "j", "waiting Joker reported")
	Assert.equals(r.get("joker_as_type", ""), "cat", "waiting Joker assumed cat")

func test_three_jokers_form_trio() -> void:
	var level := _level([
		_card("j1", "joker", 0, 0),
		_card("j2", "joker", 48, 0),
		_card("j3", "joker", 96, 0),
	])
	var g := GameController.new()
	g.start_level(level)
	Assert.equals(g.select_card("j1")["matched_ids"].size(), 0, "one Joker waits")
	Assert.equals(g.select_card("j2")["matched_ids"].size(), 0, "two Jokers wait")
	var r := g.select_card("j3")
	Assert.equals(r["matched_ids"].size(), 3, "three Jokers close among themselves")
	Assert.equals(g.zone.size(), 0, "zone empty")

func test_joker_uses_first_pair_in_zone_order() -> void:
	var z := ClearingZoneManager.new(7)
	for c in [Card.new("c1", "cat"), Card.new("c2", "cat"), Card.new("w1", "wolf"), Card.new("w2", "wolf"), Card.new("j", "joker")]:
		z.add(c)
	var info := z.resolve_matches_with_info("joker")
	var ids: Array = []
	for c in info["matched"]:
		ids.append(c.id)
	Assert.is_true(ids.has("c1") and ids.has("c2") and ids.has("j"), "first pair in zone order (cat) + Joker closes")
	Assert.is_false(ids.has("w1") or ids.has("w2"), "second pair stays")
	Assert.equals(info["joker_id"], "j", "Joker id reported")
	Assert.equals(info["joker_as_type"], "cat", "Joker assumed first pair type")
	Assert.equals(z.size(), 2, "two wolves remain")

func test_hold_reserve_and_undo_treat_joker_as_normal() -> void:
	var level := _level([
		_card("j", "joker", 0, 0),
		_card("cat1", "cat", 48, 0),
		_card("cat2", "cat", 96, 0),
		_card("wolf1", "wolf", 0, 48),
	])
	var g := GameController.new()
	g.start_level(level, {"hold": 1, "undo": 1, "refresh": 0})
	Assert.is_true(g.select_card("j")["ok"], "Joker selected")
	Assert.is_true(g.use_undo()["ok"], "Undo works on Joker")
	Assert.equals(g.zone.size(), 0, "zone empty after undo")
	Assert.equals(g.board.get_card("j").state, Card.State.AVAILABLE, "Joker back available")
	Assert.is_true(g.select_card("j")["ok"], "Joker selected again")
	Assert.is_true(g.use_hold()["ok"], "Hold moves Joker to Reserve")
	Assert.equals(g.zone.size(), 0, "zone empty after hold")
	Assert.equals(g.reserve.size(), 1, "Joker in reserve")
	Assert.equals(g.reserve[0].type, "joker", "reserve holds the Joker")
	# Hold keeps a Joker waiting; returning it later closes with the pair that formed meanwhile.
	var g2 := GameController.new()
	g2.start_level(level, {"hold": 1})
	g2.select_card("j")
	g2.use_hold()
	g2.select_card("cat1")
	g2.select_card("cat2")
	var r := g2.return_from_reserve("j")
	Assert.is_true(r["ok"], "Joker returns from reserve")
	Assert.equals(r["matched_ids"].size(), 3, "returned Joker closes the waiting pair")
	Assert.equals(r.get("joker_as_type", ""), "cat", "returned Joker assumed cat")

func test_joker_occupies_zone_space_for_defeat() -> void:
	var level := _level([
		_card("j", "joker", 0, 0),
		_card("cat", "cat", 48, 0),
		_card("wolf", "wolf", 96, 0),
	], null, 2)
	var g := GameController.new()
	g.start_level(level, {"undo": 1})
	g.select_card("j")
	g.select_card("cat")
	var r := g.select_card("wolf")
	Assert.is_false(r["ok"], "third card overflows capacity 2")
	Assert.is_true(r["defeat"], "Joker occupies its zone slot")
	Assert.equals(g.status, GameController.Status.LOST, "defeat status")

# --- Count rule (decision I-4) -----------------------------------------------------------------

func _level_from_counts(normal_type_counts: Dictionary, joker_count: int, deck: Array = [], mechanics = null) -> Dictionary:
	var cards: Array = []
	var x := 0.0
	for card_type in normal_type_counts:
		for _i in int(normal_type_counts[card_type]):
			cards.append(_card("c%d" % cards.size(), str(card_type), x, 0))
			x += 48.0
	for _i in joker_count:
		cards.append(_card("c%d" % cards.size(), "joker", x, 0))
		x += 48.0
	return _level(cards, mechanics, 7, deck, [])

func test_joker_count_rule_valid_cases() -> void:
	Assert.is_true(JokerRules.counts_valid({"cat": 3}, 0), "3 mod 0, J=0")
	Assert.is_true(JokerRules.counts_valid({"cat": 2}, 1), "P=1, J=1")
	Assert.is_true(JokerRules.counts_valid({"cat": 2, "wolf": 2}, 2), "P=2, J=2")
	Assert.is_true(JokerRules.counts_valid({"cat": 2, "wolf": 2, "owl": 2}, 3), "P=3, J=3")
	Assert.is_true(JokerRules.counts_valid({"cat": 3}, 3), "three Jokers as their own trio (J-P=3)")
	var valid_levels: Array = [
		_level_from_counts({"cat": 3}, 0),
		_level_from_counts({"cat": 2}, 1),
		_level_from_counts({"cat": 2, "wolf": 2}, 2),
		_level_from_counts({"cat": 2, "wolf": 2, "owl": 2}, 3),
		_level_from_counts({"cat": 3}, 3),
		_level_from_counts({"cat": 1}, 1, [], null),
	]
	# Board 1 cat + deck 1 cat = total 2 (mod 2) + 1 Joker.
	valid_levels[5] = _level([
		_card("cat1", "cat", 0, 0),
		_card("j", "joker", 48, 0),
	], null, 7, ["cat"], [])
	for i in valid_levels.size():
		var v := LevelValidator.validate(valid_levels[i])
		Assert.is_true(v["valid"], "valid Joker level %d: %s" % [i, str(v["errors"])])

func test_joker_count_rule_invalid_cases() -> void:
	Assert.is_false(JokerRules.counts_valid({"cat": 2}, 0), "P=1, J=0 rejected")
	Assert.is_false(JokerRules.counts_valid({"cat": 2}, 2), "J-P=1 rejected")
	Assert.is_false(JokerRules.counts_valid({"cat": 1}, 1), "count mod 1 rejected")
	Assert.is_false(JokerRules.counts_valid({"cat": 4}, 0), "count mod 1 rejected")
	Assert.is_false(JokerRules.counts_valid({"cat": 3}, 4), "more than 3 Jokers rejected")
	Assert.is_false(JokerRules.counts_valid({"cat": 2, "wolf": 2}, 1), "P=2, J=1 rejected")
	Assert.is_false(JokerRules.counts_valid({"cat": 2, "wolf": 2, "owl": 2}, 2), "P=3, J=2 rejected")
	var invalid_levels: Array = [
		_level_from_counts({"cat": 2}, 0),
		_level_from_counts({"cat": 4}, 0),
		_level_from_counts({"cat": 2}, 2),
		_level_from_counts({"cat": 2, "wolf": 2}, 1),
		_level_from_counts({"cat": 2, "wolf": 2, "owl": 2}, 2),
		_level_from_counts({"cat": 3}, 4),
	]
	# Joker in a Support Deck.
	var deck_joker := _level([
		_card("cat1", "cat", 0, 0),
		_card("cat2", "cat", 48, 0),
		_card("cat3", "cat", 96, 0),
	], null, 7, ["joker"], [])
	invalid_levels.append(deck_joker)
	# mechanics.joker.board disagrees with the actual cards.
	invalid_levels.append(_level_from_counts({"cat": 3}, 0, [], {"joker": {"board": 1}}))
	for i in invalid_levels.size():
		var v := LevelValidator.validate(invalid_levels[i])
		Assert.is_false(v["valid"], "invalid Joker level %d must fail" % i)
		Assert.is_true(v["errors"].size() > 0, "invalid Joker level %d reports errors" % i)

# --- Solver -------------------------------------------------------------------------------------

func test_board_solver_joker_solvable_and_rejects_impossible() -> void:
	var cards := [
		{"id": "c1", "type": "cat", "rect": Rect2(Vector2(0, 0), Vector2(48, 48)), "layer": 0},
		{"id": "c2", "type": "cat", "rect": Rect2(Vector2(96, 0), Vector2(48, 48)), "layer": 0},
		{"id": "j", "type": "joker", "rect": Rect2(Vector2(192, 0), Vector2(48, 48)), "layer": 0},
	]
	var solver: RefCounted = load("res://scripts/core/board_solvability_solver.gd").new()
	var ok: Dictionary = solver.solve(cards, 3, 100000)
	Assert.is_true(bool(ok.get("solvable", false)), "board with pair + Joker is solvable")
	Assert.equals((ok.get("witness", []) as Array).size(), 3, "witness selects all three cards")
	var too_small: Dictionary = solver.solve(cards, 2, 100000)
	Assert.is_false(bool(too_small.get("solvable", false)), "capacity 2 cannot hold pair + Joker")
	var level := _level([
		_card("c1", "cat", 0, 0),
		_card("c2", "cat", 48, 0),
		_card("j", "joker", 96, 0),
	])
	Assert.is_true(SolvabilityChecker.is_solvable(level), "SolvabilityChecker solves Joker board")

# --- Generator ----------------------------------------------------------------------------------

func _free_card_ids(level: Dictionary) -> Dictionary:
	var cards: Array = level.get("cards", [])
	var card_size := float(level.get("card_size", 48.0))
	var out := {}
	for i in cards.size():
		var rect_i := Rect2(Vector2(float(cards[i]["x"]), float(cards[i]["y"])), Vector2(card_size, card_size))
		var blocked := false
		for j in cards.size():
			if i == j:
				continue
			var rect_j := Rect2(Vector2(float(cards[j]["x"]), float(cards[j]["y"])), Vector2(card_size, card_size))
			if BoardSpatialRules.blocks_with_layers(rect_i, rect_j, int(cards[i].get("layer", 0)), int(cards[j].get("layer", 0))):
				blocked = true
				break
		if not blocked:
			out[str(cards[i]["id"])] = true
	return out

func test_generator_applies_veil_and_joker_deterministically() -> void:
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	var raw := LevelLoader.read_level_file("2")
	raw["mechanics"] = {"veil": {"buried": 0.6, "blind": 2}, "joker": {"board": 1}}
	var first := LevelLoader.resolve(raw)
	var second := LevelLoader.resolve(raw)
	LevelLoader.deterministic = was
	Assert.is_false(first.has("error"), "resolves with mechanics: %s" % str(first.get("error", "")))
	Assert.is_false(second.has("error"), "second resolve works")
	Assert.equals(first["cards"], second["cards"], "same seed gives the same decorated board")
	Assert.equals(first["deck_a"], second["deck_a"], "same deck_a")
	Assert.equals(first["deck_b"], second["deck_b"], "same deck_b")
	var validation := LevelValidator.validate(first)
	Assert.is_true(validation["valid"], "decorated level is valid: %s" % str(validation["errors"]))
	Assert.is_true(SolvabilityChecker.is_solvable(first), "decorated level is solvable")
	var cards: Array = first["cards"]
	var jokers := 0
	var blind_ids: Array = []
	var blind_types := {}
	var buried_counts := 0
	var free := _free_card_ids(first)
	for card in cards:
		var card_type := str(card.get("type", ""))
		if card_type == "joker":
			jokers += 1
		var veiled := bool(card.get("veiled", false))
		var blind := bool(card.get("blind", false))
		if blind:
			blind_ids.append(str(card["id"]))
			blind_types[card_type] = true
			Assert.is_true(veiled, "blind card is also veiled")
			Assert.is_true(free.has(str(card["id"])), "blind card is free at start")
		elif veiled:
			buried_counts += 1
			Assert.is_false(free.has(str(card["id"])), "buried veiled card is blocked at start")
	Assert.equals(jokers, 1, "one Joker inserted")
	Assert.equals(blind_ids.size(), 2, "two blind cards chosen")
	Assert.equals(blind_types.size(), 2, "blind cards have distinct types")
	var blocked := cards.size() - free.size()
	var expected_buried := clampi(int(round(float(blocked) * 0.6)), 0, blocked)
	Assert.equals(buried_counts, expected_buried, "buried fraction applied over blocked cards")
	Assert.is_false((first["deck_a"] as Array).has("joker") or (first["deck_b"] as Array).has("joker"), "decks never receive Jokers")
	# Count rule holds over board + decks together.
	var totals := {}
	for card in cards:
		var t := str(card["type"])
		if t != "joker":
			totals[t] = int(totals.get(t, 0)) + 1
	for deck in [first["deck_a"], first["deck_b"]]:
		for t in deck:
			Assert.not_equals(str(t), "joker", "Support Deck has no Joker")
			totals[str(t)] = int(totals.get(str(t), 0)) + 1
	Assert.is_true(JokerRules.counts_valid(totals, jokers), "generated level obeys Joker count rule")
	# Domain runtime exposes the generated veil state.
	var g := GameController.new()
	g.start_level(first, {"hold": 1, "undo": 1, "refresh": 1})
	for id in blind_ids:
		var c := g.board.get_card(str(id))
		Assert.equals(c.state, Card.State.AVAILABLE, "blind card starts available: %s" % str(id))
		Assert.is_true(c.veiled and c.blind, "blind card keeps veil at start: %s" % str(id))

func test_shipped_levels_without_mechanics_have_no_joker_or_veil() -> void:
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	for id in ["1", "8", "15"]:
		var level := LevelLoader.load_level(id, LevelConfig.canonical_portrait_envelope())
		Assert.is_false(level.has("error"), "level %s loads" % id)
		for card in level["cards"]:
			Assert.not_equals(str(card["type"]), "joker", "level %s has no Joker without mechanics" % id)
			Assert.is_false(card.has("veiled") or card.has("blind"), "level %s card has no veil keys without mechanics" % id)
	LevelLoader.deterministic = was
