extends RefCounted

# F4a: Chains (vine/stone locks) + Hero Orders in the domain, solvers, generator and validator.

func _thresholds() -> Dictionary:
	return {"three_stars": 60, "two_stars": 120}

func _card(card_id: String, card_type: String, x: float, y: float = 0.0, layer: int = 0) -> Dictionary:
	return {"id": card_id, "type": card_type, "x": x, "y": y, "layer": layer}

func _lock_card(card_id: String, card_type: String, x: float, y: float, layer: int, kind: String, left: int = 0) -> Dictionary:
	var c := _card(card_id, card_type, x, y, layer)
	c["lock_kind"] = kind
	c["lock_trios_left"] = left
	return c

func _level(cards: Array, mechanics = null, capacity: int = 7, deck_a: Array = [], deck_b: Array = []) -> Dictionary:
	var level := {
		"id": "f4",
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

# --- Locks --------------------------------------------------------------------------------------

func test_vine_lock_opens_on_same_type_trio() -> void:
	var level := _level([
		_card("c1", "cat", 0),
		_card("c2", "cat", 48),
		_card("c3", "cat", 96),
		_lock_card("c4", "cat", 144, 0, 0, "vine"),
	])
	var g := GameController.new()
	g.start_level(level)
	var locked := g.board.get_card("c4")
	Assert.equals(locked.lock_kind, "vine", "card starts vine-locked")
	Assert.equals(locked.state, Card.State.AVAILABLE, "locked card is still spatially available")
	var tap := g.select_card("c4")
	Assert.is_false(tap["ok"], "locked card cannot be selected")
	Assert.equals(tap["message"], "locked", "locked legacy message")
	g.select_card("c1")
	g.select_card("c2")
	Assert.equals(locked.lock_kind, "vine", "pair does not open the vine lock")
	var r := g.select_card("c3")
	Assert.equals(r["matched_ids"].size(), 3, "cat trio closed")
	Assert.is_true((r.get("unlocked_ids", []) as Array).has("c4"), "result reports the unlocked card id")
	Assert.equals(locked.lock_kind, "", "vine lock opens on a trio of the same type")
	Assert.is_true(g.select_card("c4")["ok"], "unlocked card can now be selected")

func test_vine_lock_opens_via_joker_pair() -> void:
	# J-1: the cat pair is only Joker-eligible when the cat total is 2 mod 3 (here 2 in the zone
	# + the vine-locked one + 2 free = 5), so the pair + Joker closes and opens the vine.
	var level := _level([
		_card("j", "joker", 0),
		_card("c1", "cat", 48),
		_card("c2", "cat", 96),
		_lock_card("c3", "cat", 144, 0, 0, "vine"),
		_card("c4", "cat", 192),
		_card("c5", "cat", 240),
	])
	var g := GameController.new()
	g.start_level(level)
	g.select_card("j")
	g.select_card("c1")
	var r := g.select_card("c2")
	Assert.equals(r["matched_ids"].size(), 3, "pair + Joker closed")
	Assert.equals(r.get("joker_as_type", ""), "cat", "Joker assumed cat")
	Assert.is_true((r.get("unlocked_ids", []) as Array).has("c3"), "vine lock opens when the Joker assumes its type")
	Assert.equals(g.board.get_card("c3").lock_kind, "", "cat vine unlocked via pair+Joker")

func test_stone_lock_counts_trios_and_opens_at_zero() -> void:
	var level := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
		_card("w1", "wolf", 0, 48), _card("w2", "wolf", 48, 48), _card("w3", "wolf", 96, 48),
		_lock_card("s", "owl", 192, 48, 0, "stone", 2),
	])
	var g := GameController.new()
	g.start_level(level)
	var stone := g.board.get_card("s")
	Assert.equals(stone.lock_trios_left, 2, "stone starts with 2 trios")
	Assert.is_false(g.select_card("s")["ok"], "stone-locked card cannot be selected")
	g.select_card("c1")
	g.select_card("c2")
	var r1 := g.select_card("c3")
	Assert.equals(int(r1.get("lock_counters", {}).get("s", -1)), 1, "first trio decrements stone to 1")
	Assert.is_false((r1.get("unlocked_ids", []) as Array).has("s"), "stone is still locked at 1")
	Assert.equals(stone.lock_trios_left, 1, "card counter updated to 1")
	g.select_card("w1")
	g.select_card("w2")
	var r2 := g.select_card("w3")
	Assert.equals(int(r2.get("lock_counters", {}).get("s", -1)), 0, "second trio reports new counter 0")
	Assert.is_true((r2.get("unlocked_ids", []) as Array).has("s"), "stone opens at zero")
	Assert.equals(stone.lock_kind, "", "stone lock removed at zero")
	Assert.is_true(g.select_card("s")["ok"], "stone-opened card selectable")

func test_stone_counts_joker_trios() -> void:
	var pair_level := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("j", "joker", 96),
		_lock_card("s", "owl", 144, 0, 0, "stone", 1),
	])
	var g := GameController.new()
	g.start_level(pair_level)
	g.select_card("c1")
	g.select_card("c2")
	var r := g.select_card("j")
	Assert.is_true((r.get("unlocked_ids", []) as Array).has("s"), "pair+Joker trio decrements/opens stone")
	var three_level := _level([
		_card("j1", "joker", 0), _card("j2", "joker", 48), _card("j3", "joker", 96),
		_lock_card("s", "owl", 144, 0, 0, "stone", 1),
	])
	var g2 := GameController.new()
	g2.start_level(three_level)
	g2.select_card("j1")
	g2.select_card("j2")
	var r2 := g2.select_card("j3")
	Assert.is_true((r2.get("unlocked_ids", []) as Array).has("s"), "three Jokers trio also decrements/opens stone")

func test_locked_tap_costs_nothing_and_no_history() -> void:
	var level := _level([
		_lock_card("l", "owl", 0, 0, 0, "vine"),
		_card("c1", "cat", 48), _card("c2", "cat", 96),
	], {"orders": [{"type": "owl", "trios": 1, "within": 1}]})
	var g := GameController.new()
	g.start_level(level, {"hold": 2, "undo": 2, "refresh": 1})
	var history_before := g.action_history.size()
	var powers_before: Dictionary = g.powers.counts.duplicate()
	var moves_before := int(g.get_active_order().get("moves_left", -1))
	var typed := g.select_card_typed("l")
	var r := typed.to_dict()
	Assert.is_false(r["ok"], "locked tap rejected")
	Assert.equals(typed.reason, MoveResult.Reason.LOCKED, "reason LOCKED")
	Assert.equals(r["message"], "locked", "legacy message locked")
	Assert.is_false(r["defeat"], "locked tap never loses")
	Assert.equals(g.action_history.size(), history_before, "locked tap does not enter history")
	Assert.equals(g.powers.counts, powers_before, "locked tap spends no power")
	Assert.equals(g.zone.size(), 0, "zone untouched")
	Assert.equals(g.status, GameController.Status.PLAYING, "still playing")
	Assert.equals(int(g.get_active_order().get("moves_left", -1)), moves_before, "locked tap does not count as an order move")
	Assert.is_false((r.get("order_events", []) as Array).has("order_failed"), "no order event on locked tap")
	var actions := g.get_legal_actions()
	var has_locked_action := false
	for action in actions:
		if str(action.get("action", "")) == "select_card" and str(action.get("card_id", "")) == "l":
			has_locked_action = true
	Assert.is_false(has_locked_action, "locked card is not a legal action")

func test_undo_keeps_locks_open_and_stone_counter() -> void:
	var level := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
		_card("w", "wolf", 144, 0),
		_lock_card("s", "owl", 192, 0, 0, "stone", 1),
	])
	var g := GameController.new()
	g.start_level(level, {"undo": 1})
	g.select_card("w")
	g.select_card("c1")
	g.select_card("c2")
	var r := g.select_card("c3")
	Assert.is_true((r.get("unlocked_ids", []) as Array).has("s"), "stone opened")
	Assert.equals(g.board.get_card("s").lock_kind, "", "stone open before undo")
	var undo := g.use_undo()
	Assert.is_true(undo["ok"], "undo accepted")
	Assert.equals(g.board.get_card("w").location, Card.Location.BOARD, "undo removed the extra wolf from zone")
	Assert.equals(g.board.get_card("s").lock_kind, "", "undo does not re-lock an opened chain")
	Assert.equals(g.board.get_card("s").lock_trios_left, 0, "undo does not give back closed trios (stone stays at 0)")
	Assert.is_true((undo.get("unlocked_ids", []) as Array).is_empty(), "undo unlocks nothing")

func test_refresh_carries_locks_with_the_card() -> void:
	var cards: Array = []
	for i in 6:
		cards.append(_card("c%d" % i, ["cat", "wolf", "owl"][i % 3], (i % 3) * 48, (i / 3) * 48, i / 3))
	cards[4]["lock_kind"] = "vine"
	cards[4]["lock_trios_left"] = 0
	cards[5]["lock_kind"] = "stone"
	cards[5]["lock_trios_left"] = 2
	var level := _level(cards, null, 7, ["boar", "gem"], ["leaf", "mouse"])
	var g := GameController.new()
	g.set_seed(4242)
	g.start_level(level, {"refresh": 1, "hold": 1, "undo": 1})
	Assert.is_true(g.use_refresh()["ok"], "refresh accepted")
	var vine := g.board.get_card("c4")
	var stone := g.board.get_card("c5")
	Assert.equals(vine.lock_kind, "vine", "vine lock follows the card through Refresh")
	Assert.equals(stone.lock_kind, "stone", "stone lock follows the card through Refresh")
	Assert.equals(stone.lock_trios_left, 2, "stone counter follows the card through Refresh")

# Copies of `card_type` the player can still use to close a trio: unlocked board cards plus the
# remaining Support Deck cards.
func _unlocked_copies(g: GameController, card_type: String) -> int:
	var n := 0
	for c in g.board.active_cards():
		if c.type == card_type and not c.is_locked():
			n += 1
	for deck in [g.deck_a, g.deck_b]:
		for t in deck.card_types.slice(deck.current_index):
			if str(t) == card_type:
				n += 1
	return n

func test_refresh_never_leaves_a_vine_lock_impossible() -> void:
	# The vine-locked cat is fair at the start (3 unlocked cats). A naive redistribution can give
	# the lock a type with only 1-2 copies left (the locked card itself included), and such a vine
	# can never open: the trio of its type needs the locked card. Locks must keep their type.
	var cards: Array = [
		_lock_card("vine", "cat", 0, 0, 0, "vine"),
		_card("c1", "cat", 48), _card("c2", "cat", 96), _card("c3", "cat", 144),
		_card("w1", "wolf", 192), _card("w2", "wolf", 240),
		_card("o1", "owl", 288), _card("o2", "owl", 336),
		_lock_card("stone", "gem", 384, 0, 0, "stone", 2),
		_card("g1", "gem", 432), _card("g2", "gem", 480),
		_card("d1", "duck", 528),
	]
	var level := _level(cards)
	var rearranged := 0
	for seed_value in 200:
		var g := GameController.new()
		g.set_seed(seed_value)
		g.start_level(level, {"refresh": 1})
		var before := {}
		for c in g.board.active_cards():
			if not c.is_locked():
				before[c.id] = c.type
		var vine := g.board.get_card("vine")
		var stone := g.board.get_card("stone")
		Assert.is_true(g.use_refresh()["ok"], "refresh accepted (seed %d)" % seed_value)
		Assert.equals(vine.type, "cat", "the vine-locked card keeps its type (seed %d)" % seed_value)
		Assert.equals(stone.lock_kind, "stone", "the stone lock survives Refresh (seed %d)" % seed_value)
		Assert.equals(stone.lock_trios_left, 2, "the stone counter survives Refresh (seed %d)" % seed_value)
		var unlocked := _unlocked_copies(g, "cat")
		Assert.is_true(unlocked >= 3 or (unlocked >= 2 and _unlocked_copies(g, "joker") >= 1),
			"the vine still has a trio to open it (seed %d, %d unlocked)" % [seed_value, unlocked])
		var after := {}
		for c in g.board.active_cards():
			if not c.is_locked():
				after[c.id] = c.type
		if before != after:
			rearranged += 1
	Assert.is_true(rearranged > 0, "Refresh still rearranges the free cards (%d of 200 seeds)" % rearranged)
	# Stone keeps counting trios after a Refresh.
	var g2 := GameController.new()
	g2.set_seed(7)
	g2.start_level(_level([
		_card("s", "owl", 0), _lock_card("stone", "gem", 48, 0, 0, "stone", 1),
		_card("a1", "cat", 96), _card("a2", "cat", 144), _card("a3", "cat", 192),
	]), {"refresh": 1})
	Assert.is_true(g2.use_refresh()["ok"], "refresh accepted on the stone flow board")
	var stone_flow := g2.board.get_card("stone")
	var cat_ids: Array = []
	for c in g2.board.active_cards():
		if c.type == "cat" and not c.is_locked():
			cat_ids.append(c.id)
	Assert.equals(cat_ids.size(), 3, "the three cat copies stay on free cards")
	for id in cat_ids:
		g2.select_card(str(id))
	Assert.equals(stone_flow.lock_kind, "", "a trio after Refresh still opens the stone lock")

# --- Solver -------------------------------------------------------------------------------------

func _solver_card(card_id: String, card_type: String, x: float, lock_kind: String = "", left: int = 0) -> Dictionary:
	var card := {"id": card_id, "type": card_type, "rect": Rect2(Vector2(x, 0), Vector2(48, 48)), "layer": 0}
	if lock_kind != "":
		card["lock_kind"] = lock_kind
		card["lock_trios_left"] = left
	return card

func test_board_solver_locks_solvable_and_rejects_impossible() -> void:
	var solver: RefCounted = load("res://scripts/core/board_solvability_solver.gd").new()
	var vine_cards: Array = []
	for i in 6:
		vine_cards.append(_solver_card("a%d" % i, "A", i * 48.0, "vine" if i == 5 else ""))
	var vine_result: Dictionary = solver.solve(vine_cards, 7, 100000)
	Assert.is_true(bool(vine_result.get("solvable", false)), "vine-locked board is solvable")
	var witness: Array = vine_result.get("witness", [])
	Assert.equals(witness.size(), 6, "witness selects all cards")
	Assert.is_true(witness.find("a5") >= 3, "vine-locked card is taken only after a same-type trio opens it")
	var stone_cards := [
		_solver_card("a1", "A", 0), _solver_card("a2", "A", 48), _solver_card("a3", "A", 96),
		_solver_card("b1", "B", 0), _solver_card("b2", "B", 48), _solver_card("b3", "B", 96),
		_solver_card("c1", "C", 0), _solver_card("c2", "C", 48), _solver_card("c3", "C", 96, "stone", 1),
	]
	var stone_result: Dictionary = solver.solve(stone_cards, 7, 100000)
	Assert.is_true(bool(stone_result.get("solvable", false)), "stone-locked board is solvable")
	Assert.is_true((stone_result.get("witness", []) as Array).find("c3") >= 3, "stone card waits for a trio")
	var impossible := [
		_solver_card("a1", "A", 0, "vine"), _solver_card("a2", "A", 48, "vine"), _solver_card("a3", "A", 96, "vine"),
		_solver_card("b1", "B", 0), _solver_card("b2", "B", 48), _solver_card("b3", "B", 96),
	]
	var impossible_result: Dictionary = solver.solve(impossible, 7, 100000)
	Assert.is_false(bool(impossible_result.get("solvable", false)), "all cards of a type vine-locked is impossible")

func test_solvability_checker_understands_locks() -> void:
	var solvable := _level([
		_card("a1", "cat", 0), _card("a2", "cat", 48), _card("a3", "cat", 96),
		_card("a4", "cat", 144), _card("a5", "cat", 192),
		_lock_card("a6", "cat", 240, 0, 0, "vine"),
	])
	Assert.is_true(SolvabilityChecker.is_solvable(solvable), "SolvabilityChecker solves a vine-locked board")
	var impossible := _level([
		_lock_card("a1", "cat", 0, 0, 0, "vine"),
		_lock_card("a2", "cat", 48, 0, 0, "vine"),
		_lock_card("a3", "cat", 96, 0, 0, "vine"),
		_card("b1", "wolf", 0, 48), _card("b2", "wolf", 48, 48), _card("b3", "wolf", 96, 48),
	])
	Assert.is_false(SolvabilityChecker.is_solvable(impossible), "SolvabilityChecker rejects all-vine-locked type")

# --- Generator ----------------------------------------------------------------------------------

func test_generator_applies_locks_and_orders_deterministically() -> void:
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	var raw := LevelLoader.read_level_file("2")
	raw["mechanics"] = {
		"locks": {"vine": 4, "stone": [{"count": 2, "trios": 3}]},
		"orders": [{"type": "owl", "trios": 1, "within": 0}],
	}
	var first := LevelLoader.resolve(raw)
	var second := LevelLoader.resolve(raw)
	LevelLoader.deterministic = was
	Assert.is_false(first.has("error"), "resolves with locks: %s" % str(first.get("error", "")))
	Assert.equals(first["cards"], second["cards"], "same seed gives the same locked board")
	Assert.equals(first.get("mechanics", {}), raw["mechanics"], "mechanics passes through unchanged")
	var validation := LevelValidator.validate(first)
	Assert.is_true(validation["valid"], "locked level valid: %s" % str(validation["errors"]))
	Assert.is_true(SolvabilityChecker.is_solvable(first), "locked level is solvable")
	var vine := 0
	var stone := 0
	var stone_values: Array = []
	for card in first["cards"]:
		if str(card.get("lock_kind", "")) == "vine":
			vine += 1
		elif str(card.get("lock_kind", "")) == "stone":
			stone += 1
			stone_values.append(int(card.get("lock_trios_left", 0)))
	Assert.equals(vine, 4, "four vine locks applied")
	Assert.equals(stone, 2, "two stone locks applied")
	Assert.equals(stone_values, [3, 3], "stone locks use trios 3")

# --- Hero Orders --------------------------------------------------------------------------------

func test_hero_orders_progress_complete_fail_any_hero_and_one_at_a_time() -> void:
	var orders := HeroOrders.new([
		{"type": "owl", "trios": 2, "within": 0},
		{"type": "any_hero", "trios": 1, "within": 3},
		{"type": "cat", "trios": 1, "within": 0},
	])
	Assert.equals(orders.active_order(), {"type": "owl", "trios": 2, "progress": 0, "within": 0, "moves_left": 0}, "first order active")
	Assert.equals(orders.on_move("cat"), [] as Array[String], "wrong type does not progress the active order")
	Assert.equals(int(orders.active_order()["progress"]), 0, "later order does not progress while another is active")
	orders.on_move("owl")
	Assert.equals(int(orders.active_order()["progress"]), 1, "owl trio progresses owl order")
	Assert.equals(orders.on_move("owl"), ["order_completed"] as Array[String], "second owl trio completes order")
	Assert.equals(orders.completed_count(), 1, "completed count increments")
	Assert.equals(orders.active_order(), {"type": "any_hero", "trios": 1, "progress": 0, "within": 3, "moves_left": 3}, "next order active, same move does not consume its moves")
	Assert.equals(orders.on_move("leaf"), [] as Array[String], "non-hero leaf trio does not progress any_hero")
	Assert.equals(int(orders.active_order()["moves_left"]), 2, "within counter decrements on moves")
	Assert.equals(orders.on_move("cat"), ["order_completed"] as Array[String], "any_hero accepts a hero type trio")
	Assert.equals(orders.completed_count(), 2, "second order completed")
	Assert.equals(str(orders.active_order()["type"]), "cat", "third order active in JSON order")
	Assert.equals(orders.on_move("cat"), ["order_completed"] as Array[String], "third order completes")
	Assert.equals(orders.completed_count(), 3, "total completed 3")
	Assert.is_true(orders.is_finished(), "all orders finished")
	Assert.equals(orders.active_order(), {}, "no active order after finish")
	var failing := HeroOrders.new([
		{"type": "owl", "trios": 1, "within": 2},
		{"type": "cat", "trios": 1, "within": 0},
	])
	Assert.equals(failing.on_move("wolf"), [] as Array[String], "first move inside limit")
	Assert.equals(failing.on_move("wolf"), ["order_failed"] as Array[String], "exceeding within fails with no penalty")
	Assert.equals(failing.completed_count(), 0, "failed order is not completed")
	Assert.equals(str(failing.active_order()["type"]), "cat", "next order becomes active after failure")
	var last_move := HeroOrders.new([{"type": "owl", "trios": 1, "within": 1}])
	Assert.equals(last_move.on_move("owl"), ["order_completed"] as Array[String], "completing on the last allowed move succeeds")

func test_controller_orders_integration_and_stars_bonus() -> void:
	var level := _level([
		_card("o1", "owl", 0), _card("o2", "owl", 48), _card("o3", "owl", 96),
		_card("c1", "cat", 144), _card("c2", "cat", 192), _card("c3", "cat", 240),
	], {"orders": [{"type": "owl", "trios": 1, "within": 3}, {"type": "any_hero", "trios": 1, "within": 0}]})
	var g := GameController.new()
	g.start_level(level)
	Assert.equals(g.get_active_order(), {"type": "owl", "trios": 1, "progress": 0, "within": 3, "moves_left": 3}, "active order exposed")
	var r := g.select_card("o1")
	Assert.equals(r.get("order_events", []), [] as Array[String], "no event on first card")
	Assert.equals(int(r.get("active_order", {}).get("moves_left", -1)), 2, "move decrements moves_left")
	r = g.select_card("o2")
	Assert.equals(int(r.get("active_order", {}).get("moves_left", -1)), 1, "second move")
	r = g.select_card("o3")
	Assert.is_true((r.get("order_events", []) as Array).has("order_completed"), "trio completes active order")
	Assert.equals(int(r.get("orders_completed", -1)), 1, "result exposes total completed")
	Assert.equals(str(r.get("active_order", {}).get("type", "")), "any_hero", "next order becomes active")
	Assert.equals(int(r.get("active_order", {}).get("progress", -1)), 0, "new order starts at progress 0")
	g.select_card("c1")
	g.select_card("c2")
	r = g.select_card("c3")
	Assert.is_true((r.get("order_events", []) as Array).has("order_completed"), "any_hero completes on cat trio")
	Assert.equals(g.get_orders_completed(), 2, "controller exposes total completed")
	Assert.equals(g.get_active_order(), {}, "no active order left")
	var state := g.get_game_state()
	Assert.equals(int(state.get("orders_completed", -1)), 2, "game state exposes orders completed")
	Assert.equals(state.get("active_order", {}), {}, "game state exposes active order")
	Assert.equals(g.snapshot().orders_completed, 2, "snapshot exposes orders completed")
	# D-O1 / I-6: -10 s per completed order inside the star clock, floor 0.
	var baseline := GameController.new()
	baseline.start_level(_level([
		_card("o1", "owl", 0), _card("o2", "owl", 48), _card("o3", "owl", 96),
		_card("c1", "cat", 144), _card("c2", "cat", 192), _card("c3", "cat", 240),
	]))
	Assert.equals(baseline.calculate_stars(75), 2, "without orders 75s is 2 stars at thresholds 60/120")
	Assert.equals(g.calculate_stars(75), 3, "2 completed orders give -20 s -> 55s <= 60 -> 3 stars")
	Assert.equals(g.calculate_stars(5), 3, "star bonus floors elapsed at 0")
	Assert.equals(g.powers.counts.get("hold", 0), 0, "orders do not touch the power inventory")

func test_controller_order_fails_within_limit_and_locked_tap_does_not_tick() -> void:
	var level := _level([
		_card("o1", "owl", 0), _card("o2", "owl", 48), _card("o3", "owl", 96),
		_card("c1", "cat", 144), _card("c2", "cat", 192), _card("c3", "cat", 240),
	], {"orders": [{"type": "owl", "trios": 1, "within": 1}, {"type": "cat", "trios": 1, "within": 0}]})
	var g := GameController.new()
	g.start_level(level)
	var r := g.select_card("o1")
	Assert.equals(r.get("order_events", []), ["order_failed"] as Array[String], "limit exceeded fails the order on that move")
	Assert.equals(str(r.get("active_order", {}).get("type", "")), "cat", "next order active after failure")
	Assert.equals(g.get_orders_completed(), 0, "failed order not counted as completed")
	g.select_card("c1")
	g.select_card("c2")
	r = g.select_card("c3")
	Assert.is_true((r.get("order_events", []) as Array).has("order_completed"), "later order can still complete")
	Assert.equals(g.get_orders_completed(), 1, "completed count shows 1")

# --- Validator ----------------------------------------------------------------------------------

func test_powers_do_not_consume_order_moves() -> void:
	var mechanics := {"orders": [{"type": "owl", "trios": 1, "within": 2}]}
	var cards: Array = []
	for i in 6:
		cards.append(_card("c%d" % i, ["cat", "wolf", "owl"][i % 3], (i % 3) * 48, (i / 3) * 48, i / 3))
	var level := _level(cards, mechanics)
	var g := GameController.new()
	g.set_seed(4242)
	g.start_level(level, {"hold": 1, "undo": 1, "refresh": 1})
	Assert.equals(int(g.get_active_order().get("moves_left", -1)), 2, "order starts with within 2")
	var refresh_result := g.use_refresh()
	Assert.is_true(refresh_result["ok"], "Refresh works")
	Assert.equals(int(refresh_result.get("active_order", {}).get("moves_left", -1)), 2, "Refresh does not consume order moves_left")
	Assert.is_true((refresh_result.get("order_events", []) as Array).is_empty(), "Refresh generates no order events")
	var available_id := ""
	for c in g.board.cards:
		if c.state == Card.State.AVAILABLE and not c.is_removed():
			available_id = c.id
			break
	Assert.is_true(available_id != "", "an available card exists after Refresh")
	var select_result := g.select_card(available_id)
	Assert.is_true(select_result["ok"], "card play works")
	Assert.equals(int(select_result.get("active_order", {}).get("moves_left", -1)), 1, "card play consumes one move")
	var hold_result := g.use_hold()
	Assert.is_true(hold_result["ok"], "Hold works")
	Assert.equals(int(hold_result.get("active_order", {}).get("moves_left", -1)), 1, "Hold does not consume order moves_left")
	Assert.is_true((hold_result.get("order_events", []) as Array).is_empty(), "Hold generates no order events")
	var g2 := GameController.new()
	g2.start_level(level, {"undo": 1})
	g2.select_card("c0")
	Assert.equals(int(g2.get_active_order().get("moves_left", -1)), 1, "one card play consumed")
	var undo_result := g2.use_undo()
	Assert.is_true(undo_result["ok"], "Undo works")
	Assert.equals(int(undo_result.get("active_order", {}).get("moves_left", -1)), 1, "Undo does not consume order moves_left")
	Assert.is_true((undo_result.get("order_events", []) as Array).is_empty(), "Undo generates no order events")

func test_validator_locks_and_orders_coherence() -> void:
	var valid_level := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
		_card("c4", "cat", 144), _card("c5", "cat", 192), _card("c6", "cat", 240),
	], {
		"locks": {"vine": 1, "stone": [{"count": 1, "trios": 2}]},
		"orders": [{"type": "cat", "trios": 1, "within": 0}],
	})
	var v := LevelValidator.validate(valid_level)
	Assert.is_true(v["valid"], "locks/orders within board sizes valid: %s" % str(v["errors"]))
	var too_many_vines := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
	], {"locks": {"vine": 4}})
	v = LevelValidator.validate(too_many_vines)
	Assert.is_false(v["valid"], "vine count greater than eligible cards is invalid")
	var missing_order_type := _level([
		_card("c1", "cat", 0), _card("c2", "cat", 48), _card("c3", "cat", 96),
	], {"orders": [{"type": "owl", "trios": 1, "within": 0}]})
	v = LevelValidator.validate(missing_order_type)
	Assert.is_false(v["valid"], "order type absent from the Level is invalid")
	var no_hero := _level([
		_card("l1", "leaf", 0), _card("l2", "leaf", 48), _card("l3", "leaf", 96),
	], {"orders": [{"type": "any_hero", "trios": 1, "within": 0}]})
	v = LevelValidator.validate(no_hero)
	Assert.is_false(v["valid"], "any_hero with no hero Card Type in the Level is invalid")
	var unfair_cards: Array = []
	for i in 6:
		unfair_cards.append(_lock_card("c%d" % i, "cat", i * 48, 0, 0, "vine" if i < 4 else ""))
	var unfair := _level(unfair_cards, {"locks": {"vine": 4}})
	v = LevelValidator.validate(unfair)
	Assert.is_false(v["valid"], "vine locks leaving too few unlocked cards to open are invalid")
	var bad_stone := _level([
		_lock_card("c1", "cat", 0, 0, 0, "stone", 0),
		_card("c2", "cat", 48), _card("c3", "cat", 96),
	])
	v = LevelValidator.validate(bad_stone)
	Assert.is_false(v["valid"], "stone lock with counter 0 is invalid")

func test_shipped_levels_have_no_locks_or_orders() -> void:
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	for id in ["1", "8", "15"]:
		var level := LevelLoader.load_level(id, LevelConfig.canonical_portrait_envelope())
		Assert.is_false(level.has("error"), "level %s loads" % id)
		for card in level["cards"]:
			Assert.is_false(card.has("lock_kind") or card.has("lock_trios_left"), "level %s card has no lock keys without mechanics" % id)
		var g := GameController.new()
		g.start_level(level)
		Assert.equals(g.get_active_order(), {}, "level %s has no active order" % id)
		Assert.equals(g.get_orders_completed(), 0, "level %s has no orders completed" % id)
	LevelLoader.deterministic = was
