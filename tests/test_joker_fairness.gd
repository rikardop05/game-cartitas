extends RefCounted

# J-1: the Joker only completes a pair whose type cannot close without it (the remaining total
# of that type, mod 3, is 2). A pair of a type whose total is a multiple of 3 leaves the Joker
# waiting. The robot below plays every Level that has a Joker at random for many seeds and counts
# games that end stuck: the board and both Support Decks empty while the Clearing Zone still holds
# cards that can never close.

const ROBOT_SEEDS := 300
const ROBOT_GUARD := 4000
# Level 17 seed that deadlocked before J-1 (greedy robot, zone leaf, leaf, duck): the real
# Level's replay guards the fix.
const DEADLOCK_SEED := 0

func _joker_level_ids() -> Array:
	var ids: Array = []
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	for level in range(1, 31):
		var raw: Dictionary = LevelLoader.read_level_file(str(level))
		var mechanics: Dictionary = raw.get("mechanics", {})
		if mechanics.has("joker"):
			ids.append(str(level))
	LevelLoader.deterministic = was
	return ids

func _robot_actions(g: GameController) -> Array:
	var out: Array = []
	if not g.zone.is_full():
		for c in g.board.cards:
			if c.location != Card.Location.BOARD or c.is_removed():
				continue
			if c.state != Card.State.AVAILABLE or c.is_locked():
				continue
			out.append({"action": "select_card", "card_id": c.id})
		if not g.deck_a.is_empty():
			out.append({"action": "use_deck", "deck": "a"})
		if not g.deck_b.is_empty():
			out.append({"action": "use_deck", "deck": "b"})
		for c in g.reserve:
			out.append({"action": "return_from_reserve", "card_id": c.id})
	if g.powers.has("hold") and g.zone.size() > 0:
		out.append({"action": "use_hold"})
	if g.powers.has("undo") and g.zone.size() > 0:
		out.append({"action": "use_undo"})
	return out

# Stuck: nothing can enter the Zone any more (board and decks empty, reserve empty) and the Zone
# holds no trio, no pair a Joker could complete (everything left is in the zone, so a pair needs
# the Joker: its total is 2 mod 3) and no three Jokers.
func _deadlocked(g: GameController) -> bool:
	if g.board.remaining_count() > 0 or not g.deck_a.is_empty() or not g.deck_b.is_empty():
		return false
	if g.zone.size() == 0 or not g.reserve.is_empty():
		return false
	var counts := {}
	for c in g.zone.cards:
		counts[c.type] = int(counts.get(c.type, 0)) + 1
	var jokers := int(counts.get(CardTypeRegistry.JOKER, 0))
	for raw_type in counts:
		var card_type := str(raw_type)
		if card_type == CardTypeRegistry.JOKER:
			continue
		var count := int(counts[raw_type])
		if count >= 3:
			return false
		if count == 2 and jokers >= 1:
			return false
	if jokers >= 3:
		return false
	return true

func _zone_text(g: GameController) -> String:
	var types: Array = []
	for c in g.zone.cards:
		types.append(c.type)
	return str(types)

func _action_type(g: GameController, action: Dictionary) -> String:
	match str(action["action"]):
		"select_card":
			var card := g.board.get_card(str(action["card_id"]))
			return card.type if card != null else ""
		"use_deck":
			var deck := g.deck_a if str(action["deck"]) == "a" else g.deck_b
			return deck.current_type()
		"return_from_reserve":
			for c in g.reserve:
				if c.id == str(action["card_id"]):
					return c.type
	return ""

func _zone_has_pair(g: GameController) -> bool:
	var counts := {}
	for c in g.zone.cards:
		counts[c.type] = int(counts.get(c.type, 0)) + 1
	for raw_type in counts:
		if str(raw_type) != CardTypeRegistry.JOKER and int(counts[raw_type]) == 2:
			return true
	return false

# A greedy but still random player: among the legal choices it prefers the card that closes or
# advances a Zone type (the best score), then picks one of the ties at random.
func _robot_pick(g: GameController, actions: Array, rng: RandomNumberGenerator) -> Dictionary:
	var best: Array = []
	var best_score := -100
	for action in actions:
		var score := -1
		var kind := str(action["action"])
		if kind != "use_hold" and kind != "use_undo":
			var card_type := _action_type(g, action)
			score = g.zone.count_of_type(card_type)
			if card_type == CardTypeRegistry.JOKER:
				score = 2 if _zone_has_pair(g) else 0
		if score > best_score:
			best_score = score
			best = [action]
		elif score == best_score:
			best.append(action)
	return best[rng.randi_range(0, best.size() - 1)]

# One random game: legal choices only, seeded so the run is reproducible.
func _play_robot(level: Dictionary, seed_value: int) -> Dictionary:
	var g := GameController.new()
	g.set_seed(seed_value)
	g.start_level(level.duplicate(true), {"hold": 3, "undo": 3, "refresh": 3})
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var guard := 0
	while g.status == GameController.Status.PLAYING and guard < ROBOT_GUARD:
		guard += 1
		if _deadlocked(g):
			return {"stuck": true, "zone": _zone_text(g), "moves": guard, "status": g.status, "board": g.board.remaining_count(), "zone_size": g.zone.size()}
		var actions := _robot_actions(g)
		if actions.is_empty():
			break
		var action: Dictionary = _robot_pick(g, actions, rng)
		if str(action["action"]) == "select_card":
			g.select_card(str(action["card_id"]))
		elif str(action["action"]) == "use_deck":
			g.use_deck(str(action["deck"]))
		elif str(action["action"]) == "use_hold":
			g.use_hold()
		elif str(action["action"]) == "use_undo":
			g.use_undo()
		else:
			g.return_from_reserve(str(action["card_id"]))
	return {"stuck": false, "zone": _zone_text(g), "moves": guard, "status": g.status, "board": g.board.remaining_count(), "zone_size": g.zone.size()}

func test_robot_never_deadlocks_joker_levels() -> void:
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	for level_id in _joker_level_ids():
		var level: Dictionary = LevelLoader.load_level(level_id, LevelConfig.canonical_portrait_envelope())
		Assert.is_false(level.has("error"), "joker level %s loads" % level_id)
		if level.has("error"):
			continue
		var stuck := 0
		var first_stuck := -1
		var first_zone := ""
		for seed_value in ROBOT_SEEDS:
			var result := _play_robot(level, seed_value)
			if bool(result["stuck"]):
				stuck += 1
				if first_stuck < 0:
					first_stuck = seed_value
					first_zone = str(result["zone"])
		print("ROBOT level %s: %d of %d games deadlocked (first seed %d, zone %s)" % [level_id, stuck, ROBOT_SEEDS, first_stuck, first_zone])
		Assert.equals(stuck, 0, "level %s: %d of %d random games deadlock with the board and decks empty" % [level_id, stuck, ROBOT_SEEDS])
	LevelLoader.deterministic = was

# J-1: the Joker waits while the pair's type can still close by itself (its whole remaining
# total is a multiple of 3) and completes the pair that really needs it instead.
func test_unit_joker_waits_for_a_type_that_needs_it() -> void:
	var counts := {"mouse": 2, "joker": 1}
	var remaining := {"mouse": 1}
	var decision := JokerRules.resolve_after_add(counts, CardTypeRegistry.JOKER, ["mouse", "joker"], remaining)
	Assert.equals(str(decision["kind"]), "", "the Joker waits while the mouse can close alone")
	counts = {"mouse": 2, "frog": 2, "joker": 1}
	decision = JokerRules.resolve_after_add(counts, CardTypeRegistry.JOKER, ["mouse", "frog", "joker"], remaining)
	Assert.equals(str(decision["kind"]), "pair_joker", "the Joker completes the frog pair")
	Assert.equals(str(decision["type"]), "frog", "the type that needs it wins over the earlier mouse pair")
	counts = {"mouse": 2, "joker": 1}
	decision = JokerRules.resolve_after_add(counts, CardTypeRegistry.JOKER, ["mouse", "joker"])
	Assert.equals(str(decision["type"]), "mouse", "an unknown outside keeps the first pair")
	decision = JokerRules.resolve_after_add({"joker": 3}, CardTypeRegistry.JOKER, ["joker"], remaining)
	Assert.equals(str(decision["kind"]), "joker_trio", "three Jokers close among themselves")

# The Zone keeps its Joker while a pair can still be completed from outside, then spends it on
# the type that cannot.
func test_zone_manager_keeps_the_joker_for_the_type_that_needs_it() -> void:
	var zone := ClearingZoneManager.new(7)
	for entry in [["m1", "mouse"], ["m2", "mouse"], ["j", "joker"]]:
		zone.add(Card.new(str(entry[0]), str(entry[1])))
	var matched := zone.resolve_matches(CardTypeRegistry.JOKER, {"mouse": 1})
	Assert.equals(matched.size(), 0, "the zone keeps the Joker while a mouse is still outside")
	zone.add(Card.new("m3", "mouse"))
	matched = zone.resolve_matches("mouse", {"mouse": 0})
	Assert.equals(matched.size(), 3, "the third mouse closes the trio without the Joker")
	Assert.equals(zone.joker_count(), 1, "the Joker is still in the zone")
	zone.add(Card.new("f1", "frog"))
	zone.add(Card.new("f2", "frog"))
	matched = zone.resolve_matches("frog", {})
	Assert.equals(matched.size(), 3, "the frog pair then completes with the waiting Joker")

# The real Level 17 replay of a seed that used to end with the board and decks empty and an
# unclosable zone.
func test_real_level_17_seed_no_longer_deadlocks() -> void:
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	var level: Dictionary = LevelLoader.load_level("17", LevelConfig.canonical_portrait_envelope())
	LevelLoader.deterministic = was
	Assert.is_false(level.has("error"), "level 17 loads")
	if level.has("error"):
		return
	var result := _play_robot(level, DEADLOCK_SEED)
	Assert.is_false(bool(result["stuck"]), "level 17 seed %d no longer deadlocks (zone %s)" % [DEADLOCK_SEED, str(result["zone"])])

# The pure solver follows J-1 too: the Joker waits instead of being spent on a pair whose type
# can still close by itself. Here the Joker sits on A3, which sits on two Bs, so the only order
# is A1, A2, Joker: the cat total is 3 (a multiple of 3) and the Joker must stay for the wolf pair.
func test_solver_waits_instead_of_wasting_the_joker() -> void:
	var cards := [
		{"id": "a1", "type": "cat", "rect": Rect2(Vector2(48, 0), Vector2(48, 48)), "layer": 0},
		{"id": "a2", "type": "cat", "rect": Rect2(Vector2(96, 0), Vector2(48, 48)), "layer": 0},
		{"id": "j", "type": "joker", "rect": Rect2(Vector2(0, 0), Vector2(48, 48)), "layer": 2},
		{"id": "a3", "type": "cat", "rect": Rect2(Vector2(0, 0), Vector2(48, 48)), "layer": 1},
		{"id": "b1", "type": "wolf", "rect": Rect2(Vector2(0, 0), Vector2(48, 48)), "layer": 0},
		{"id": "b2", "type": "wolf", "rect": Rect2(Vector2(0, 0), Vector2(48, 48)), "layer": 0},
	]
	var solver: RefCounted = load("res://scripts/core/board_solvability_solver.gd").new()
	var result: Dictionary = solver.solve(cards, 7, 100000)
	Assert.is_true(bool(result.get("solvable", false)), "the solver keeps the Joker for the pair that needs it")
