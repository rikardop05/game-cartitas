extends RefCounted

# BoardEnvelope: the Board geometry is derived from the real board area (portrait / landscape),
# the cards and their types do not change, and the same envelope always gives the same board.

const PORTRAIT_VIEWPORT := Vector2(360, 640)
const TALL_PORTRAIT_VIEWPORT := Vector2(360, 800)
const LANDSCAPE_VIEWPORT := Vector2(640, 360)
# Card of the old fixed geometry for L15 in canonical landscape (14x7 base in the play window).
const OLD_LANDSCAPE_L15_CARD_PX := 27.5

func _row(level: int) -> LevelConfig:
	return DifficultyProfile.for_level(level)

func _derive(level: int, env: BoardEnvelope) -> Dictionary:
	var cfg := _row(level)
	return env.derive(cfg.board_cards(), cfg._pref_layers, cfg._pref_ratio, cfg._pref_counts)

func test_canonical_envelopes_come_from_the_layout() -> void:
	var portrait := BoardEnvelope.canonical_portrait()
	var landscape := BoardEnvelope.canonical_landscape()
	var inner_p: Rect2 = LevelLayout.compute(PORTRAIT_VIEWPORT)["rects"]["board_inner"]
	var inner_l: Rect2 = LevelLayout.compute(LANDSCAPE_VIEWPORT)["rects"]["board_inner"]
	var frame := Vector2(BoardEnvelope.PORTRAIT_FRAME_PX, BoardEnvelope.PORTRAIT_FRAME_PX)
	Assert.equals(portrait.size, inner_p.size - frame, "canonical portrait = LevelLayout board_inner at 360x640 minus the card frame")
	Assert.equals(landscape.size, inner_l.size - frame, "canonical landscape = LevelLayout board_inner at 640x360 minus the card frame")
	Assert.is_true(portrait.is_portrait() and not landscape.is_portrait(), "orientations come from the viewport")
	Assert.is_true(portrait.min_card_px >= 44.0, "portrait targets a 44px card")
	Assert.equals(BoardEnvelope.from_board_size(Vector2.ZERO).size, landscape.size, "Vector2.ZERO = the canonical landscape envelope")

func test_orientation_is_inferred_from_the_shape_without_a_hint() -> void:
	Assert.is_true(BoardEnvelope.from_board_size(Vector2(300, 420)).is_portrait(), "taller than wide reads as portrait")
	Assert.is_true(not BoardEnvelope.from_board_size(Vector2(391, 210)).is_portrait(), "wide reads as landscape")
	Assert.is_true(BoardEnvelope.from_board_size(Vector2(320, 306), 1).is_portrait(), "an explicit hint wins")
	Assert.is_true(not BoardEnvelope.from_board_size(Vector2(320, 306), 0).is_portrait(), "an explicit landscape hint wins")

func test_snapping_ignores_a_couple_of_pixels() -> void:
	var a := BoardEnvelope.new(Vector2(320, 306), 1)
	var b := BoardEnvelope.new(Vector2(321, 307), 1)
	Assert.equals(a.signature(), b.signature(), "a 1px difference keeps the signature")
	Assert.equals(_derive(15, a), _derive(15, b), "and the derived geometry")

func test_every_row_derives_a_feasible_geometry_in_both_canonical_envelopes() -> void:
	for env in [BoardEnvelope.canonical_portrait(), BoardEnvelope.canonical_landscape()]:
		for level in range(1, DifficultyProfile.max_level() + 1):
			var cfg := _row(level)
			var g := _derive(level, env)
			var tag := "L%d %s" % [level, env.signature()]
			Assert.is_true(bool(g["feasible"]), "%s is feasible" % tag)
			var card := float(g["card_px"])
			Assert.is_true(card >= LevelConfig.MIN_CARD_SIZE_PX and card <= LevelConfig.MAX_BOARD_CARD_PX, "%s card %.0fpx within [floor, cap]" % [tag, card])
			Assert.is_true(int(g["layers"]) >= cfg._pref_layers and int(g["layers"]) <= LevelConfig.MAX_LAYERS, "%s layers %d within [row, max]" % [tag, int(g["layers"])])
			Assert.is_true(float(g["layer_ratio"]) <= BoardEnvelope.RATIO_CAP + 0.001 or float(g["layer_ratio"]) <= cfg._pref_ratio + 0.001, "%s layer_ratio stays below the pipeline cap" % tag)
			var counts: Array = g["layer_counts"]
			if counts.is_empty():
				counts = BoardPipeline.layer_targets(cfg.board_cards(), int(g["layers"]), float(g["layer_ratio"]))
			var sum := 0
			for n in counts:
				sum += int(n)
			Assert.equals(sum, cfg.board_cards(), "%s layer targets hold every board card" % tag)
			Assert.is_true(int(counts[0]) <= int(g["columns"]) * int(g["rows"]), "%s base fits its grid" % tag)
			Assert.is_true(float(g["aspect_min"]) <= float(g["aspect_target"]) and float(g["aspect_target"]) <= float(g["aspect_max"]), "%s aspect band holds its target" % tag)
			Assert.is_true(float(g["columns"]) * card <= env.snapped_size().x + 0.01 and float(g["rows"]) * card <= env.snapped_size().y + 0.01, "%s grid fits the envelope" % tag)

func test_a_tall_envelope_gets_a_taller_base() -> void:
	var tall := BoardEnvelope.measured(TALL_PORTRAIT_VIEWPORT)
	var normal := BoardEnvelope.canonical_portrait()
	var gt := _derive(15, tall)
	var gn := _derive(15, normal)
	Assert.is_true(float(gt["aspect_target"]) < float(gn["aspect_target"]) + 0.001, "the aspect target follows the envelope (taller = narrower)")
	Assert.is_true(int(gt["rows"]) >= int(gn["rows"]), "more height gives at least as many rows")

func test_taller_envelope_never_shrinks_the_card() -> void:
	var normal := BoardEnvelope.canonical_portrait()
	var tall := BoardEnvelope.measured(TALL_PORTRAIT_VIEWPORT)
	for level in range(1, DifficultyProfile.max_level() + 1):
		Assert.is_true(float(_derive(level, tall)["card_px"]) >= float(_derive(level, normal)["card_px"]) - 0.01, "L%d: 360x800 card >= 360x640 card" % level)

func test_portrait_cards_beat_the_old_fixed_wide_board() -> void:
	# Before: L15 was a 14x7 wide base rendered at ~24px even in portrait.
	var g := _derive(15, BoardEnvelope.canonical_portrait())
	Assert.is_true(float(g["card_px"]) > 28.0, "L15 portrait card %.1fpx beats the old wide board" % float(g["card_px"]))
	var small := _derive(1, BoardEnvelope.canonical_portrait())
	Assert.is_true(float(small["card_px"]) >= BoardEnvelope.MIN_CARD_PX_PORTRAIT, "early Levels keep >= 44px cards in portrait")

func test_small_boards_use_bigger_cards_without_hurting_the_late_levels() -> void:
	# Levels with few cards fill the Board: L1 is far above the old 60px cap in both orientations,
	# never deeper than the row's own layers (a bigger card must not cost a layer).
	var portrait := BoardEnvelope.canonical_portrait()
	var landscape := BoardEnvelope.canonical_landscape()
	Assert.is_true(float(_derive(1, portrait)["card_px"]) >= 80.0, "L1 portrait card is large (>= 80px)")
	Assert.is_true(float(_derive(1, landscape)["card_px"]) >= 65.0, "L1 landscape card is large (>= 65px)")
	for env in [portrait, landscape, BoardEnvelope.measured(TALL_PORTRAIT_VIEWPORT)]:
		for level in range(1, 5):
			var g := _derive(level, env)
			var cfg := _row(level)
			Assert.is_true(float(g["card_px"]) <= BoardEnvelope.MAX_CARD_PX and float(g["card_px"]) <= minf(env.snapped_size().x, env.snapped_size().y) / BoardEnvelope.MIN_SIDE_CELLS + 0.01, "L%d %s card within the cap" % [level, env.signature()])
			if float(g["card_px"]) > BoardEnvelope.SAME_LAYERS_ABOVE_PX:
				Assert.equals(int(g["layers"]), maxi(1, cfg._pref_layers), "L%d %s: a card above %.0fpx keeps the row's layers" % [level, env.signature(), BoardEnvelope.SAME_LAYERS_ABOVE_PX])
	# The late Levels (L9-L15) are limited by the cards they hold, so the larger cap never changes them.
	# Rendered card (generation metric) per Level, the values before the larger cap.
	LevelLoader.deterministic = true
	var expected_portrait := {1: 60.0, 2: 60.0, 4: 60.0, 9: 37.0, 12: 35.0, 15: 33.0}
	for level in expected_portrait:
		var m: Dictionary = LevelLoader.load_level(str(level), portrait.size, 1)["generation_metrics"]
		Assert.is_true(float(m["envelope_card_px"]) >= float(expected_portrait[level]) - 0.5, "L%d portrait card %.1fpx did not shrink" % [level, float(m["envelope_card_px"])])
	var expected_landscape := {1: 60.0, 2: 55.9, 4: 52.5, 15: 30.0}
	for level in expected_landscape:
		var m: Dictionary = LevelLoader.load_level(str(level), landscape.size, 0)["generation_metrics"]
		# -2 px: the landscape envelope is now the real container (board_inner minus the 4 px frame, ~2 % smaller).
		Assert.is_true(float(m["envelope_card_px"]) >= float(expected_landscape[level]) - 2.0, "L%d landscape card %.1fpx did not shrink" % [level, float(m["envelope_card_px"])])
	LevelLoader.deterministic = false

func test_landscape_canonical_does_not_get_worse() -> void:
	var g := _derive(15, BoardEnvelope.canonical_landscape())
	# Rendered card (generation metric) in the real container, vs the old fixed 14x7 grid (27.5 px).
	LevelLoader.deterministic = true
	var m: Dictionary = LevelLoader.load_level("15", BoardEnvelope.canonical_landscape().size, 0)["generation_metrics"]
	LevelLoader.deterministic = false
	Assert.is_true(float(m["envelope_card_px"]) >= OLD_LANDSCAPE_L15_CARD_PX, "L15 landscape card %.1fpx >= old %.1fpx" % [float(m["envelope_card_px"]), OLD_LANDSCAPE_L15_CARD_PX])
	Assert.is_true(int(g["layers"]) <= 5, "landscape does not get a deeper stack than 5 layers")

func test_derive_is_a_pure_function() -> void:
	var a := BoardEnvelope.canonical_portrait().derive(84, 3, 0.55)
	var b := BoardEnvelope.canonical_portrait().derive(84, 3, 0.55)
	Assert.equals(a, b, "derive depends only on (cards, layer prefs, envelope)")

func test_seed_is_stable_per_envelope_and_differs_between_envelopes() -> void:
	var p1 := DifficultyProfile.for_level(8, BoardEnvelope.canonical_portrait())
	var p2 := DifficultyProfile.for_level(8, BoardEnvelope.canonical_portrait())
	var l1 := DifficultyProfile.for_level(8, BoardEnvelope.canonical_landscape())
	Assert.equals(p1.seed, p2.seed, "same envelope, same seed")
	Assert.is_true(p1.seed != l1.seed, "different envelopes give different seeds")
	Assert.is_true(p1.seed >= 1 and p1.seed < (1 << 30), "seed stays a positive 30-bit int")

func test_validate_checks_the_canonical_envelopes() -> void:
	for level in range(1, DifficultyProfile.max_level() + 1):
		var v := DifficultyProfile.for_level(level).validate()
		Assert.is_true(bool(v["valid"]), "L%d validates (%s)" % [level, str(v["errors"])])
	var huge := LevelConfig.create({
		"difficulty": 99, "board_types": ["cat", "wolf", "owl"], "board_cards": 600, "layers": 4, "seed": 1,
	})
	Assert.is_false(bool(huge.validate()["valid"]), "an impossible board is rejected against the canonical portrait envelope")

func test_same_cards_and_types_in_portrait_and_landscape() -> void:
	LevelLoader.deterministic = true
	for level in [1, 5]:
		var p := LevelLoader.load_level(str(level), BoardEnvelope.canonical_portrait().size, 1)
		var l := LevelLoader.load_level(str(level), BoardEnvelope.canonical_landscape().size, 0)
		Assert.is_false(p.has("error") or l.has("error"), "L%d generates in both orientations" % level)
		if p.has("error") or l.has("error"):
			continue
		Assert.equals((p["cards"] as Array).size(), (l["cards"] as Array).size(), "L%d same number of board cards" % level)
		Assert.equals(_type_histogram(p), _type_histogram(l), "L%d same card types and counts" % level)
		Assert.equals(p["deck_a"].size() + p["deck_b"].size(), l["deck_a"].size() + l["deck_b"].size(), "L%d same Support Deck cards" % level)
		for level_dict in [p, l]:
			var m: Dictionary = level_dict["generation_metrics"]
			Assert.is_true(bool(m["free_ratio_ok"]), "L%d free_ratio inside its band (%.2f)" % [level, float(m["free_ratio"])])
			Assert.is_true(SolvabilityChecker.is_solvable(level_dict), "L%d is solvable" % level)
		Assert.equals(p["generation_metrics"]["envelope_orientation"], "portrait", "metrics report the portrait envelope")
	LevelLoader.deterministic = false

func test_wide_landscape_envelopes_never_get_smaller_cards_than_the_canonical_one() -> void:
	# A wide phone (720-840 x 360) has at least the canonical room: its geometry is its own (no
	# canonical fallback, so no empty bands beside the Board) and no Level gets a smaller grid card.
	var canonical := BoardEnvelope.canonical_landscape()
	for width in [720, 740, 760, 840]:
		var wide := BoardEnvelope.measured(Vector2(width, 360))
		for level in range(1, DifficultyProfile.max_level() + 1):
			var cfg_wide := DifficultyProfile.for_level(level, wide)
			var cfg_canon := DifficultyProfile.for_level(level, canonical)
			var tag := "L%d %dx360" % [level, width]
			Assert.is_false(bool(cfg_wide.derived["fallback"]), "%s keeps its own geometry" % tag)
			Assert.is_true(float(cfg_wide.derived["card_px"]) >= float(cfg_canon.derived["card_px"]) - 0.6, "%s card %.1f >= canonical %.1f" % [tag, float(cfg_wide.derived["card_px"]), float(cfg_canon.derived["card_px"])])
			Assert.is_true(cfg_wide.columns >= cfg_canon.columns - 1, "%s uses the width (%d columns vs %d)" % [tag, cfg_wide.columns, cfg_canon.columns])
	# The generation itself stays fast and solvable in a wide envelope (the L8 case that once hung).
	LevelLoader.deterministic = true
	var started := Time.get_ticks_msec()
	var level_dict := LevelLoader.load_level("8", BoardEnvelope.measured(Vector2(740, 360)).size, 0)
	Assert.is_false(level_dict.has("error"), "L8 generates in 740x360")
	Assert.is_true(Time.get_ticks_msec() - started < 3000, "L8 740x360 generates in well under 3s (%d ms)" % (Time.get_ticks_msec() - started))
	LevelLoader.deterministic = false

func _rendered_card_px(level_id: String, size: Vector2) -> float:
	var level := LevelLoader.load_level(level_id, size, 0)
	if level.has("error"):
		return 0.0
	var low := Vector2(1e9, 1e9)
	var high := Vector2(-1e9, -1e9)
	for c in level["cards"]:
		var p := Vector2(float(c["x"]), float(c["y"]))
		low = low.min(p)
		high = high.max(p)
	var card := float(level.get("card_size", 48.0))
	var bbox := high - low + Vector2(card, card)
	var avail := size - Vector2(4, 4)
	return minf(card * minf(avail.x / bbox.x, avail.y / bbox.y), LevelConfig.MAX_BOARD_CARD_PX)

func test_a_flatter_stack_does_not_cost_rendered_card_size() -> void:
	# Rendered px before the taller landscape layout. Known open gap (docs/LEVEL-CONFIG-SCHEMA.md):
	# 740x360 L6 (50.5 -> 46.8) and 640x480 L7 (53.7 -> 50.6) trade card size for the row's own layers.
	LevelLoader.deterministic = true
	var cases := [["4", Vector2(387.2, 238.0), 50.5], ["5", Vector2(465.2, 238.0), 50.5], ["8", Vector2(387.2, 358.0), 47.9]]
	for entry in cases:
		var px := _rendered_card_px(str(entry[0]), entry[1])
		Assert.is_true(px >= float(entry[2]) - 0.5, "L%s %s renders %.1f px (>= %.1f)" % [entry[0], str(entry[1]), px, float(entry[2])])
	LevelLoader.deterministic = false

func test_envelope_at_its_limit_falls_back_to_the_canonical_geometry() -> void:
	# 480x360 (4:3) L15 needs a deeper / floor-sized derivation: it reuses the canonical landscape
	# geometry and seed (same board, no extra cost); the renderer scales it to fit.
	var small := BoardEnvelope.measured(Vector2(480, 360))
	var canonical := BoardEnvelope.canonical_landscape()
	var cfg_small := DifficultyProfile.for_level(15, small)
	var cfg_canon := DifficultyProfile.for_level(15, canonical)
	Assert.is_true(bool(cfg_small.derived["fallback"]), "L15 in 480x360 uses the fallback")
	Assert.is_false(bool(cfg_canon.derived["fallback"]), "the canonical envelope never falls back")
	Assert.equals([cfg_small.columns, cfg_small.rows, cfg_small.layers, cfg_small.seed], [cfg_canon.columns, cfg_canon.rows, cfg_canon.layers, cfg_canon.seed], "same base, layers and seed as the canonical envelope")
	Assert.is_true(cfg_small.layers <= cfg_canon.layers, "never a deeper stack than the canonical envelope")
	for level in range(1, DifficultyProfile.max_level() + 1):
		Assert.is_true(DifficultyProfile.for_level(level, small).layers <= DifficultyProfile.for_level(level, canonical).layers, "L%d 480x360 layers <= canonical" % level)

func test_same_envelope_same_board() -> void:
	LevelLoader.deterministic = true
	var env := BoardEnvelope.canonical_portrait().size
	var a := LevelLoader.load_level("3", env, 1)
	var b := LevelLoader.load_level("3", env + Vector2(1, 1), 1)
	Assert.equals(a["cards"], b["cards"], "an envelope 1px bigger (same snap step) gives the same board")
	LevelLoader.deterministic = false

func _type_histogram(level: Dictionary) -> Dictionary:
	var h := {}
	for c in level["cards"]:
		h[str(c["type"])] = int(h.get(str(c["type"]), 0)) + 1
	return h
