extends RefCounted

# Modo Memoria core rules (docs/spec-levels-16-30-memory.md §5.2 and §8).
# Pure domain tests, no scene tree.

const DOWN := MemoryGame.CardState.DOWN
const UP := MemoryGame.CardState.UP
const MATCHED := MemoryGame.CardState.MATCHED

func _card_types() -> Array[String]:
	var types: Array[String] = []
	for t in CardTypeRegistry.all_types():
		var name := String(t)
		if name != "crystal" and name != MemoryGame.JOKER_TYPE:
			types.append(name)
	return types

func _game(table: int = 5, seed_value: int = 100) -> MemoryGame:
	return MemoryGame.new(table, seed_value, _card_types())

func _find_down(game: MemoryGame, card_type: String = "", exclude: int = -1, exclude2: int = -1) -> int:
	for i in game.card_count():
		if i == exclude or i == exclude2:
			continue
		if game.card_state(i) != DOWN:
			continue
		if card_type == "" or game.card_type(i) == card_type:
			return i
	return -1

func _find_pair_indices(game: MemoryGame) -> Array[int]:
	for i in game.card_count():
		if game.card_state(i) != DOWN:
			continue
		var t := game.card_type(i)
		if t == MemoryGame.JOKER_TYPE:
			continue
		for j in range(i + 1, game.card_count()):
			if game.card_state(j) == DOWN and game.card_type(j) == t:
				return [i, j]
	return []

func _find_mismatch_indices(game: MemoryGame) -> Array[int]:
	for i in game.card_count():
		if game.card_state(i) != DOWN:
			continue
		var ti := game.card_type(i)
		if ti == MemoryGame.JOKER_TYPE:
			continue
		for j in range(i + 1, game.card_count()):
			if game.card_state(j) != DOWN:
				continue
			var tj := game.card_type(j)
			if tj != ti and tj != MemoryGame.JOKER_TYPE:
				return [i, j]
	return []

func test_tables_match_spec_grids_and_card_counts() -> void:
	var expected := [
		{"portrait": Vector2i(3, 4), "landscape": Vector2i(4, 3), "pairs": 6, "jokers": 0},
		{"portrait": Vector2i(4, 4), "landscape": Vector2i(4, 4), "pairs": 8, "jokers": 0},
		{"portrait": Vector2i(4, 5), "landscape": Vector2i(5, 4), "pairs": 10, "jokers": 0},
		{"portrait": Vector2i(4, 6), "landscape": Vector2i(6, 4), "pairs": 12, "jokers": 0},
		{"portrait": Vector2i(5, 6), "landscape": Vector2i(6, 5), "pairs": 14, "jokers": 2},
	]
	Assert.equals(MemoryGame.TABLES.size(), 5, "there are 5 memory tables")
	var types := _card_types()
	Assert.equals(types.size(), 14, "the pool is the 14 card types with art (no crystal)")
	for i in expected.size():
		var table := i + 1
		var def: Dictionary = MemoryGame.TABLES[i]
		Assert.equals(def["portrait"], expected[i]["portrait"], "table %d portrait grid" % table)
		Assert.equals(def["landscape"], expected[i]["landscape"], "table %d landscape grid" % table)
		Assert.equals(int(def["pairs"]), int(expected[i]["pairs"]), "table %d pairs" % table)
		Assert.equals(int(def["jokers"]), int(expected[i]["jokers"]), "table %d jokers" % table)
		var portrait: Vector2i = def["portrait"]
		var landscape: Vector2i = def["landscape"]
		var total: int = int(def["pairs"]) * 2 + int(def["jokers"])
		Assert.equals(portrait.x * portrait.y, total, "table %d portrait grid holds every card" % table)
		Assert.equals(landscape.x * landscape.y, total, "table %d landscape grid holds every card" % table)
		Assert.equals(MemoryGame.grid_size(table, false), expected[i]["portrait"], "table %d grid_size portrait" % table)
		Assert.equals(MemoryGame.grid_size(table, true), expected[i]["landscape"], "table %d grid_size landscape" % table)
		var game := _game(table, 555)
		Assert.equals(game.card_count(), total, "table %d card_count" % table)
		var counts := {}
		for c in game.card_count():
			var t := game.card_type(c)
			counts[t] = int(counts.get(t, 0)) + 1
		Assert.equals(int(counts.get(MemoryGame.JOKER_TYPE, 0)), int(expected[i]["jokers"]), "table %d joker count" % table)
		var pair_types := 0
		for t in counts:
			if t == MemoryGame.JOKER_TYPE:
				continue
			pair_types += 1
			Assert.equals(int(counts[t]), 2, "table %d type %s appears as a pair" % [table, t])
		Assert.equals(pair_types, int(expected[i]["pairs"]), "table %d distinct pair types" % table)

func test_correct_pair_matches_and_scores() -> void:
	var game := _game()
	var pair := _find_pair_indices(game)
	Assert.equals(pair.size(), 2, "table 5 has a regular pair")
	var first := game.flip(pair[0])
	Assert.equals(first["event"], "first", "the first tap opens a card")
	Assert.equals(first["points"], 0, "the first tap scores nothing yet")
	Assert.equals(game.card_state(pair[0]), UP, "the first card is UP")
	Assert.equals(game.attempts, 0, "a single tap is not an attempt")
	var second := game.flip(pair[1])
	Assert.equals(second["event"], "match", "same type matches")
	Assert.equals(second["points"], 100, "the first pair is worth 100 at x1")
	Assert.equals(game.score, 100, "score counts the pair")
	Assert.equals(game.attempts, 1, "a pair of taps is one attempt")
	Assert.equals(game.card_state(pair[0]), MATCHED, "first card is MATCHED")
	Assert.equals(game.card_state(pair[1]), MATCHED, "second card is MATCHED")
	Assert.equals(game.combo_multiplier, 1, "the first pair is x1")
	Assert.equals(game.max_combo, 1, "max combo sees the first match")
	Assert.equals(game.misses_in_a_row, 0, "no misses")
	Assert.is_false(game.is_finished(), "cards are still down")

func test_up_and_matched_cards_are_ignored() -> void:
	var game := _game()
	var pair := _find_pair_indices(game)
	game.flip(pair[0])
	var repeat_up := game.flip(pair[0])
	Assert.equals(repeat_up["event"], "ignored", "tapping an UP card again is ignored")
	Assert.equals(repeat_up["indices"], [pair[0]], "ignored reports the touched index")
	Assert.equals(game.attempts, 0, "ignored tap never counts as an attempt")
	game.flip(pair[1])
	var done := game.flip(pair[0])
	Assert.equals(done["event"], "ignored", "tapping a MATCHED card is ignored")
	Assert.equals(game.score, 100, "ignored tap does not change score")
	var out_of_range := game.flip(-1)
	Assert.equals(out_of_range["event"], "ignored", "invalid index is ignored")

func test_wrong_pair_mismatch_and_unflip() -> void:
	var game := _game()
	var pair := _find_mismatch_indices(game)
	Assert.equals(pair.size(), 2, "table 5 has two different types")
	game.flip(pair[0])
	var res := game.flip(pair[1])
	Assert.equals(res["event"], "mismatch", "different types mismatch")
	Assert.equals(res["points"], 0, "the penalty respects the zero floor")
	Assert.equals(game.score, 0, "score stays at zero")
	Assert.equals(game.attempts, 1, "a mismatch is one attempt")
	Assert.equals(game.combo_multiplier, 1, "combo goes back to x1 on a miss")
	Assert.equals(game.misses_in_a_row, 1, "misses in a row rises")
	Assert.equals(game.card_state(pair[0]), UP, "mismatched card stays UP while pending")
	Assert.equals(game.card_state(pair[1]), UP, "both stay UP while pending")
	Assert.is_true(game.resolve_pending(), "resolve_pending flips the pair back")
	Assert.equals(game.card_state(pair[0]), DOWN, "first card is DOWN again")
	Assert.equals(game.card_state(pair[1]), DOWN, "second card is DOWN again")
	Assert.is_false(game.resolve_pending(), "resolve_pending with nothing pending is a no-op")

func test_miss_penalty_is_ten_with_zero_floor() -> void:
	var game := _game()
	var miss := _find_mismatch_indices(game)
	for i in 3:
		game.flip(miss[0])
		var res := game.flip(miss[1])
		Assert.equals(res["event"], "mismatch", "miss %d" % (i + 1))
		Assert.equals(res["points"], 0, "miss %d cannot take points below zero" % (i + 1))
		Assert.equals(game.score, 0, "score stays at zero")
		Assert.equals(game.attempts, i + 1, "attempts count every turn")
		Assert.equals(game.misses_in_a_row, i + 1, "misses in a row %d" % (i + 1))
		game.resolve_pending()
	var pair := _find_pair_indices(game)
	game.flip(pair[0])
	game.flip(pair[1])
	Assert.equals(game.score, 100, "a pair after misses gives 100")
	Assert.equals(game.misses_in_a_row, 0, "a match clears misses in a row")
	var miss2 := _find_mismatch_indices(game)
	game.flip(miss2[0])
	var penalty := game.flip(miss2[1])
	Assert.equals(penalty["points"], -10, "a miss with points on the board subtracts 10")
	Assert.equals(game.score, 90, "score after the penalty")

func test_third_touch_resolves_pending_and_opens_new_card() -> void:
	var game := _game()
	var miss := _find_mismatch_indices(game)
	game.flip(miss[0])
	game.flip(miss[1])
	var third := _find_down(game, "", miss[0], miss[1])
	Assert.is_true(third >= 0, "there is another card to tap")
	var res := game.flip(third)
	Assert.equals(res["event"], "first", "the third tap opens the new card")
	Assert.equals(res["indices"], [third], "result points at the newly opened card")
	Assert.equals(res.get("resolved", []), miss, "result reports the resolved pending pair")
	Assert.equals(game.card_state(miss[0]), DOWN, "first pending card was flipped back")
	Assert.equals(game.card_state(miss[1]), DOWN, "second pending card was flipped back")
	Assert.equals(game.card_state(third), UP, "the new card is UP")
	Assert.equals(game.attempts, 1, "the third tap did not add an attempt yet")

func test_joker_with_card_matches_the_whole_pair() -> void:
	var game := _game()
	var joker := _find_down(game, MemoryGame.JOKER_TYPE)
	var x_index := -1
	for i in game.card_count():
		if game.card_state(i) != DOWN:
			continue
		var t := game.card_type(i)
		if t != MemoryGame.JOKER_TYPE:
			x_index = i
			break
	Assert.is_true(joker >= 0 and x_index >= 0, "table 5 has jokers and regular cards")
	var x_type := game.card_type(x_index)
	var partner := _find_down(game, x_type, x_index)
	Assert.is_true(partner >= 0, "the other copy of X exists")
	game.flip(joker)
	var res := game.flip(x_index)
	Assert.equals(res["event"], "joker_match", "joker + X is a joker match")
	Assert.equals(res["points"], 100, "the joker pair counts as a normal pair")
	Assert.equals(game.score, 100, "score after the joker match")
	Assert.equals(game.combo_multiplier, 1, "the joker pair raises the combo")
	Assert.equals(game.attempts, 1, "the joker pair is one attempt")
	Assert.equals(game.card_state(joker), MATCHED, "joker is MATCHED")
	Assert.equals(game.card_state(x_index), MATCHED, "X is MATCHED")
	Assert.equals(game.card_state(partner), MATCHED, "the partner of X is MATCHED automatically")
	Assert.is_true(res["indices"].has(joker) and res["indices"].has(x_index) and res["indices"].has(partner),
		"result indices include joker, X and its partner")
	Assert.is_false(game.peek_requested, "joker + X does not request a peek")
	# Reverse order works the same: X first, joker second.
	var reverse := _game()
	var rjoker := _find_down(reverse, MemoryGame.JOKER_TYPE)
	var rx := -1
	for i in reverse.card_count():
		if reverse.card_state(i) == DOWN and reverse.card_type(i) != MemoryGame.JOKER_TYPE:
			rx = i
			break
	var rpartner := _find_down(reverse, reverse.card_type(rx), rx)
	reverse.flip(rx)
	var rres := reverse.flip(rjoker)
	Assert.equals(rres["event"], "joker_match", "X + joker in reverse order")
	Assert.equals(reverse.card_state(rpartner), MATCHED, "reverse order also matches the partner")

func test_two_jokers_match_and_request_peek() -> void:
	var game := _game()
	var j1 := _find_down(game, MemoryGame.JOKER_TYPE)
	var j2 := _find_down(game, MemoryGame.JOKER_TYPE, j1)
	Assert.is_true(j1 >= 0 and j2 >= 0, "table 5 has two jokers")
	game.flip(j1)
	var res := game.flip(j2)
	Assert.equals(res["event"], "joker_pair", "two jokers match each other")
	Assert.equals(res["points"], 100, "two jokers are worth a normal pair")
	Assert.equals(game.score, 100, "score after the joker pair")
	Assert.equals(game.attempts, 1, "the joker pair is one attempt")
	Assert.equals(game.card_state(j1), MATCHED, "first joker MATCHED")
	Assert.equals(game.card_state(j2), MATCHED, "second joker MATCHED")
	Assert.is_true(game.peek_requested, "two jokers request the 1 s peek")
	Assert.is_true(game.consume_peek(), "consume_peek returns true once")
	Assert.is_false(game.peek_requested, "consume_peek clears the flag")
	Assert.is_false(game.consume_peek(), "a second consume_peek returns false")

func test_combo_rises_to_x5_and_resets_on_error() -> void:
	var game := _game(5, 200)
	var expected_points := [100, 200, 300, 400, 500, 500]
	var total := 0
	for i in expected_points.size():
		var pair := _find_pair_indices(game)
		Assert.equals(pair.size(), 2, "pair %d is available" % (i + 1))
		game.flip(pair[0])
		var res := game.flip(pair[1])
		Assert.equals(res["event"], "match", "pair %d matched" % (i + 1))
		Assert.equals(res["points"], expected_points[i], "pair %d points" % (i + 1))
		Assert.equals(game.combo_multiplier, mini(i + 1, 5), "multiplier after pair %d" % (i + 1))
		total += expected_points[i]
		Assert.equals(game.score, total, "score accumulates through the combo")
	Assert.equals(game.max_combo, 5, "max combo caps at x5")
	var miss := _find_mismatch_indices(game)
	Assert.equals(miss.size(), 2, "a mismatch pair is still available")
	game.flip(miss[0])
	var wrong := game.flip(miss[1])
	Assert.equals(wrong["event"], "mismatch", "different types mismatch")
	Assert.equals(wrong["points"], -10, "the miss subtracts 10")
	Assert.equals(game.combo_multiplier, 1, "the combo resets to x1 on error")
	Assert.equals(game.misses_in_a_row, 1, "misses in a row counts the error")
	Assert.equals(game.score, total - 10, "score after the miss")
	game.resolve_pending()
	var pair := _find_pair_indices(game)
	game.flip(pair[0])
	var again := game.flip(pair[1])
	Assert.equals(again["points"], 100, "the pair after a miss is worth x1 again")
	Assert.equals(game.combo_multiplier, 1, "combo restarts at x1")
	Assert.equals(game.misses_in_a_row, 0, "a match clears misses in a row")
	Assert.equals(game.max_combo, 5, "max combo keeps the high-water mark")

func test_same_seed_same_grid_and_different_seeds_differ() -> void:
	var types := _card_types()
	var a := MemoryGame.new(5, 12345, types)
	var b := MemoryGame.new(5, 12345, types)
	for i in a.card_count():
		Assert.equals(a.card_type(i), b.card_type(i), "table 5 same seed card %d" % i)
	var c := MemoryGame.new(5, 54321, types)
	var different := false
	for i in a.card_count():
		if a.card_type(i) != c.card_type(i):
			different = true
			break
	Assert.is_true(different, "different seeds produce a different grid")
	var d := MemoryGame.new(1, 777, types)
	var e := MemoryGame.new(1, 777, types)
	for i in d.card_count():
		Assert.equals(d.card_type(i), e.card_type(i), "table 1 same seed card %d" % i)

func test_lone_joker_auto_matches_after_the_last_pair_and_finishes() -> void:
	# Table 5, fixed seed: close one pair with joker + X, then every other regular pair.
	var game := _game(5, 4242)
	var joker := _find_down(game, MemoryGame.JOKER_TYPE)
	var other_joker := _find_down(game, MemoryGame.JOKER_TYPE, joker)
	var x_index := -1
	for i in game.card_count():
		if game.card_state(i) == DOWN and game.card_type(i) != MemoryGame.JOKER_TYPE:
			x_index = i
			break
	Assert.is_true(joker >= 0 and other_joker >= 0 and x_index >= 0, "table 5 layout found")
	var x_partner := _find_down(game, game.card_type(x_index), x_index)
	game.flip(joker)
	var joker_res := game.flip(x_index)
	Assert.equals(joker_res["event"], "joker_match", "joker closes the pair of X")
	Assert.equals(game.card_state(x_partner), MATCHED, "the partner of X is MATCHED")
	Assert.is_false(game.card_state(other_joker) == MATCHED and game.is_finished(),
		"the second joker is still down while other pairs remain")
	var guard := 0
	var last_res := {}
	while not game.is_finished() and guard < 100:
		guard += 1
		var pair := _find_pair_indices(game)
		if pair.is_empty():
			break
		game.flip(pair[0])
		last_res = game.flip(pair[1])
	Assert.is_true(game.is_finished(), "the table finishes with the second joker closed")
	Assert.equals(game.card_state(other_joker), MATCHED, "the lone joker is MATCHED")
	Assert.is_true(last_res.get("auto_matched", []).has(other_joker),
		"the last flip reports the auto-matched joker")

func test_two_jokers_left_together_auto_match_after_a_match() -> void:
	# Leave both jokers for the end: after the last regular match they are the only non-MATCHED
	# cards, so the auto-match rule closes them together (no normal joker_pair flip, no peek).
	var game := _game(5, 4242)
	var guard := 0
	var last_res := {}
	while guard < 100:
		guard += 1
		var pair := _find_pair_indices(game)
		if pair.is_empty():
			break
		game.flip(pair[0])
		last_res = game.flip(pair[1])
	Assert.is_true(game.is_finished(), "table finishes right after the last regular pair")
	var j1 := _find_down(game, MemoryGame.JOKER_TYPE)
	Assert.equals(j1, -1, "no joker is left DOWN")
	var auto_matched: Array = last_res.get("auto_matched", [])
	Assert.equals(auto_matched.size(), 2, "both leftover jokers auto-matched together")
	for idx in auto_matched:
		Assert.equals(game.card_type(int(idx)), MemoryGame.JOKER_TYPE, "auto_matched only holds jokers")
		Assert.equals(game.card_state(int(idx)), MATCHED, "leftover joker is MATCHED")
	Assert.is_false(game.peek_requested, "auto-matched jokers do not request a peek")
	Assert.equals(game.attempts, 14, "auto-match adds no attempt")
	var expected_score := 0
	for i in 14:
		expected_score += 100 * mini(i + 1, 5)
	Assert.equals(game.score, expected_score, "auto-matched jokers add no extra points")

func test_auto_matched_is_empty_on_normal_flips() -> void:
	var game := _game(1, 321)
	var pair := _find_pair_indices(game)
	var first := game.flip(pair[0])
	Assert.equals(first["auto_matched"], [], "a first tap reports an empty auto_matched")
	game.flip(pair[1])
	var other := _find_mismatch_indices(game)
	game.flip(other[0])
	var mismatch := game.flip(other[1])
	Assert.equals(mismatch["auto_matched"], [], "a mismatch reports an empty auto_matched")
	game.resolve_pending()
	var pair2 := _find_pair_indices(game)
	game.flip(pair2[0])
	var match_res := game.flip(pair2[1])
	Assert.equals(match_res["auto_matched"], [], "a normal match with cards left reports an empty auto_matched")

func test_clearing_every_pair_finishes_the_table() -> void:
	var game := _game(1, 321)
	var guard := 0
	while not game.is_finished() and guard < 100:
		guard += 1
		var pair := _find_pair_indices(game)
		if pair.is_empty():
			break
		game.flip(pair[0])
		game.flip(pair[1])
	Assert.is_true(game.is_finished(), "matching every pair finishes the table")
	Assert.equals(game.attempts, 6, "table 1 takes 6 attempts")
	Assert.equals(game.score, 2000, "combo scoring across the whole table")
	Assert.equals(game.max_combo, 5, "max combo over the finished table")
