extends RefCounted

const BASE_MECHANICS := {
	"veil": {"buried": 0.6, "blind": 3},
	"joker": {"board": 1},
	"locks": {"vine": 4, "stone": [{"count": 2, "trios": 3}]},
	"orders": [{"type": "owl", "trios": 2, "within": 0}, {"type": "any_hero", "trios": 1, "within": 6}],
	"gust": {"every": 8, "veil": 2},
	"invasion": {"every": 5},
}

func _base_level() -> Dictionary:
	return {
		"id": "x",
		"clearing_capacity": 7,
		"cards": [
			{"id": "a", "type": "cat", "x": 0, "y": 0, "layer": 0},
			{"id": "b", "type": "cat", "x": 48, "y": 0, "layer": 0},
			{"id": "c", "type": "cat", "x": 96, "y": 0, "layer": 0},
		],
		"deck_a": [],
		"deck_b": [],
		"time_thresholds": {"three_stars": 60, "two_stars": 120},
	}

func _cards_for_types(types: Array) -> Array:
	var cards: Array = []
	for i in types.size():
		cards.append({"id": "c%d" % (i + 1), "type": str(types[i]), "x": i * 48, "y": 0, "layer": 0})
	return cards

func _level_with(mechanics) -> Dictionary:
	var level := _base_level()
	# Craft a matching board for Joker counts, locks and orders so this suite keeps testing the
	# mechanics schema itself; the count/lock/order coherence has its own F3/F4 suites.
	if mechanics is Dictionary:
		var joker_count := -1
		if mechanics.get("joker", null) is Dictionary:
			var board_value = mechanics["joker"].get("board", null)
			if (typeof(board_value) == TYPE_INT or typeof(board_value) == TYPE_FLOAT) and float(board_value) == floorf(float(board_value)):
				var candidate := int(board_value)
				if candidate >= 0 and candidate <= 3:
					joker_count = candidate
		var has_locks_block := mechanics.get("locks", null) is Dictionary
		var has_orders_block := mechanics.get("orders", null) is Array and not (mechanics["orders"] as Array).is_empty()
		if joker_count >= 0 or has_locks_block or has_orders_block:
			var counts := {}
			if joker_count == 1:
				counts["cat"] = 2
			elif joker_count == 2:
				counts["cat"] = 2
				counts["wolf"] = 2
			else:
				counts["cat"] = 3
			if has_orders_block:
				for raw_order in mechanics["orders"]:
					if not (raw_order is Dictionary):
						continue
					var order_type := str(raw_order.get("type", ""))
					if order_type != "" and order_type != LevelMechanics.ANY_HERO and not counts.has(order_type):
						counts[order_type] = 3
			var needed_locks := 0
			if has_locks_block:
				var locks: Dictionary = mechanics["locks"]
				needed_locks += int(locks.get("vine", 0))
				var stone = locks.get("stone", [])
				if stone is Array:
					for entry in stone:
						if entry is Dictionary:
							needed_locks += int(entry.get("count", 0))
			var normal_total := 0
			for t in counts:
				normal_total += int(counts[t])
			while normal_total < needed_locks:
				counts["leaf"] = int(counts.get("leaf", 0)) + 3
				normal_total += 3
			var types: Array = []
			for t in counts:
				for _i in int(counts[t]):
					types.append(str(t))
			if joker_count > 0:
				for _i in joker_count:
					types.append("joker")
			level["cards"] = _cards_for_types(types)
	if mechanics is Dictionary and mechanics.get("invasion", null) is Dictionary and str(mechanics["invasion"].get("every", "")) != "0":
		level["deck_a"] = ["cat", "cat", "cat"]
	level["mechanics"] = mechanics
	return level

func test_valid_blocks_pass_validation() -> void:
	Assert.is_true(LevelValidator.validate(_base_level())["valid"], "base level without mechanics is valid")
	var cases: Array = [
		{},
		{"veil": {"buried": 0.0, "blind": 0}},
		{"veil": {"buried": 1.0, "blind": 3}},
		{"veil": {"buried": 0.4}},
		{"joker": {"board": 0}},
		{"joker": {"board": 3}},
		{"locks": {"vine": 0}},
		{"locks": {"vine": 4, "stone": [{"count": 2, "trios": 3}]}},
		{"orders": []},
		{"orders": [{"type": "owl", "trios": 1, "within": 0}, {"type": "any_hero", "trios": 2, "within": 6}, {"type": "frog", "trios": 1, "within": 0}]},
		{"gust": {"every": 1, "veil": 1}},
		{"invasion": {"every": 1}},
		BASE_MECHANICS,
	]
	for mechanics in cases:
		var v: Dictionary = LevelValidator.validate(_level_with(mechanics))
		Assert.is_true(v["valid"], "mechanics %s valid: %s" % [str(mechanics), str(v["errors"])])

func test_invalid_blocks_fail_validation() -> void:
	var cases: Array = [
		{"veil": {"buried": -0.1, "blind": 0}},
		{"veil": {"buried": 1.01, "blind": 0}},
		{"veil": {"buried": "x", "blind": 0}},
		{"veil": {"buried": 0.5, "blind": -1}},
		{"veil": {"buried": 0.5, "blind": 4}},
		{"veil": {"buried": 0.5, "blind": 1.5}},
		{"veil": {"buried": 0.5, "blind": 0, "extra": 1}},
		{"joker": {"board": -1}},
		{"joker": {"board": 4}},
		{"joker": {"board": 1.5}},
		{"joker": {"board": 1, "extra": true}},
		{"locks": {"vine": -1}},
		{"locks": {"vine": 1, "stone": "x"}},
		{"locks": {"vine": 1, "stone": ["x"]}},
		{"locks": {"vine": 1, "stone": [{"count": 0, "trios": 1}]}},
		{"locks": {"vine": 1, "stone": [{"count": 1, "trios": 0}]}},
		{"locks": {"vine": 1, "stone": [{"count": 1, "trios": 1, "extra": 2}]}},
		{"locks": {"vine": 1, "extra": 2}},
		{"orders": {"type": "owl", "trios": 1, "within": 0}},
		{"orders": [{"type": "owl", "trios": 1, "within": 0}, {"type": "owl", "trios": 1, "within": 0}, {"type": "owl", "trios": 1, "within": 0}, {"type": "owl", "trios": 1, "within": 0}]},
		{"orders": [{"type": "dragon", "trios": 1, "within": 0}]},
		{"orders": [{"type": "owl", "trios": 0, "within": 0}]},
		{"orders": [{"type": "owl", "trios": 1, "within": -1}]},
		{"orders": [{"type": "owl", "trios": 1, "within": 0, "extra": 1}]},
		{"orders": ["x"]},
		{"gust": {"every": 0, "veil": 1}},
		{"gust": {"every": 1, "veil": 0}},
		{"gust": {"every": 1}},
		{"gust": {"every": 1, "veil": 1, "extra": 2}},
		{"invasion": {"every": 0}},
		{"invasion": {"every": 1, "extra": 2}},
		{"unknown": {}},
		{"veil": 5},
		{"joker": []},
		{"locks": "x"},
		{"gust": 3},
		{"invasion": null},
	]
	for mechanics in cases:
		var v: Dictionary = LevelValidator.validate(_level_with(mechanics))
		Assert.is_false(v["valid"], "mechanics %s must be invalid" % str(mechanics))
		Assert.is_true(v["errors"].size() > 0, "invalid mechanics produce an error: %s" % str(mechanics))
	var not_object := _level_with(5)
	Assert.is_false(LevelValidator.validate(not_object)["valid"], "mechanics must be an object")

func test_from_dict_to_dict_round_trip() -> void:
	var m := LevelMechanics.from_dict(BASE_MECHANICS)
	Assert.is_false(m.is_empty(), "full mechanics is not empty")
	Assert.is_true(m.has_veil(), "has veil")
	Assert.is_true(m.has_joker(), "has joker")
	Assert.is_true(m.has_locks(), "has locks")
	Assert.is_true(m.has_orders(), "has orders")
	Assert.is_true(m.has_gust(), "has gust")
	Assert.is_true(m.has_invasion(), "has invasion")
	Assert.equals(m.to_dict(), BASE_MECHANICS, "to_dict matches the normalized input")
	var again := LevelMechanics.from_dict(m.to_dict())
	Assert.equals(again.to_dict(), m.to_dict(), "from_dict(to_dict) round-trips")
	Assert.equals(again.veil_buried, 0.6, "buried survives")
	Assert.equals(again.veil_blind, 3, "blind survives")
	Assert.equals(again.joker_board, 1, "joker board survives")
	Assert.equals(again.locks_vine, 4, "vine survives")
	Assert.equals(again.locks_stone, [{"count": 2, "trios": 3}], "stone survives")
	Assert.equals(again.orders, BASE_MECHANICS["orders"], "orders survive")
	Assert.equals(again.gust_every, 8, "gust every survives")
	Assert.equals(again.gust_veil, 2, "gust veil survives")
	Assert.equals(again.invasion_every, 5, "invasion every survives")

func test_empty_mechanics_defaults_off() -> void:
	for m in [LevelMechanics.new(), LevelMechanics.from_dict({})]:
		Assert.is_true(m.is_empty(), "empty mechanics is empty")
		Assert.is_false(m.has_veil(), "veil off")
		Assert.is_false(m.has_joker(), "joker off")
		Assert.is_false(m.has_locks(), "locks off")
		Assert.is_false(m.has_orders(), "orders off")
		Assert.is_false(m.has_gust(), "gust off")
		Assert.is_false(m.has_invasion(), "invasion off")
		Assert.equals(m.to_dict(), {}, "empty mechanics serializes to {}")
	var only_veil := LevelMechanics.from_dict({"veil": {"buried": 0.4}})
	Assert.is_true(only_veil.has_veil(), "buried alone enables veil")
	Assert.is_false(only_veil.has_joker(), "other blocks stay off")
	Assert.equals(only_veil.to_dict(), {"veil": {"buried": 0.4, "blind": 0}}, "partial veil normalizes")

func test_controller_holds_mechanics_and_empty_when_absent() -> void:
	var controller := GameController.new()
	Assert.is_true(controller.get_mechanics().is_empty(), "new controller has empty mechanics")
	var level := _base_level()
	level["mechanics"] = BASE_MECHANICS
	controller.start_level(level)
	var m := controller.get_mechanics()
	Assert.is_true(m.has_veil() and m.has_joker() and m.has_locks() and m.has_orders() and m.has_gust() and m.has_invasion(), "controller exposes level mechanics")
	Assert.equals(m.to_dict(), BASE_MECHANICS, "controller mechanics match the level")
	controller.start_level(_base_level())
	Assert.is_true(controller.get_mechanics().is_empty(), "level without mechanics gives empty mechanics")

func test_loader_resolve_passes_mechanics_through() -> void:
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	var raw := LevelLoader.read_level_file("1")
	raw["mechanics"] = BASE_MECHANICS
	var resolved := LevelLoader.resolve(raw)
	Assert.is_false(resolved.has("error"), "level 1 resolves with mechanics")
	Assert.equals(resolved.get("mechanics", {}), BASE_MECHANICS, "resolve passes mechanics unchanged")
	var plain := LevelLoader.read_level_file("1")
	var resolved_plain := LevelLoader.resolve(plain)
	Assert.is_false(resolved_plain.has("error"), "level 1 resolves without mechanics")
	Assert.is_false(resolved_plain.has("mechanics"), "absent mechanics stays absent")
	var controller := GameController.new()
	controller.start_level(resolved)
	Assert.equals(controller.get_mechanics().to_dict(), BASE_MECHANICS, "game controller reads resolved mechanics")
	LevelLoader.deterministic = was

func test_shipped_levels_1_to_15_still_valid() -> void:
	var was := LevelLoader.deterministic
	LevelLoader.deterministic = true
	var ids: Array = LevelLoader.load_all_level_ids()
	Assert.equals(ids.size(), 30, "30 shipped Levels")
	for n in range(1, 16):
		var id := str(n)
		var level: Dictionary = LevelLoader.load_level(id)
		Assert.is_false(level.has("error"), "level %s loads" % id)
		var v: Dictionary = LevelValidator.validate(level)
		Assert.is_true(v["valid"], "level %s valid: %s" % [id, str(v["errors"])])
		Assert.is_false(level.has("mechanics"), "level %s has no mechanics block" % id)
	LevelLoader.deterministic = was
