extends RefCounted

# BoardSpread: spacing the clusters of a finished board over a frame never changes a relation
# between cards (overlap state of every pair), keeps ids/types/layers, keeps upper cards inside the
# base footprint, and covers the frame when the cluster structure allows it.

const CARD := 48.0

func _card(id: String, x: float, y: float, layer: int = 0) -> Dictionary:
	return {"id": id, "type": "t", "x": x, "y": y, "layer": layer}

func _overlap_states(cards: Array) -> Array:
	var out: Array = []
	for i in cards.size():
		for j in range(i + 1, cards.size()):
			out.append(absf(float(cards[i]["x"]) - float(cards[j]["x"])) < CARD - 0.0001 and absf(float(cards[i]["y"]) - float(cards[j]["y"])) < CARD - 0.0001)
	return out

func test_separate_cards_are_spread_over_the_frame() -> void:
	var cards := [_card("a", 0, 0), _card("b", 48, 0), _card("c", 0, 48), _card("d", 48, 48)]
	var result := BoardSpread.apply(cards, CARD, Vector2(300, 200))
	Assert.is_true(absf(float(result["width"]) - 300.0) < 0.5, "width covers the frame (%.1f)" % float(result["width"]))
	Assert.is_true(absf(float(result["height"]) - 200.0) < 0.5, "height covers the frame (%.1f)" % float(result["height"]))
	Assert.equals(_overlap_states(result["cards"]), _overlap_states(cards), "no relation changed")

func test_stacks_move_rigidly() -> void:
	# Two stacks (a card on two base cards) far apart: each stack keeps its internal offsets.
	var cards := [
		_card("a", 0, 0), _card("b", 48, 0), _card("c", 24, 0, 1),
		_card("d", 96, 0), _card("e", 144, 0), _card("f", 120, 0, 1),
	]
	var result := BoardSpread.apply(cards, CARD, Vector2(400, 48))
	var moved: Array = result["cards"]
	Assert.is_true(absf(float(moved[2]["x"]) - float(moved[0]["x"]) - 24.0) < 0.001, "upper card keeps its offset on stack 1")
	Assert.is_true(absf(float(moved[5]["x"]) - float(moved[3]["x"]) - 24.0) < 0.001, "upper card keeps its offset on stack 2")
	Assert.equals(_overlap_states(moved), _overlap_states(cards), "no relation changed")
	Assert.is_true(float(result["width"]) > 192.0, "the pile got wider")

func test_ids_types_layers_are_kept_and_input_is_untouched() -> void:
	var cards := [_card("a", 0, 0), _card("b", 48, 0, 0)]
	var before := (cards[1] as Dictionary).duplicate()
	var result := BoardSpread.apply(cards, CARD, Vector2(500, 48))
	Assert.equals(cards[1], before, "input cards are not mutated")
	for i in 2:
		Assert.equals(result["cards"][i]["id"], cards[i]["id"], "id kept")
		Assert.equals(result["cards"][i]["layer"], cards[i]["layer"], "layer kept")

func test_a_frame_smaller_than_the_pile_changes_nothing() -> void:
	var cards := [_card("a", 0, 0), _card("b", 48, 0)]
	var result := BoardSpread.apply(cards, CARD, Vector2(90, 48))
	Assert.equals(result["factor"], Vector2.ONE, "factor stays (1, 1)")
	Assert.equals(result["cards"], cards, "cards are returned as they were")

func test_a_single_cluster_cannot_be_spread() -> void:
	var cards := [_card("a", 0, 0), _card("b", 24, 0, 1), _card("c", 48, 0)]
	var result := BoardSpread.apply(cards, CARD, Vector2(400, 200))
	Assert.equals(result["factor"], Vector2.ONE, "one connected cluster stays as it is")

func test_generated_landscape_boards_keep_their_relations() -> void:
	# End to end: every Level generated for the canonical landscape envelope is valid, solvable
	# and covers the frame (or is capped) after the spread.
	LevelLoader.deterministic = true
	var env := BoardEnvelope.canonical_landscape()
	for id in [1, 2, 3]:
		var level := LevelLoader.load_level(str(id), env.size, 0)
		Assert.is_false(level.has("error"), "level %d loads" % id)
		var m: Dictionary = level["generation_metrics"]
		Assert.is_true(float(m.get("frame_fill", 0.0)) >= 0.9, "level %d covers the landscape frame (%.2f)" % [id, float(m.get("frame_fill", 0.0))])
		Assert.is_true(SolvabilityChecker.is_solvable(level), "level %d stays solvable" % id)

# The L1 of the 640x360 capture that Sable rejected (15 cards in one big blob + few small stacks):
# the bounding box covers the frame, yet the frame has a 16% empty block. The frame metric must see it.
func _rejected_l1() -> Array:
	var cards: Array = []
	var bases := [[177.2, 48.0], [48.0, 64.9], [48.0, 112.9], [177.2, 156.8], [284.8, 116.3], [284.8, 68.3], [48.0, 16.9], [177.2, 0.0], [284.8, 20.3], [0.0, 64.9]]
	var uppers := [[177.2, 24.0], [12.0, 76.9], [24.0, 28.9], [284.8, 104.3], [284.8, 32.3]]
	for b in bases:
		cards.append(_card("b%d" % cards.size(), float(b[0]), float(b[1])))
	for u in uppers:
		cards.append(_card("u%d" % cards.size(), float(u[0]), float(u[1]), 1))
	return cards

func test_frame_hole_rejects_the_l1_that_the_bounding_box_hid() -> void:
	var cards := _rejected_l1()
	var frame := Vector2(336.8, 205.8)  # 414 x 253 px at a 59 px card, in 48 px card units
	var hole := BoardSpread.frame_hole(cards, CARD, Rect2(Vector2.ZERO, frame))
	Assert.is_true(hole > 0.12, "the rejected L1 has a %.0f%% empty block of the frame (> 12%%)" % (hole * 100.0))

func test_frame_hole_of_a_covered_frame_is_zero() -> void:
	var cards: Array = []
	for y in 3:
		for x in 4:
			cards.append(_card("c%d_%d" % [x, y], x * CARD, y * CARD))
	Assert.equals(BoardSpread.frame_hole(cards, CARD, Rect2(0, 0, 4 * CARD, 3 * CARD)), 0.0, "no hole")
	var holey := cards.duplicate()
	holey.remove_at(5)
	holey.remove_at(5)
	Assert.is_true(absf(BoardSpread.frame_hole(holey, CARD, Rect2(0, 0, 4 * CARD, 3 * CARD)) - 2.0 / 12.0) < 0.001, "two adjacent missing cells are one 2/12 hole")

func test_isolated_cards_are_those_without_a_neighbour_within_half_a_card() -> void:
	var cards := [_card("a", 0, 0), _card("b", 60, 0), _card("c", 300, 0)]
	Assert.equals(BoardSpread.isolated_cards(cards, CARD), 1, "only c floats (a and b are 12 px apart)")
	Assert.equals(BoardSpread.isolated_cards(cards, CARD, 10.0), 0, "a long reach reaches everybody")

func test_layout_grid_distributes_the_stacks_evenly_and_keeps_relations() -> void:
	var cards := [_card("a", 0, 0), _card("b", 48, 0), _card("c", 96, 0), _card("d", 0, 48), _card("e", 48, 48), _card("f", 96, 48), _card("g", 144, 0), _card("h", 144, 48)]
	var frame := Vector2(220, 110)  # 8 single cards: gaps of ~9 px stay within the neighbour reach
	var result := BoardSpread.layout_grid(cards, CARD, frame)
	var moved: Array = result["cards"]
	Assert.equals(_overlap_states(moved), _overlap_states(cards), "no relation changed")
	Assert.is_true(float(result["width"]) <= frame.x + 0.5 and float(result["height"]) <= frame.y + 0.5, "inside the frame")
	Assert.is_true(float(result["width"]) > 200.0, "spans the width (%.0f)" % float(result["width"]))
	Assert.equals(BoardSpread.isolated_cards(moved, CARD), 0, "no lone cards")
