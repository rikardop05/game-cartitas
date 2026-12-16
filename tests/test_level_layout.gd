extends RefCounted

const SIZES := [
	Vector2(360, 640),
	Vector2(360, 780),
	Vector2(360, 800),
	Vector2(480, 640),
	Vector2(640, 360),
	Vector2(780, 360),
	Vector2(640, 480),
]

func test_responsive_rects_fit_and_controls_do_not_overlap() -> void:
	for size in SIZES:
		var layout := LevelLayout.compute(size)
		var bounds := Rect2(Vector2.ZERO, size)
		var rects: Dictionary = layout["rects"]
		for key in rects:
			var rect: Rect2 = rects[key]
			var allowed := bounds
			if key == "reserve_closed":
				# The collapsed drawer sits below the screen on purpose (only its painted rim peeks, like the
				# reserve_tab strip): its top and its sides stay on screen, and the visible strip is at least the peek.
				Assert.is_true(rect.position.x >= 0.0 and rect.end.x <= size.x and rect.position.y >= 0.0,
					"%s: reserve_closed top and sides are on screen (%s)" % [str(size), str(rect)])
				var visible_strip := bounds.intersection(rect)
				Assert.is_true(visible_strip.size.y >= LevelLayout.RESERVE_PEEK,
					"%s: reserve_closed shows at least the peek strip (%s)" % [str(size), str(visible_strip)])
				continue
			if key == "clock_pill":
				# Hand-tuned landscape plank: drawn at clock_scale from its top-left corner, and the
				# transparent box may rise up to 16 px above the screen (the painted plank stays inside).
				var clock_scale := float(layout.get("clock_scale", 1.0))
				rect = Rect2(rect.position, rect.size * clock_scale)
				allowed = bounds.grow_individual(0.0, 16.0, 0.0, 0.0)
			elif key == "stopwatch_in_pill" and size.x >= size.y:
				# The hand-tuned icon rect is local to the plank and is scaled with it.
				var clock: Rect2 = rects["clock_pill"]
				var clock_scale := float(layout.get("clock_scale", 1.0))
				rect = Rect2(clock.position + rect.position * clock_scale, rect.size * clock_scale)
				allowed = bounds.grow_individual(0.0, 16.0, 0.0, 0.0)
			Assert.is_true(allowed.encloses(rect), "%s: %s (%s) is inside %s" % [str(size), str(key), str(rect), str(allowed)])
		var board: Rect2 = rects["board_frame"]
		var largest_area := 0.0
		for value in rects.values():
			var rect: Rect2 = value
			largest_area = maxf(largest_area, rect.get_area())
		Assert.equals(board.get_area(), largest_area, "%s: board frame is the largest layout rect" % str(size))
		var interactive: Array = layout["interactive"]
		for i in interactive.size():
			var a: Rect2 = interactive[i]
			if rects.has("reserve_tab") and a == rects["reserve_tab"]:
				# The collapsed Reserve is the peeking top strip of its plate: wide, >= 20 px high.
				Assert.is_true(a.size.x >= 44.0 and a.size.y >= 20.0 and a.size.y <= 32.0,
					"%s: the Reserve peek strip is a wide touch target (%s)" % [str(size), str(a.size)])
			elif a == rects["zone_cards"] and size.x >= size.y:
				# Landscape Clearing Zone: slim bar; each slot stays >= 22 design px (44 px on a 720p phone).
				Assert.is_true(a.size.y >= 22.0 and a.size.x >= 7.0 * 22.0,
					"%s: landscape zone slots are >= 22 design px (%s)" % [str(size), str(a.size)])
			else:
				# Landscape HUD buttons are small corner badges: >= 22 design px (44 px on a 720p phone).
				var min_touch := 22.0 if size.x >= size.y else 32.0
				Assert.is_true(a.size.x >= min_touch and a.size.y >= min_touch,
					"%s: touch target %d is at least %d design px (%s)" % [str(size), i, int(min_touch), str(a.size)])
			for j in range(i + 1, interactive.size()):
				var b: Rect2 = interactive[j]
				Assert.is_false(a.intersects(b),
					"%s: interactive rects %d and %d overlap (%s / %s)" % [str(size), i, j, str(a), str(b)])
		var zone_cards: Rect2 = rects["zone_cards"]
		var zone: Rect2 = rects["zone"]
		if true:
			# Both orientations: the cards float a little above/below the bar (shadowed), but stay within
			# its width, keep a gap under the Board frame and stay on screen.
			var board_frame: Rect2 = rects["board_frame"]
			Assert.is_true(zone_cards.position.x >= zone.position.x and zone_cards.end.x <= zone.end.x,
				"%s: zone slots stay inside the bar's width" % str(size))
			if size.x >= size.y:
				Assert.is_true(zone_cards.size.y > zone.size.y and zone_cards.size.y <= zone.size.y + 14.0,
					"%s: zone cards are a little taller than the bar (%s vs %s)" % [str(size), str(zone_cards.size.y), str(zone.size.y)])
			else:
				Assert.is_true(zone_cards.size.y <= zone.size.y and zone_cards.size.y >= zone.size.y * 0.75,
					"%s: the two zone rows fill the panel's miolo (%s vs %s)" % [str(size), str(zone_cards.size.y), str(zone.size.y)])
			Assert.is_true(zone_cards.position.y >= board_frame.end.y - 0.01 and zone_cards.end.y <= size.y,
				"%s: zone cards never touch the Board frame rect and stay on screen" % str(size))
			Assert.is_true(zone.position.y >= board_frame.end.y + 1.0 and zone.end.y <= size.y,
				"%s: the zone bar keeps a gap under the Board frame" % str(size))
		Assert.equals(int(layout["zone_columns"]), 7 if size.x >= size.y else 4,
			"%s: the zone is one row of 7 in landscape and 4 + 3 in portrait" % str(size))

func test_expanded_height_grows_the_board_window() -> void:
	var landscape_16_9 := LevelLayout.compute(Vector2(640, 360))
	var landscape_4_3 := LevelLayout.compute(Vector2(640, 480))
	var portrait_base := LevelLayout.compute(Vector2(360, 640))
	var portrait_tall := LevelLayout.compute(Vector2(360, 800))
	Assert.is_true(landscape_4_3["rects"]["board_frame"].size.y > landscape_16_9["rects"]["board_frame"].size.y + 40.0,
		"640x480 grows the board into the extra vertical viewport")
	Assert.is_true(portrait_tall["rects"]["board_frame"].size.y > portrait_base["rects"]["board_frame"].size.y + 100.0,
		"360x800 grows the board into the extra vertical viewport")

func test_landscape_hand_tuned_hud_and_deck_tables() -> void:
	for size in [Vector2(640, 360), Vector2(780, 360), Vector2(640, 480)]:
		var layout := LevelLayout.compute(size)
		var rects: Dictionary = layout["rects"]
		var stopwatch: Rect2 = rects["stopwatch_in_pill"]
		Assert.is_true(stopwatch.is_equal_approx(LevelLayout.LANDSCAPE_STOPWATCH_RECT),
			"%s keeps the editor-tuned stopwatch rect" % str(size))
		var shade: Rect2 = layout["board_shade_target"]
		Assert.is_true(shade.position.is_equal_approx(Vector2(7.0, 7.0)) and
			shade.size.is_equal_approx(Vector2(444.055, 220.68)),
			"%s carries the editor-tuned BoardShade target" % str(size))
		var board: Rect2 = rects["board_frame"]
		var zone_card_top: float = size.y -LevelLayout.LANDSCAPE_ZONE_BOTTOM_MARGIN - LevelLayout.LANDSCAPE_ZONE_HEIGHT \
			- maxf(0.0, (LevelLayout.LANDSCAPE_ZONE_CARD_SIDE_MAX - LevelLayout.LANDSCAPE_ZONE_HEIGHT) * 0.5)
		var expected_y := minf(
			board.end.y - 58.0,
			minf(
				size.y - LevelLayout.LANDSCAPE_ZONE_BOTTOM_MARGIN - LevelLayout.LANDSCAPE_ZONE_HEIGHT - 71.0 - LevelLayout.LANDSCAPE_DECK_A_TABLE_OFFSET.y,
				zone_card_top - 1.0 - 71.0 - LevelLayout.LANDSCAPE_DECK_B_TABLE_OFFSET.y))
		var deck_a: Rect2 = rects["deck_a"]
		var deck_b: Rect2 = rects["deck_b"]
		Assert.is_true(deck_a.size.is_equal_approx(Vector2(71.0, 71.0)) and
			deck_a.position.is_equal_approx(Vector2(8.0, expected_y) + LevelLayout.LANDSCAPE_DECK_A_TABLE_OFFSET),
			"%s positions the left 71x71 table at its tuned offsets" % str(size))
		var powers: Rect2 = rects["powers"]
		var zone: Rect2 = rects["zone"]
		# The right table now hugs the Board together with the powers column (same left edge and
		# the same small gap), instead of sitting on the screen's right edge.
		Assert.is_true(deck_b.size.is_equal_approx(Vector2(71.0, 71.0)) and
			is_equal_approx(deck_b.position.x, powers.position.x) and
			is_equal_approx(deck_b.position.y, expected_y + LevelLayout.LANDSCAPE_DECK_B_TABLE_OFFSET.y),
			"%s aligns the right 71x71 table with the powers column" % str(size))
		Assert.is_true(is_equal_approx(powers.position.x, board.end.x + LevelLayout.LANDSCAPE_POWERS_GAP) and
			is_equal_approx(deck_b.position.x, board.end.x + LevelLayout.LANDSCAPE_POWERS_GAP),
			"%s: powers and deck B keep the same gap from the Board" % str(size))
		Assert.is_true(deck_b.end.x <= size.x - 8.0 and powers.end.x <= size.x - 8.0,
			"%s: the right column stays inside the screen" % str(size))
		Assert.is_false(deck_b.intersects(board) or deck_b.intersects(powers) or deck_b.intersects(zone),
			"%s: deck B does not overlap the Board, powers or Zone" % str(size))
	Assert.is_false(LevelLayout.compute(Vector2(360, 640)).has("board_shade_target"),
		"portrait keeps its previous shade layout")

func test_landscape_has_no_top_strip_and_the_board_takes_the_height() -> void:
	for size in [Vector2(640, 360), Vector2(740, 360), Vector2(840, 360), Vector2(640, 480)]:
		var layout := LevelLayout.compute(size)
		var rects: Dictionary = layout["rects"]
		var frame: Rect2 = rects["board_frame"]
		var inner: Rect2 = rects["board_inner"]
		Assert.is_true(frame.position.y <= 8.0, "%s: the frame starts at the very top (%s)" % [str(size), str(frame)])
		Assert.is_true(frame.end.y >= size.y - LevelLayout.LANDSCAPE_BOARD_BOTTOM_BAND - 3.0,
			"%s: the frame runs down to the zone band (%s)" % [str(size), str(frame)])
		if size.y <= 360.0:
			Assert.is_true(inner.size.y >= 255.0, "%s: the Board window is tall (%s)" % [str(size), str(inner.size)])
		Assert.is_false(rects["help"].has_area(), "%s: no top-bar Help in landscape (it is in settings)" % str(size))
		Assert.is_true(rects["back"].end.x <= frame.position.x and rects["clock_pill"].position.x >= rects["back"].position.x,
			"%s: back arrow and clock sit left of the frame" % str(size))
		var clock_right: float = rects["clock_pill"].position.x + rects["clock_pill"].size.x * float(layout["clock_scale"])
		Assert.is_true(clock_right <= inner.position.x, "%s: the clock does not reach the Board window" % str(size))
		for key in ["back", "gear", "sound"]:
			Assert.is_true(rects[key].size.x >= 44.0 and rects[key].size.y >= 44.0 and rects[key].end.y <= rects["logo"].position.y + 8.0,
				"%s: landscape %s is a >= 44x44 touch target (%s)" % [str(size), key, str(rects[key])])
		Assert.is_false(rects["logo"].intersects(rects["gear"].grow(-10.0)) or rects["logo"].intersects(rects["sound"].grow(-10.0)),
			"%s: the wordmark clears the menu and music icons" % str(size))
		Assert.is_true(rects["logo"].position.x >= frame.end.x and rects["logo"].size.x >= 90.0,
			"%s: the wordmark is >= 90 px wide and clear of the frame's right post (%s)" % [str(size), str(rects["logo"])])
		var plaque: Rect2 = rects["plaque"]
		Assert.is_true(absf(plaque.get_center().x - frame.get_center().x) < 0.5 and plaque.position.y < frame.position.y + 12.5 and plaque.end.y > frame.position.y + 12.5,
			"%s: the stars straddle the frame's top rim" % str(size))
		Assert.is_true(rects["logo"].position.x >= inner.end.x and rects["powers"].position.x >= frame.end.x,
			"%s: logo and Powers column sit right of the Board window" % str(size))
		Assert.is_false(rects["instruction_area"].intersects(inner), "%s: speech bubbles never reach the Board window" % str(size))
		var zone_cards: Rect2 = rects["zone_cards"]
		Assert.is_true(layout["zone_card_size"].x >= 44.0, "%s: zone cards are never smaller than 44 px" % str(size))
		Assert.is_true(zone_cards.position.y >= frame.end.y - 0.01, "%s: zone cards stay under the frame" % str(size))

func test_portrait_hero_rect_and_layer_order() -> void:
	for size in [Vector2(360, 640), Vector2(360, 780), Vector2(480, 640), Vector2(360, 800)]:
		var layout := LevelLayout.compute(size)
		var hero: Rect2 = layout["hero_rect"]
		var rects: Dictionary = layout["rects"]
		var deck: Rect2 = rects["deck_a"]
		var board: Rect2 = rects["board_frame"]
		Assert.is_true(hero.position.x < 0.0, "%s: the hero bleeds off the left edge (%s)" % [str(size), str(hero)])
		Assert.is_true(hero.end.x <= size.x * 0.34, "%s: the hero stays in the left third (%s)" % [str(size), str(hero)])
		Assert.is_true(hero.position.y >= board.end.y and hero.position.x + hero.size.x * LevelLayout.LANDSCAPE_HERO_FACE_LEFT >= 8.0,
			"%s: her face is below the Board frame and on screen (%s)" % [str(size), str(hero)])
		var zone: Rect2 = rects["zone"]
		Assert.is_true(hero.end.y > zone.position.y and hero.end.y <= size.y,
			"%s: she stands left of the Clearing Zone panel, legs behind decks (hero %s, zone %s)" % [str(size), str(hero), str(zone)])
		Assert.is_true(LevelLayout.HERO_Z > 0 and LevelLayout.HERO_Z < LevelLayout.FOREGROUND_Z,
			"the hero layer sits between the frame (0) and the deck/powers/zone panels")
	for size in [Vector2(640, 360), Vector2(740, 360), Vector2(640, 480)]:
		var land := LevelLayout.compute(size)
		var land_hero: Rect2 = land["hero_rect"]
		var land_board: Rect2 = land["rects"]["board_frame"]
		Assert.is_true(land_hero.size.y >= 220.0 and land_hero.position.x + land_hero.size.x * LevelLayout.LANDSCAPE_HERO_FACE_LEFT >= 8.0 and land_hero.end.y >= size.y * 0.7 and land_hero.position.y <= size.y * 0.4,
			"%s: the landscape hero stands tall in the left column down to the screen bottom (%s)" % [str(size), str(land_hero)])
		Assert.is_true(land_hero.end.x > land_board.position.x and land_hero.end.x <= land["rects"]["board_inner"].position.x + 8.0 and land_hero.position.x > -land_hero.size.x * 0.6,
			"%s: the landscape hero fills the left column and tucks under the frame (%s)" % [str(size), str(land_hero)])

func test_portrait_reserve_is_a_drawer_and_the_board_gains_the_room() -> void:
	for size in [Vector2(360, 640), Vector2(360, 800), Vector2(480, 640)]:
		var layout := LevelLayout.compute(size)
		var rects: Dictionary = layout["rects"]
		var tab: Rect2 = rects["reserve_tab"]
		var drawer: Rect2 = rects["reserve"]
		Assert.is_true(absf(drawer.size.x / drawer.size.y - LevelLayout.RESERVE_ART_ASPECT) <= 0.01,
			"%s: the drawer box keeps the art's native aspect (%.3f vs %.3f), so the painting is never flattened" % [str(size), drawer.size.x / drawer.size.y, LevelLayout.RESERVE_ART_ASPECT])
		var zone: Rect2 = rects["zone"]
		var clock: Rect2 = rects["clock_pill"]
		var plaque: Rect2 = rects["plaque"]
		var board: Rect2 = rects["board_frame"]
		var powers_top := minf(rects["deck_a"].position.y, rects["powers"].position.y)
		# The plate keeps its painted aspect and is centred; collapsed, >= 20% of it peeks on screen.
		Assert.is_true(absf(drawer.size.x / drawer.size.y - LevelLayout.RESERVE_ART_ASPECT) < 0.02,
			"%s: the Reserve plate keeps its art aspect" % str(size))
		Assert.is_true(absf(drawer.get_center().x - size.x * 0.5) < 0.5, "%s: the Reserve plate is centred" % str(size))
		Assert.is_true(tab.size.y >= drawer.size.y * 0.2 and tab.size.y >= 20.0 and tab.size.x >= 44.0,
			"%s: the peek shows >= 20%% of the plate and is a touch target" % str(size))
		Assert.is_true(is_equal_approx(tab.end.y, size.y), "%s: the peek strip ends at the screen bottom" % str(size))
		Assert.is_true(tab.position.y >= zone.end.y, "%s: the tab sits below the Clearing Zone" % str(size))
		Assert.is_true(drawer.end.y <= size.y and (drawer.intersects(rects["deck_a"]) or drawer.intersects(rects["powers"])),
			"%s: the open drawer rises over the deck row (the zone stays visible)" % str(size))
		# One header strip; Help moved to the settings overlay; the stars straddle the board's top rim.
		Assert.is_false(rects["help"].has_area(), "%s: no top-bar Help in portrait" % str(size))
		for key in ["back", "sound", "gear"]:
			Assert.is_true(rects[key].size.x >= 44.0 and rects[key].size.y >= 44.0 and rects[key].end.y <= rects["board_inner"].position.y,
				"%s: header %s is a >= 44 px target above the Board window" % [str(size), key])
		# Header order: [back][clock] .... [logo][music][menu], tight and on one short line.
		Assert.is_true(rects["back"].end.x <= clock.position.x + 0.5 and clock.end.x <= rects["logo"].position.x,
			"%s: back then clock on the left, the wordmark clear of the clock" % str(size))
		Assert.is_true(is_equal_approx(rects["logo"].end.x, rects["sound"].position.x) and is_equal_approx(rects["sound"].end.x, rects["gear"].position.x),
			"%s: wordmark, music and menu are grouped on the right" % str(size))
		# The wordmark is as tall as in landscape (44 px), so its bottom edge dips into the plaque's empty
		# top margin (the painted stars start ~2.5 px below the plaque box); never more than that.
		var logo_plaque: Rect2 = rects["logo"].intersection(rects["plaque"])
		Assert.is_true(logo_plaque.size.y <= 4.5, "%s: the wordmark only brushes the stars plaque's empty top margin (%s)" % [str(size), str(logo_plaque)])
		# One wordmark size for both orientations (the portrait one must not drift from landscape).
		var land_logo: Rect2 = LevelLayout.compute(Vector2(640.0, 360.0))["rects"]["logo"]
		Assert.is_true(is_equal_approx(rects["logo"].size.x, land_logo.size.x) and is_equal_approx(rects["logo"].size.y, land_logo.size.y),
			"%s: portrait wordmark %s has the landscape size %s" % [str(size), str(rects["logo"].size), str(land_logo.size)])
		Assert.is_true(is_equal_approx(rects["logo"].size.x / rects["logo"].size.y, 1.0 / LevelLayout.LOGO_ASPECT),
			"%s: wordmark keeps one aspect" % str(size))
		Assert.is_false(rects["instruction_area"].intersects(rects["board_inner"]) or rects["instruction_area"].intersects(rects["logo"]),
			"%s: speech bubbles avoid the Board window and the wordmark" % str(size))
		Assert.is_true(plaque.position.y < board.position.y and plaque.end.y > board.position.y,
			"%s: the stars plaque is mounted over the board's top edge" % str(size))
		Assert.is_true(clock.end.y <= board.position.y + 1.0 and clock.position.y >= 0.0,
			"%s: the clock moved up into the header (%s)" % [str(size), str(clock)])
		Assert.is_false(clock.intersects(plaque), "%s: the clock does not touch the stars plaque" % str(size))
		var zone_cards: Rect2 = rects["zone_cards"]
		Assert.is_true(board.end.y <= zone_cards.position.y, "%s: the board ends above the floating zone cards" % str(size))
		Assert.is_true(board.end.y >= rects["zone"].position.y - 10.0, "%s: no dead band between the board and the zone panel" % str(size))
		Assert.is_true(zone.end.y <= powers_top, "%s: the zone sits right above the decks and powers row" % str(size))
		Assert.equals(int(layout["zone_columns"]), 4, "%s: the zone panel holds 4 + 3 cards" % str(size))
		Assert.is_true(zone.size.x >= size.x * 0.65 and zone.size.y >= 100.0, "%s: the zone is a tall panel (%s)" % [str(size), str(zone.size)])
		Assert.is_true(layout["zone_card_size"].x >= 44.0, "%s: zone cards are >= 44 px" % str(size))
		var deck_card := 42.0 * float(layout["deck_card_scale"])
		Assert.is_true(deck_card >= 60.0, "%s: deck cards are big (%s px)" % [str(size), str(deck_card)])
		Assert.is_true(rects["deck_a"].size.x >= 88.0 and rects["deck_b"].end.x <= size.x, "%s: decks are big and on screen" % str(size))
		for button in layout["power_buttons"]:
			Assert.is_true(button.size.x >= 44.0 and button.size.y >= 44.0, "%s: compact Power buttons keep a 44 px target (%s)" % [str(size), str(button.size)])
		Assert.is_true(rects["powers"].position.x >= rects["deck_a"].end.x and rects["powers"].end.x <= rects["deck_b"].position.x,
			"%s: the Powers sit between the two decks" % str(size))
	Assert.is_false(LevelLayout.compute(Vector2(640, 360))["rects"].has("reserve_tab"), "landscape keeps the fixed Reserve")
	# Landscape Reserve: centred in the free strip left of the Clearing Zone, as big as that strip allows.
	for size in [Vector2(640, 360), Vector2(740, 360), Vector2(780, 360), Vector2(640, 480)]:
		var land: Dictionary = LevelLayout.compute(size)["rects"]
		var res: Rect2 = land["reserve"]
		var strip_right: float = land["zone"].position.x
		Assert.is_true(absf(res.get_center().x - strip_right * 0.5) <= 1.0 and res.end.x <= strip_right - 6.0,
			"%s: the Reserve is centred between the left edge and the zone (%s)" % [str(size), str(res)])
		Assert.is_true(res.size.x >= 150.0 and res.size.y >= 40.0 and res.end.y <= size.y,
			"%s: the Reserve fills the strip (%s)" % [str(size), str(res.size)])
		Assert.is_false(res.intersects(land["deck_a"]), "%s: the Reserve stays clear of deck A" % str(size))
		Assert.is_true(is_equal_approx(res.position.y, land["zone"].position.y) and is_equal_approx(res.end.y, land["zone"].end.y),
			"%s: the Reserve shares the Clearing Zone's top and bottom edges" % str(size))

# Zone slots stay inside the painted hole: landscape between the end caps (first / last card may enter
# at most a third of a cap), portrait inside the wood panel's real miolo, in every supported size.
func test_zone_slots_stay_inside_the_art_miolo() -> void:
	for size in [Vector2(640, 360), Vector2(740, 360), Vector2(780, 360), Vector2(840, 360), Vector2(640, 480)]:
		var rects: Dictionary = LevelLayout.compute(size)["rects"]
		var zone: Rect2 = rects["zone"]
		var cap := LevelLayout.LANDSCAPE_ZONE_CAP_SRC * zone.size.y / LevelLayout.LANDSCAPE_ZONE_ART_HEIGHT
		var slots: Rect2 = rects["zone_cards"]
		Assert.is_true(slots.position.x >= zone.position.x + cap - cap / 3.0 - 0.01 and slots.end.x <= zone.end.x - cap + cap / 3.0 + 0.01,
			"%s: landscape zone slots %s sit between the caps (cap %.1f, zone %s)" % [str(size), str(slots), cap, str(zone)])
	for size in [Vector2(360, 640), Vector2(360, 740), Vector2(360, 800)]:
		var layout: Dictionary = LevelLayout.compute(size)
		var zone: Rect2 = layout["rects"]["zone"]
		var miolo: Rect2 = layout["rects"]["zone_miolo"]
		var cards: Rect2 = layout["rects"]["zone_cards"]
		Assert.is_true(zone.encloses(miolo) and miolo.encloses(cards),
			"%s: portrait zone cards %s sit inside the panel's miolo %s" % [str(size), str(cards), str(miolo)])
		var side: float = layout["zone_card_size"].x
		Assert.is_true(side >= 50.0, "%s: portrait zone cards are >= 50 px (%.0f)" % [str(size), side])
		Assert.is_true(zone.end.y <= layout["rects"]["deck_a"].position.y, "%s: the taller panel stays above the decks" % str(size))
		Assert.is_true(side * 2.0 + 2.0 <= cards.size.y + 0.01 and side * 4.0 <= cards.size.x,
			"%s: the 4+3 cards (%.0f px) fit the miolo" % [str(size), side])

# The landscape zone / reserve strips are sliced: end caps and carved diamonds keep their native scale
# (target height / art height) at every width; only the plain slices stretch.
func test_landscape_strips_keep_caps_and_diamonds_undistorted() -> void:
	var cases := [
		{"slices": LevelLayout.ZONE_LANDSCAPE_SLICES, "art_h": 200.0},
		{"slices": LevelLayout.RESERVE_LANDSCAPE_SLICES, "art_h": 139.0},
	]
	for size in [Vector2(640, 360), Vector2(740, 360), Vector2(780, 360), Vector2(840, 360), Vector2(640, 480)]:
		var layout: Dictionary = LevelLayout.compute(size)["rects"]
		for index in cases.size():
			var rect: Rect2 = layout["zone"] if index == 0 else layout["reserve"]
			var slices: Array = cases[index]["slices"]
			var scale := rect.size.y / float(cases[index]["art_h"])
			var edges := UiHelpers.sliced_bar_edges(slices, scale, rect.size.x)
			Assert.is_true(is_equal_approx(edges[edges.size() - 1], rect.size.x), "%s strip %d: slices cover the whole width" % [str(size), index])
			for i in slices.size():
				var dest := edges[i + 1] - edges[i]
				if bool(slices[i][2]):
					var native := (float(slices[i][1]) - float(slices[i][0])) * scale
					Assert.is_true(absf(dest - native) <= 0.01, "%s strip %d: fixed slice %d stays at native scale (%.2f vs %.2f)" % [str(size), index, i, dest, native])
				else:
					var native := (float(slices[i][1]) - float(slices[i][0])) * scale
					Assert.is_true(dest / native >= 0.3 and dest / native <= 2.5, "%s strip %d: plain slice %d stretches %.2fx" % [str(size), index, i, dest / native])
