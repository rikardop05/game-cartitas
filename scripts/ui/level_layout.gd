class_name LevelLayout
extends RefCounted

## Responsive logical-pixel layout for the game HUD and its touch controls.
## Rectangles are recomputed from the expanded viewport (the content-scale size remains
## the orientation's design minimum); art can intentionally overlap the board, controls cannot.

const FRAME_MARGIN := 12.0
const LAND_FRAME_ASPECT := 1.5
# Landscape has no top HUD strip: clock/back sit left of the frame, stars on its top rim, logo/menu top
# right. The Board frame spans from LANDSCAPE_FRAME_TOP down to LANDSCAPE_BOARD_BOTTOM_BAND px above
# the screen bottom (the Clearing Zone cards float just below it).
const LANDSCAPE_FRAME_TOP := 4.0
const LANDSCAPE_FRAME_LEFT_RATIO := 0.13
const LANDSCAPE_FRAME_LEFT_MIN := 92.0
## The Board stops this far before the Powers column so the wordmark (100 px wide) never covers the window.
const LANDSCAPE_LOGO_ROOM := 16.0
const LANDSCAPE_LOGO_WIDTH := LOGO_WIDTH
const LANDSCAPE_POWERS_GAP := 4.0
## Painted hole of board_frame_hq.png at BoardFrameArt.SCALE, rounded outwards so cards clear the bars.
const LANDSCAPE_FRAME_HOLE := Vector4(14.0, 17.0, 14.0, 17.0) # left, top, right, bottom
# Landscape bottom band (Reserve plate + Clearing Zone bar side by side), see _landscape.
## Top of the Reserve plate / bottom of the left deck table, measured up from the screen bottom.
const LANDSCAPE_BOTTOM_BAND := 45.0
## The Board frame ends this far above the screen bottom (just over the floating zone cards).
const LANDSCAPE_BOARD_BOTTOM_BAND := 61.0
const LANDSCAPE_BOARD_GAP := 4.0
const LANDSCAPE_RESERVE_HEIGHT := 40.0
const LANDSCAPE_RESERVE_WIDTH := 118.0
const LANDSCAPE_RESERVE_BOTTOM_MARGIN := 2.0
const LANDSCAPE_ZONE_HEIGHT := 52.0
const LANDSCAPE_ZONE_LEFT_RATIO := 0.31
const LANDSCAPE_ZONE_MAX_WIDTH := 420.0
const LANDSCAPE_ZONE_BOTTOM_MARGIN := 4.0
## Zone cards are a little taller than the bar (they float over it, casting a shadow on the wood).
## Never smaller than 44 px; keep >= ~88% of the Board's card (see render() / the layout test).
const LANDSCAPE_ZONE_CARD_SIDE := 50.0
## Zone cards grow with the Board's cards (>= 90%) up to this side, floating higher over the bar.
const LANDSCAPE_ZONE_CARD_SIDE_MAX := 60.0
const CLOCK_SCALE_LANDSCAPE := 0.74
## Landscape hero (screen coordinates, may bleed off the left/bottom edges): as tall as the screen,
## her head in the left column and her cape reaching ~40 px into the Board frame (cards draw above her).
const LANDSCAPE_HERO_ASPECT := 276.895 / 361.135
const LANDSCAPE_HERO_FRAME_OVERLAP := 6.0
## The face sits ~46%..74% across her box (measured on the wolf, rabbit and cat art): the box is narrow enough
## that its left 46% (face edge) stays on screen: right edge (~112) - 0.54 * width >= ~10.
const LANDSCAPE_HERO_WIDTH := 176.0
const LANDSCAPE_HERO_FACE_LEFT := 0.46
## The hero starts below the stacked back arrow + clock in the left column.
const LANDSCAPE_HERO_TOP := 100.0
const LANDSCAPE_BOARD_SHADE_TARGET := Vector2(444.055, 220.68)
## The tuned stopwatch badge, enlarged 17% about its centre (bigger ring without a longer plank).
const LANDSCAPE_STOPWATCH_RECT := Rect2(-23.9, 11.6, 72.8, 68.7)
## Local to the Board frame; only its right ~118 px show beside the frame (the rest bleeds off-screen).
const LANDSCAPE_HERO_RECT := Rect2(-243.0, -14.275, 276.895, 361.135)
const LANDSCAPE_DECK_TABLE_SIZE := Vector2(71.0, 71.0)
const LANDSCAPE_DECK_A_TABLE_OFFSET := Vector2(4.0, -2.15)
const LANDSCAPE_DECK_B_TABLE_OFFSET := Vector2(-10.0, -7.22)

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
## The art's top 104 of 741 rows are transparent above its carved rim (only the corner blocks rise into
## them): collapsed, the box sits this much higher so the PEEK strip shows painted rim, never empty
## alpha, and the card count on it stays whole on screen (W2.4).
const RESERVE_ART_TOP_GAP := 104.0 / 741.0
## The corner blocks start at row 58 of 741: the deck row stays clear of them.
const RESERVE_ART_CORNER_TOP := 58.0 / 741.0
const FOREGROUND_Z := 8
## Portrait footer numbers (design px): wide low Clearing Zone, big decks with compact Powers between.
const PORTRAIT_ZONE_ROW_INSET := 34.0
## The hole of the portrait Clearing Zone art as fractions of its box (x, y, w, h): cards stay inside it.
const PORTRAIT_ZONE_MIOLO := Rect2(0.0955, 0.11, 0.809, 0.78)
## The portrait panel is drawn at the art's native proportion (1008x480): PORTRAIT_ZONE_ART_HEIGHT tall (it grows
## down into the gap above the decks; its top, the Board and everything else stay put), its painted right
## edge (966 of 1008 px) flush with the Board frame's right edge.
const PORTRAIT_ZONE_ART_HEIGHT := 131.0
const PORTRAIT_ZONE_ART_ASPECT := 1008.0 / 480.0
const PORTRAIT_ZONE_ART_RIGHT := 966.0 / 1008.0
## Landscape Clearing Zone art: the end caps (with the vines) are LANDSCAPE_ZONE_CAP_SRC of the art's
## LANDSCAPE_ZONE_ART_HEIGHT visible rows, drawn at the native scale; slots live between them (the first
## and last card may overlap at most a third of a cap).
const LANDSCAPE_ZONE_CAP_SRC := 180.0
## Horizontal slices [src_x0, src_x1, fixed] of the landscape strips' art (see UiHelpers.sliced_bar).
const ZONE_LANDSCAPE_SLICES := [
	[0, 180, true], [180, 460, false], [460, 620, true], [620, 920, false], [920, 1080, true],
	[1080, 1380, false], [1380, 1540, true], [1540, 1820, false], [1820, 2000, true],
]
const RESERVE_LANDSCAPE_SLICES := [[0, 118, true], [118, 762, false], [762, 880, true]]
const LANDSCAPE_ZONE_ART_HEIGHT := 200.0
const PORTRAIT_ZONE_CARD_MAX := 58.0
const PORTRAIT_ZONE_HEIGHT := 120.0
const PORTRAIT_ZONE_WIDTH_RATIO := 0.70
const PORTRAIT_ZONE_LEFT_RATIO := 0.28
## Gap between the zone bar and the deck/powers row below it.
const PORTRAIT_ZONE_GAP := 12.0
const PORTRAIT_BOARD_GAP := 4.0
const PORTRAIT_DECK_SIDE := 92.0
const PORTRAIT_POWERS_MIN_WIDTH := 150.0
const PORTRAIT_POWERS_HEIGHT := 70.0
const PORTRAIT_DECK_TABLE_MARGIN := 8.0
const PORTRAIT_BOARD_TOP := 45.0
## Wordmark art is 1748x866 (aspect ~2.02); it fills the header height left of the stars plaque.
## The wordmark has the SAME on-screen size in both orientations (LOGO_WIDTH x LOGO_WIDTH*LOGO_ASPECT).
const LOGO_WIDTH := 92.0
const LOGO_ASPECT := 0.48
const PORTRAIT_CLOCK_SIZE := Vector2(94.0, 40.0)

static func _portrait(size: Vector2) -> Dictionary:
	var w := size.x
	var h := size.y
	var edge := 8.0
	# Clearing Zone: ONE wide, low row (7 slots) under the Board; the cards float a little taller than
	# the bar (like landscape) so the saved height goes to the Board and the decks.
	var zone_gap := 2.0
	var zone_cols := 4
	var zone_height := PORTRAIT_ZONE_ART_HEIGHT
	# (wider portrait screens keep the old 70% width; only the 360-wide phones get the native proportion)
	var zone_width := maxf(floorf(zone_height * PORTRAIT_ZONE_ART_ASPECT), floorf(w * PORTRAIT_ZONE_WIDTH_RATIO))
	# The cards live in the REAL hole of the painted panel (clearing_zone_portrait_1008x480.png): the carved
	# wood rim and the corner vines take ~9% of the width and ~11.5% of the height on every side.
	var zone_miolo_size := Vector2(zone_width * PORTRAIT_ZONE_MIOLO.size.x, zone_height * PORTRAIT_ZONE_MIOLO.size.y)
	var card_side := clampf(floorf(minf((zone_miolo_size.x - zone_gap * (zone_cols - 1)) / float(zone_cols), (zone_miolo_size.y - zone_gap) * 0.5)), 32.0, PORTRAIT_ZONE_CARD_MAX)
	var zone_row_width := card_side * zone_cols + zone_gap * (zone_cols - 1)
	# The Reserve is a drawer: collapsed, the top RESERVE_PEEK px of its painted box peek over the
	# screen bottom (card count on it); open, the box slides up over the lower Clearing Zone row.
	var reserve_height := RESERVE_BOX_HEIGHT
	var reserve_width := minf(w - edge * 2.0, reserve_height * RESERVE_ART_ASPECT)
	var reserve_x := (w - reserve_width) * 0.5
	var reserve_tab := Rect2(reserve_x, h - RESERVE_PEEK, reserve_width, RESERVE_PEEK)
	var reserve := Rect2(reserve_x, h - reserve_height - 6.0, reserve_width, reserve_height)
	# Collapsed, the box rises by its transparent top so the peek is painted rim (count included).
	var reserve_closed := Rect2(reserve_x, h - RESERVE_PEEK - reserve_height * RESERVE_ART_TOP_GAP, reserve_width, reserve_height)
	# Footer (bottom up): the Reserve tab peeks at the very bottom, the deck/powers row sits on it (clear of
	# the box's corner blocks), the zone bar floats over the row's top edge gap, and the Board takes the rest.
	var deck_side := minf(PORTRAIT_DECK_SIDE, (w - edge * 2.0 - PORTRAIT_POWERS_MIN_WIDTH - 10.0) * 0.5)
	var deck_y := reserve_closed.position.y + reserve_height * RESERVE_ART_CORNER_TOP - 2.0 - deck_side
	# The tall wooden panel sits right of the hero's strip (reference: ~12%..89% of the width).
	var zone := Rect2(
		minf(floorf((w - edge) - zone_width * PORTRAIT_ZONE_ART_RIGHT), w - zone_width),
		deck_y - PORTRAIT_ZONE_GAP - PORTRAIT_ZONE_HEIGHT,
		zone_width, zone_height)
	var power_height := PORTRAIT_POWERS_HEIGHT
	var powers := Rect2()
	# The clock lives in the header, left of the stars plaque (second header row).
	# One header strip: back | clock | logo | music | menu. The stars plaque straddles the top rim of
	# the Board frame, so the frame starts right under the strip (board_top = plaque centre).
	# Compact header (~6% of the height): small icons inside 44 px touch areas, the wordmark grouped
	# with music and menu on the right. The frame starts at PORTRAIT_BOARD_TOP; the (smaller) stars
	# plaque is centred on its top rim, just under the wordmark.
	var clock := Rect2(44.0, 0.0, PORTRAIT_CLOCK_SIZE.x, PORTRAIT_CLOCK_SIZE.y)
	var board_top := PORTRAIT_BOARD_TOP
	var plaque := Rect2((w - 80.0) * 0.5, board_top - 5.0, 80.0, 27.0)
	# The floating zone cards end up to (card - bar)/2 above the bar: the Board stops just over them.
	var board_bottom := zone.position.y - PORTRAIT_BOARD_GAP
	var board := Rect2(edge, board_top, w - edge * 2.0, maxf(80.0, board_bottom - board_top))
	var deck_a := Rect2(edge, deck_y, deck_side, deck_side)
	var deck_b := Rect2(w - edge - deck_side, deck_y, deck_side, deck_side)
	var panel_left := deck_a.end.x + 5.0
	var panel_right := deck_b.position.x - 5.0
	powers = Rect2(panel_left, deck_y + deck_side - power_height, maxf(64.0, panel_right - panel_left), power_height)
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
	var zone_miolo := Rect2(
		zone.position + Vector2(zone_width * PORTRAIT_ZONE_MIOLO.position.x, zone_height * PORTRAIT_ZONE_MIOLO.position.y),
		zone_miolo_size)
	var zone_cards := Rect2(
		zone_miolo.position.x,
		zone_miolo.position.y + (zone_miolo.size.y - (card_side * 2.0 + zone_gap)) * 0.5,
		zone_miolo.size.x,
		card_side * 2.0 + zone_gap)
	var reserve_inner := reserve.grow(-5.0)
	# Header, right group (as in the reference): logo, music, menu - tight, with 44 px touch areas.
	var logo := Rect2(w - 88.0 - LOGO_WIDTH, 0.0, LOGO_WIDTH, LOGO_WIDTH * LOGO_ASPECT)
	var back := Rect2(0.0, 0.0, 44.0, 44.0)
	var sound := Rect2(w - 88.0, 0.0, 44.0, 44.0)
	# Help lives in the settings overlay in portrait (no top-bar button).
	var help := Rect2()
	var gear := Rect2(w - 44.0, 0.0, 44.0, 44.0)
	var title := Rect2()
	var stopwatch := Rect2(1.0, 0.0, 40.0, 40.0)
	# Endless: the run score plate takes the stars plaque's place.
	var score := plaque
	# Speech bubbles live in the header, right of the clock (over the wordmark and music/menu
	# icons, which are never needed while it shows): there is no free band beside the Board in
	# portrait, and a bubble inside it covered playable cards.
	# (The header has no free band any more: the wordmark and icons fill it.) The bubble sits over the
	# Clearing Zone bar: it shows at the start of a Level/Round, when the zone is empty, and never
	# covers the Board, the wordmark or the icons.
	var instruction := Rect2(zone.position.x, zone.position.y - 4.0, zone.size.x, zone.size.y + 8.0)
	var mascot := Rect2(0.0, board.position.y + 12.0, minf(116.0, w * 0.32), maxf(80.0, board.size.y - 24.0))
	# The hero stands on the left edge, partly off-screen, from mid-board down to the deck row;
	# she is drawn in front of the board frame but behind the deck/powers/zone panels (see
	# HERO_Z), and the cards start to her right. Unlike the other rects this one may leave
	# the viewport on purpose.
	# Small on purpose: she lives mostly in the deck row and only peeks into the board's bottom
	# corner, so the cards (drawn above her) never read against her art.
	# She stands behind the Clearing Zone bar at the left: head and shoulders rise above the bar over
	# the Board's bottom-left corner (cards draw above her), the bar and decks cover her legs.
	# Her face must stay outside the Board window: the figure starts right under the Board frame, in the
	# column left of the zone panel (the panel, decks and Reserve cover her legs); box right = panel left + 6.
	var hero_height := 240.0
	var hero_width := hero_height / 1.62
	# (anchored on the column left of where the panel used to start, so the hero does not move)
	var hero_anchor_x := floorf(w * PORTRAIT_ZONE_LEFT_RATIO)
	var hero := Rect2(hero_anchor_x + 6.0 - hero_width, board.end.y + 2.0, hero_width, hero_height)
	var frame_inner := Rect2(
		board.position + Vector2(LANDSCAPE_FRAME_HOLE.x, LANDSCAPE_FRAME_HOLE.y),
		board.size - Vector2(LANDSCAPE_FRAME_HOLE.x + LANDSCAPE_FRAME_HOLE.z, LANDSCAPE_FRAME_HOLE.y + LANDSCAPE_FRAME_HOLE.w))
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
		"reserve_closed": reserve_closed,
		"reserve_inner": reserve_inner,
		"zone": zone,
		"zone_cards": zone_cards,
		"zone_miolo": zone_miolo,
		"mascot_area": mascot,
		"instruction_area": instruction,
	}
	# The open drawer is a transient overlay on the zone, so only its tab is a fixed target.
	# The header touch areas (44 px) may brush the frame's carved top rim, so the Board target is its window.
	var interactive: Array[Rect2] = [back, sound, gear, deck_a, deck_b, reserve_tab, zone_cards, frame_inner]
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
		# The deck pile (face + PILE_MAX_EDGES edges, 54 px at scale 1) fills its table minus a margin.
		"deck_card_scale": (deck_side - PORTRAIT_DECK_TABLE_MARGIN) / 54.0,
		# The text is centred on the free wood: stopwatch badge right edge (35) .. plank rim (~82).
		"clock_text_inset": 42.0,
		"clock_font": 18,
	}

static func _landscape(size: Vector2) -> Dictionary:
	var w := size.x
	var h := size.y
	var edge := 8.0
	# No HUD strip on top: the Board frame starts at LANDSCAPE_FRAME_TOP and runs down to
	# LANDSCAPE_BOARD_BOTTOM_BAND above the screen bottom (the zone cards float just below it).
	# The Reserve plate and the left deck table end LANDSCAPE_BOTTOM_BAND above the bottom.
	var header_height := LANDSCAPE_FRAME_TOP
	var reserve_height := LANDSCAPE_RESERVE_HEIGHT
	# The Reserve strip is as tall as the Clearing Zone bar and shares its top and bottom edges; deck A's table
	# ends right above it.
	var bottom_y := h - LANDSCAPE_ZONE_BOTTOM_MARGIN - LANDSCAPE_ZONE_HEIGHT
	var reserve_width := LANDSCAPE_RESERVE_WIDTH
	var reserve := Rect2(edge, bottom_y, reserve_width, reserve_height)
	var zone_height := LANDSCAPE_ZONE_HEIGHT
	var powers_x := w - edge - 64.0
	var deck_side := 58.0
	var board_x := maxf(LANDSCAPE_FRAME_LEFT_MIN, w * LANDSCAPE_FRAME_LEFT_RATIO)
	# The Board ends before the wordmark (top-right) so its bow never covers the frame's right post.
	var board_right := minf(powers_x - LANDSCAPE_POWERS_GAP, w - 4.0 - LANDSCAPE_LOGO_WIDTH - 2.0)
	var available_width := maxf(180.0, board_right - board_x)
	var available_height := maxf(150.0, h - LANDSCAPE_BOARD_BOTTOM_BAND - header_height)
	# More vertical viewport space should grow the play window instead of leaving a dead band.
	# BoardFrameArt keeps its corners and ornaments undistorted whatever the aspect (4:3 is squarer).
	var aspect_progress := clampf((w / h - 4.0 / 3.0) / (16.0 / 9.0 - 4.0 / 3.0), 0.0, 1.0)
	var frame_aspect := lerpf(1.0, LAND_FRAME_ASPECT, aspect_progress)
	var board_height := minf(available_height, available_width / frame_aspect)
	var board_width := available_width if board_height >= available_height - 0.01 else board_height * frame_aspect
	var board := Rect2(board_x, header_height + (available_height - board_height) * 0.5, board_width, board_height)
	# Top-right: menu + music (small), then the logo over the corner of the Powers column.
	# Small icons inside 44 px touch areas (level_screen insets the art), menu then music at the corner.
	var gear := Rect2(w - 88.0, 0.0, 44.0, 44.0)
	var sound := Rect2(w - 44.0, 0.0, 44.0, 44.0)
	# The wordmark is as wide as the space above the Powers column allows (it may overlap the frame's
	# empty top-right corner only when the Board is narrower than the viewport leaves room for).
	# (it may cover the frame's carved top-right corner, as in the reference, but never the Board window)
	var logo_width := LANDSCAPE_LOGO_WIDTH
	# Menu + music sit in the very top corner row; the wordmark hangs right under them (no overlap).
	var logo := Rect2(w - 4.0 - logo_width, 37.0, logo_width, logo_width * LOGO_ASPECT)
	var powers_y := logo.end.y - 3.0
	var deck_b_top_limit := h - LANDSCAPE_ZONE_BOTTOM_MARGIN - zone_height \
		- maxf(0.0, (LANDSCAPE_ZONE_CARD_SIDE_MAX - zone_height) * 0.5) - 1.0 - LANDSCAPE_DECK_TABLE_SIZE.y
	# The powers column hugs the Board's right frame (same small gap as deck B below it), instead of
	# the far right edge: on a wide phone that leaves the panel next to the play area.
	var panel_left := board.end.x + LANDSCAPE_POWERS_GAP
	# Under the wordmark: never over the logo.
	powers_y = maxf(powers_y, logo.end.y + 1.0)
	var powers_height := clampf(minf(156.0, maxf(104.0, board.size.y * 0.72)), 96.0, maxf(96.0, deck_b_top_limit - 4.0 - powers_y))
	var powers := Rect2(panel_left, powers_y, 64.0, powers_height)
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
	# Deck B (right) must also stay above the floating zone cards, which run under it.
	var zone_card_top_y := h - LANDSCAPE_ZONE_BOTTOM_MARGIN - zone_height - maxf(0.0, (LANDSCAPE_ZONE_CARD_SIDE_MAX - zone_height) * 0.5)
	var deck_y := minf(
		board.end.y - deck_side,
		minf(
			bottom_y - LANDSCAPE_DECK_TABLE_SIZE.y - LANDSCAPE_DECK_A_TABLE_OFFSET.y,
			zone_card_top_y - 1.0 - LANDSCAPE_DECK_TABLE_SIZE.y - LANDSCAPE_DECK_B_TABLE_OFFSET.y))
	var deck_a_origin := Vector2(edge, deck_y) + LANDSCAPE_DECK_A_TABLE_OFFSET
	# Aligned with the powers column's left edge, so both hug the Board with the same gap.
	var deck_b_origin := Vector2(panel_left, deck_y + LANDSCAPE_DECK_B_TABLE_OFFSET.y)
	var deck_a := Rect2(deck_a_origin, LANDSCAPE_DECK_TABLE_SIZE)
	var deck_b := Rect2(deck_b_origin, LANDSCAPE_DECK_TABLE_SIZE)
	# The Clearing Zone bar sits centred under the Board, beside the Reserve plate; its slots are
	# fitted to the bar's wooden hole (render() spreads the leftover width into the gaps).
	# It is centred on the Board and as wide as the Reserve plate (left) and the deck B column allow.
	# Reference: the bar runs from ~31% to ~98% of the width, under the Board and flush right.
	var zone_x := maxf(w * LANDSCAPE_ZONE_LEFT_RATIO, 7.0 + reserve_width + 8.0)
	var zone_width := maxf(100.0, w * 0.98 - zone_x)
	# The bar grows down to the safe screen edge (LANDSCAPE_ZONE_BOTTOM_MARGIN) and up to a small gap
	# under the Board frame; the cards are a little taller than the bar and float over its wood.
	var zone := Rect2(zone_x, h - LANDSCAPE_ZONE_BOTTOM_MARGIN - zone_height, zone_width, zone_height)
	var card_side := LANDSCAPE_ZONE_CARD_SIDE
	var zone_gap := 2.0
	# The end caps (vines) are drawn at the art's native scale; the slots go between them ("zone_miolo"),
	# and "zone_cards" is the miolo widened by a third of a cap per side: the most the first / last card may
	# overlap a cap (render() only uses that extra room when the cards do not fit the miolo).
	var zone_cap := LANDSCAPE_ZONE_CAP_SRC * zone_height / LANDSCAPE_ZONE_ART_HEIGHT
	var zone_miolo := Rect2(zone.position.x + zone_cap, zone.position.y, maxf(40.0, zone.size.x - zone_cap * 2.0), zone.size.y)
	var zone_row_width := zone_miolo.size.x + zone_cap * 2.0 / 3.0
	# The slot rect is as tall as the biggest floating card (render() grows the cards with the Board's).
	var zone_cards := Rect2(
		zone_miolo.get_center().x - zone_row_width * 0.5,
		zone.position.y + (zone.size.y - LANDSCAPE_ZONE_CARD_SIDE_MAX) * 0.5,
		zone_row_width,
		LANDSCAPE_ZONE_CARD_SIDE_MAX)
	# Hand-tuned in the editor at 1280x720 (640x360 logical): the clock plank is a 100x97 box drawn
	# at CLOCK_SCALE_LANDSCAPE from its top-left corner, and may poke above the viewport on purpose.
	# Stacked under the back arrow, inside the left column (ring ~38 px, plank ends before the frame).
	var clock := Rect2(18.0, 44.0, 100.0, 97.0)
	var clock_text := Rect2(52.0, 28.0, 36.0, 40.0)
	# The stars sit centred ON the frame's top rim (the bar's centre is ~12.5 px under the frame top).
	var plaque := Rect2(board.get_center().x - 40.0, board.position.y + 12.5 - 16.0, 80.0, 32.0)
	# The Reserve plate is the stone block in the bottom-left corner (9-sliced to its box).
	# It fills the free strip under deck A (full height from the deck table's bottom to the screen margin)
	# and is centred between the screen's left edge and the Clearing Zone bar (no other piece moves).
	var reserve_free_width := maxf(reserve_width, zone_x - 2.0 * 7.0)
	reserve = Rect2((zone_x - reserve_free_width) * 0.5, zone.position.y, reserve_free_width, zone.size.y)
	var back := Rect2(0.0, 0.0, 44.0, 44.0)
	# Help lives in the settings overlay (as in portrait): no top-bar button.
	var help := Rect2()
	var title := Rect2()
	var stopwatch := LANDSCAPE_STOPWATCH_RECT
	# Endless: the score plate takes the stars' place on the rim.
	var score := Rect2(plaque.position.x - 2.0, plaque.position.y + 2.0, plaque.size.x + 4.0, 28.0)
	# Speech bubbles live in the free column left of the frame (below the clock, above the left
	# deck): they may brush the frame's bar but never reach the Board's inner window.
	# The hero fills that column now, so the bubble sits over the (still empty) Clearing Zone bar instead:
	# it never covers the Board window, the hero or the icons (render() hides it once cards land there).
	var instruction := Rect2(zone.position.x, zone.position.y - 4.0, zone.size.x, zone.size.y + 8.0)
	var mascot := Rect2(0.0, board.position.y + 8.0, minf(148.0, board.position.x), maxf(80.0, board.size.y - 16.0))
	var frame_inner := Rect2(
		board.position + Vector2(LANDSCAPE_FRAME_HOLE.x, LANDSCAPE_FRAME_HOLE.y),
		board.size - Vector2(LANDSCAPE_FRAME_HOLE.x + LANDSCAPE_FRAME_HOLE.z, LANDSCAPE_FRAME_HOLE.y + LANDSCAPE_FRAME_HOLE.w))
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
		"zone_miolo": zone_miolo,
		"mascot_area": mascot,
		"instruction_area": instruction,
	}
	var interactive: Array[Rect2] = [back, gear, sound, deck_a, deck_b, reserve, zone_cards, board]
	interactive.append_array(power_buttons)
	var hero_width := LANDSCAPE_HERO_WIDTH
	var hero_height := hero_width / LANDSCAPE_HERO_ASPECT
	# Nothing of her may enter the Board window: the box ends at the window's left edge (the art's arm and
	# sword stop short of the box edge) and she leans on the frame's left post.
	var hero := Rect2(
		frame_inner.position.x + LANDSCAPE_HERO_FRAME_OVERLAP - hero_width,
		LANDSCAPE_HERO_TOP + maxf(0.0, h - 360.0) * 0.5,
		hero_width,
		hero_height)
	return {
		"orientation": "landscape",
		"hero_rect": hero,
		"viewport": size,
		"hud": Rect2(0.0, 0.0, w, maxf(header_height, maxf(logo.end.y, clock.position.y + clock.size.y * CLOCK_SCALE_LANDSCAPE))),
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
		"clock_font": 13,
		"clock_text_rect": clock_text,
		"clock_scale": CLOCK_SCALE_LANDSCAPE,
		"deck_card_scale": 1.15,
	}
