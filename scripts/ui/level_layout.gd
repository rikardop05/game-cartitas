class_name LevelLayout
extends RefCounted

## Responsive logical-pixel layout for the game HUD and its touch controls.
## Rectangles are recomputed from the expanded viewport (the content-scale size remains
## the orientation's design minimum); art can intentionally overlap the board, controls cannot.

const FRAME_MARGIN := 12.0
const LAND_FRAME_ASPECT := 1.5
# Landscape bottom band (slim Reserve plate + Clearing Zone bar), see _landscape.
const LANDSCAPE_BOTTOM_BAND := 42.0
const LANDSCAPE_BOARD_GAP := 4.0
const LANDSCAPE_RESERVE_HEIGHT := 40.0
const LANDSCAPE_RESERVE_WIDTH := 160.0
const LANDSCAPE_ZONE_HEIGHT := 40.0
const LANDSCAPE_ZONE_MAX_WIDTH := 372.0
const LANDSCAPE_ZONE_BOTTOM_MARGIN := 4.0
## Zone cards are a little taller than the bar (they float over it, casting a shadow on the wood).
const LANDSCAPE_ZONE_CARD_SIDE := 44.0
const CLOCK_SCALE_LANDSCAPE := 0.8
const LANDSCAPE_BOARD_SHADE_TARGET := Vector2(444.055, 220.68)
const LANDSCAPE_STOPWATCH_RECT := Rect2(-15.935, 19.125, 56.85, 53.695)
const LANDSCAPE_HERO_RECT := Rect2(-207.835, -14.275, 276.895, 361.135)
const LANDSCAPE_DECK_TABLE_SIZE := Vector2(71.0, 71.0)
const LANDSCAPE_DECK_A_TABLE_OFFSET := Vector2(14.68, -2.15)
const LANDSCAPE_DECK_B_TABLE_OFFSET := Vector2(-12.14, -7.22)

static func compute(viewport_size: Vector2) -> Dictionary:
	var size := Vector2(maxf(1.0, viewport_size.x), maxf(1.0, viewport_size.y))
	if size.x >= size.y:
		return _landscape(size)
	return _portrait(size)

## Layer order inside the level screen (back to front): background, board shade/frame,
## HERO (z = HERO_Z, inside the BoardFrame, below the cards so she never hides one), deck slots / powers / zone (z = 8), HUD.
const HERO_Z := 1
## Portrait Reserve drawer: collapsed tab size (the touch width must stay >= 44).
## The painted Reserve box keeps its art aspect (panel_reserve_field.png, 1829x741) and, collapsed,
## peeks RESERVE_PEEK px of its top edge above the bottom of the screen (24% of its height).
const RESERVE_ART_ASPECT := 1829.0 / 741.0
const RESERVE_BOX_HEIGHT := 100.0
const RESERVE_PEEK := 24.0
const FOREGROUND_Z := 8

static func _portrait(size: Vector2) -> Dictionary:
	var w := size.x
	var h := size.y
	var edge := 8.0
	var card_side := minf(58.0, maxf(32.0, (w - 48.0) / 4.0))
	var zone_gap := 6.0
	var zone_cols := 4
	var zone_row_width := zone_cols * card_side + (zone_cols - 1) * zone_gap
	var zone_height := card_side * 2.0 + 18.0
	# The Reserve is a drawer: collapsed, the top RESERVE_PEEK px of its painted box peek over the
	# screen bottom (card count on it); open, the box slides up over the lower Clearing Zone row.
	var reserve_height := RESERVE_BOX_HEIGHT
	var reserve_width := minf(w - edge * 2.0, reserve_height * RESERVE_ART_ASPECT)
	var reserve_x := (w - reserve_width) * 0.5
	var reserve_tab := Rect2(reserve_x, h - RESERVE_PEEK, reserve_width, RESERVE_PEEK)
	var reserve := Rect2(reserve_x, h - reserve_height - 6.0, reserve_width, reserve_height)
	var zone_height_bottom := h - 28.0
	var zone := Rect2(edge, zone_height_bottom - zone_height, w - edge * 2.0, zone_height)
	var power_height := 58.0
	var powers := Rect2(edge, zone.position.y - power_height - 6.0, w - edge * 2.0, power_height)
	# The clock lives in the header, left of the stars plaque (second header row).
	# One header strip: back | clock | logo | music | menu. The stars plaque straddles the top rim of
	# the Board frame, so the frame starts right under the strip (board_top = plaque centre).
	var clock := Rect2(46.0, 6.0, 86.0, 34.0)
	var plaque := Rect2((w - 96.0) * 0.5, 31.0, 96.0, 32.0)
	var board_top := plaque.position.y + plaque.size.y * 0.5
	var board_bottom := powers.position.y - 4.0
	var board := Rect2(edge, board_top, w - edge * 2.0, maxf(80.0, board_bottom - board_top))
	var deck_side := 58.0
	var deck_y := powers.position.y
	var deck_a := Rect2(edge, deck_y, deck_side, deck_side)
	var deck_b := Rect2(w - edge - deck_side, deck_y, deck_side, deck_side)
	var panel_left := deck_a.end.x + 7.0
	var panel_right := deck_b.position.x - 7.0
	powers = Rect2(panel_left, deck_y, maxf(64.0, panel_right - panel_left), power_height)
	var powers_inner := powers.grow(-5.0)
	var button_gap := 2.0
	var button_width := (powers_inner.size.x - button_gap * 2.0) / 3.0
	var power_buttons: Array[Rect2] = []
	for index in 3:
		power_buttons.append(Rect2(
			powers_inner.position.x + index * (button_width + button_gap),
			powers_inner.position.y,
			button_width,
			powers_inner.size.y))
	var zone_cards := Rect2(
		(w - zone_row_width) * 0.5,
		zone.position.y + 8.0,
		zone_row_width,
		card_side * 2.0 + zone_gap)
	var reserve_inner := reserve.grow(-5.0)
	var logo := Rect2((w - 88.0) * 0.5, 0.0, 88.0, 34.0)
	var back := Rect2(1.0, 1.0, 44.0, 44.0)
	var sound := Rect2(w - 94.0, 1.0, 44.0, 44.0)
	# Help lives in the settings overlay in portrait (no top-bar button).
	var help := Rect2()
	var gear := Rect2(w - 47.0, 1.0, 44.0, 44.0)
	var title := Rect2()
	var stopwatch := Rect2(3.0, 1.0, 32.0, 32.0)
	# Endless: the run score plate takes the stars plaque's place.
	var score := plaque
	# Speech bubbles live in the header, right of the clock (over the wordmark and music/menu
	# icons, which are never needed while it shows): there is no free band beside the Board in
	# portrait, and a bubble inside it covered playable cards.
	var instruction := Rect2(clock.end.x + 4.0, 2.0, w - clock.end.x - 8.0, 28.0)
	var mascot := Rect2(0.0, board.position.y + 12.0, minf(116.0, w * 0.32), maxf(80.0, board.size.y - 24.0))
	# The hero stands on the left edge, partly off-screen, from mid-board down to the deck row;
	# she is drawn in front of the board frame but behind the deck/powers/zone panels (see
	# HERO_Z), and the cards start to her right. Unlike the other rects this one may leave
	# the viewport on purpose.
	# Small on purpose: she lives mostly in the deck row and only peeks into the board's bottom
	# corner, so the cards (drawn above her) never read against her art.
	var hero_height := minf(h * 0.30, 190.0)
	var hero_width := hero_height / 1.62
	var hero := Rect2(-w * 0.12, deck_a.end.y + 4.0 - hero_height, hero_width, hero_height)
	var frame_inner := board.grow(-FRAME_MARGIN)
	var rects := {
		"back": back,
		"sound": sound,
		"logo": logo,
		"plaque": plaque,
		"help": help,
		"gear": gear,
		"level_title": title,
		"clock_pill": clock,
		"stopwatch_in_pill": stopwatch,
		"score_pill": score,
		"board_frame": board,
		"board_inner": frame_inner,
		"deck_a": deck_a,
		"deck_b": deck_b,
		"powers": powers,
		"powers_inner": powers_inner,
		"reserve": reserve,
		"reserve_tab": reserve_tab,
		"reserve_inner": reserve_inner,
		"zone": zone,
		"zone_cards": zone_cards,
		"mascot_area": mascot,
		"instruction_area": instruction,
	}
	# The open drawer is a transient overlay on the zone, so only its tab is a fixed target.
	var interactive: Array[Rect2] = [back, sound, gear, deck_a, deck_b, reserve_tab, zone_cards, board]
	interactive.append_array(power_buttons)
	return {
		"orientation": "portrait",
		"hero_rect": hero,
		"viewport": size,
		"hud": Rect2(Vector2.ZERO, size),
		"header_height": plaque.end.y + 3.0,
		"rects": rects,
		"interactive": interactive,
		"power_buttons": power_buttons,
		"zone_columns": zone_cols,
		"zone_card_size": Vector2(card_side, card_side),
		"zone_h_separation": zone_gap,
		"zone_v_separation": zone_gap,
		# The text is centred on the free wood: stopwatch badge right edge (35) .. plank rim (~82).
		"clock_text_inset": 36.0,
	}

static func _landscape(size: Vector2) -> Dictionary:
	var w := size.x
	var h := size.y
	var edge := 8.0
	var header_height := 48.0
	# Slim bottom band (Reserve plate + Clearing Zone bar side by side) so the Board gets the height.
	# It is LANDSCAPE_BOTTOM_BAND px tall counting the screen-bottom margin; the Board ends
	# LANDSCAPE_BOARD_GAP px above it.
	var reserve_height := LANDSCAPE_RESERVE_HEIGHT
	var bottom_y := h - LANDSCAPE_BOTTOM_BAND
	var reserve_width := LANDSCAPE_RESERVE_WIDTH
	var reserve := Rect2(edge, bottom_y, reserve_width, reserve_height)
	var zone_height := LANDSCAPE_ZONE_HEIGHT
	var powers_x := w - edge - 64.0
	var deck_side := 58.0
	var board_x := maxf(112.0, w * 0.22)
	var board_right := powers_x - 12.0
	var available_width := maxf(180.0, board_right - board_x)
	var available_height := maxf(150.0, bottom_y - LANDSCAPE_BOARD_GAP - header_height)
	# More vertical viewport space should grow the play window instead of leaving a dead band.
	# The 9-sliced painted border keeps its corners while the center adapts (square-ish at 4:3).
	var aspect_progress := clampf((w / h - 4.0 / 3.0) / (16.0 / 9.0 - 4.0 / 3.0), 0.0, 1.0)
	var frame_aspect := lerpf(1.0, LAND_FRAME_ASPECT, aspect_progress)
	var board_height := minf(available_height, available_width / frame_aspect)
	var board_width := available_width if board_height >= available_height - 0.01 else board_height * frame_aspect
	var board := Rect2(board_x, header_height + (available_height - board_height) * 0.5, board_width, board_height)
	var powers_height := minf(156.0, maxf(104.0, board.size.y * 0.72))
	var powers := Rect2(powers_x, board.position.y + 8.0, 64.0, powers_height)
	var powers_inner := powers.grow(-5.0)
	var power_gap := 2.0
	var power_height := (powers_inner.size.y - power_gap * 2.0) / 3.0
	var power_buttons: Array[Rect2] = []
	for index in 3:
		power_buttons.append(Rect2(
			powers_inner.position.x,
			powers_inner.position.y + index * (power_height + power_gap),
			powers_inner.size.x,
			power_height))
	# The 71 px table bottoms at the top of the Reserve; keep its stack hit target
	# clear of that strip after the round-two resize.
	var deck_y := minf(
		board.end.y - deck_side,
		bottom_y - LANDSCAPE_DECK_TABLE_SIZE.y - LANDSCAPE_DECK_A_TABLE_OFFSET.y)
	var deck_a_origin := Vector2(edge, deck_y) + LANDSCAPE_DECK_A_TABLE_OFFSET
	var deck_b_origin := Vector2(w - edge - deck_side, deck_y) + LANDSCAPE_DECK_B_TABLE_OFFSET
	var deck_a := Rect2(deck_a_origin, LANDSCAPE_DECK_TABLE_SIZE)
	var deck_b := Rect2(deck_b_origin, LANDSCAPE_DECK_TABLE_SIZE)
	# The Clearing Zone bar sits centred under the Board, beside the Reserve plate; its slots are
	# fitted to the bar's wooden hole (render() spreads the leftover width into the gaps).
	var zone_width := minf(LANDSCAPE_ZONE_MAX_WIDTH, maxf(100.0, board.size.x))
	var zone_x := clampf(board.get_center().x - zone_width * 0.5, reserve.end.x + 8.0, maxf(reserve.end.x + 8.0, w - edge - zone_width))
	# The bar grows down to the safe screen edge (LANDSCAPE_ZONE_BOTTOM_MARGIN) and up to a small gap
	# under the Board frame; the cards are a little taller than the bar and float over its wood.
	var zone := Rect2(zone_x, h - LANDSCAPE_ZONE_BOTTOM_MARGIN - zone_height, zone_width, zone_height)
	var card_side := LANDSCAPE_ZONE_CARD_SIDE
	var zone_gap := 2.0
	var zone_row_width := zone_width - 30.0
	var zone_cards := Rect2(
		zone.position.x + (zone.size.x - zone_row_width) * 0.5,
		zone.position.y + (zone.size.y - card_side) * 0.5,
		zone_row_width,
		card_side)
	# Hand-tuned in the editor at 1280x720 (640x360 logical): the clock plank is a 100x97 box drawn
	# at CLOCK_SCALE_LANDSCAPE from its top-left corner, and may poke above the viewport on purpose.
	var clock := Rect2(51.0, -15.0, 100.0, 97.0)
	var clock_text := Rect2(45.0, 28.0, 31.0, 40.0)
	var plaque := Rect2((w - 90.0) * 0.5, 6.0, 90.0, 36.0)
	var logo := Rect2(w - 240.0, 2.0, 110.0, 50.0)
	# The Reserve plate is the slim left half of the bottom band (9-sliced to its box).
	reserve = Rect2(7.0, bottom_y, reserve_width, reserve_height)
	var back := Rect2(6.0, 8.0, 32.0, 32.0)
	var help := Rect2(w - 128.0, 8.0, 32.0, 32.0)
	var gear := Rect2(w - 90.0, 6.0, 32.0, 32.0)
	var sound := Rect2(w - 48.0, 6.0, 32.0, 32.0)
	var title := Rect2()
	var stopwatch := LANDSCAPE_STOPWATCH_RECT
	var score := Rect2(clock.end.x + 6.0, 6.0, 84.0, 32.0)
	# Use the clear strip between the stopwatch plank and stars plaque. It is just
	# above the board's top-left corner, never over the cards or header controls.
	var bubble_left := clock.position.x + clock.size.x * CLOCK_SCALE_LANDSCAPE + 2.0
	var bubble_right := plaque.position.x - 2.0
	var instruction := Rect2(
		bubble_left, 3.0, maxf(36.0, bubble_right - bubble_left), 28.0)
	var mascot := Rect2(0.0, board.position.y + 8.0, minf(148.0, board.position.x), maxf(80.0, board.size.y - 16.0))
	var frame_inner := board.grow(-FRAME_MARGIN)
	var rects := {
		"back": back,
		"sound": sound,
		"logo": logo,
		"plaque": plaque,
		"help": help,
		"gear": gear,
		"level_title": title,
		"clock_pill": clock,
		"stopwatch_in_pill": stopwatch,
		"score_pill": score,
		"board_frame": board,
		"board_inner": frame_inner,
		"deck_a": deck_a,
		"deck_b": deck_b,
		"powers": powers,
		"powers_inner": powers_inner,
		"reserve": reserve,
		"reserve_inner": reserve.grow(-5.0),
		"zone": zone,
		"zone_cards": zone_cards,
		"mascot_area": mascot,
		"instruction_area": instruction,
	}
	var interactive: Array[Rect2] = [back, help, gear, sound, deck_a, deck_b, reserve, zone_cards, board]
	interactive.append_array(power_buttons)
	return {
		"orientation": "landscape",
		"viewport": size,
		"hud": Rect2(0.0, 0.0, w, maxf(header_height, logo.end.y)),
		"header_height": header_height,
		"rects": rects,
		"board_shade_target": Rect2(Vector2(7.0, 7.0), LANDSCAPE_BOARD_SHADE_TARGET),
		"interactive": interactive,
		"power_buttons": power_buttons,
		"zone_columns": 7,
		"zone_card_size": Vector2(card_side, card_side),
		"zone_h_separation": zone_gap,
		"zone_v_separation": zone_gap,
		"clock_text_inset": 42.0,
		"clock_text_rect": clock_text,
		"clock_scale": CLOCK_SCALE_LANDSCAPE,
	}
