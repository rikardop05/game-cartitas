extends SceneTree

# Deterministic full-scene repro for HUD/container overflow in both canonical
# mobile viewports. Read-only: loads Level 6 with its fixed profile seed, then
# Endless round 1 (seeded by the round number under LevelLoader.deterministic),
# and verifies the save file is byte-identical before/after the run.
#
# Layout contract (see LevelLayout): positions respond to the expanded logical viewport.
# Painted frame interiors contain the fitted card grid; interactive regions remain disjoint,
# and the bottom zone wraps 4+3 in portrait while remaining one row in landscape.

const LEVEL_ID := "6"
const EPSILON := 0.01
# The Clearing Zone cards may sit slightly proud of the painted surface, but every slot
# remains within the bar's carved area (4+3 rows in portrait, one row in landscape).
const ZONE_FLOAT_OVERHANG := 6.0
# The landscape clock plank was tuned by hand (box 100x97 drawn at 0.8 from (51, -15)): its painted
# plank sits inside the screen but the transparent box may rise above it, so it is checked by
# _assert_clock_art instead of the generic containment audits. The Hud box also grows to hold the
# taller wordmark, which may overlap the board frame's top edge by a few pixels (art, not controls).
const CLOCK_TOP_BLEED := 16.0
const HEADER_ART_BLEED := 6.0
# Landscape's slim bottom band gives 27 design px slots (54 px on a 720p phone); >= 22 is the floor.
const ZONE_MIN_CARD_PX := 24.0
const COMMON_REQUIRED := ["Layout", "Hud", "BoardFrame", "DeckA", "DeckB", "Reserve", "ClearingZone", "Powers", "MascotArea", "BackButton", "PauseButton", "SoundButton", "ClockPill", "Stopwatch"]
# Help lives in the settings overlay in both orientations (no extra landscape control).
const LANDSCAPE_EXTRA := []
# Portrait: the Reserve is a drawer, so its footer tab is part of the HUD contract.
const PORTRAIT_EXTRA := ["ReserveTab"]
# Regions that must never overlap each other (MascotArea is a spacer; the mascot has its own checks).
const DISJOINT_REGIONS := ["Hud", "BoardFrame", "DeckA", "DeckB", "ClearingZone", "Reserve", "Powers"]
const BUBBLE_WAIT_MS := 3500
const THROWAWAY_SAVE := "user://repro_hud_bounds_save.json"
const VIEWS := [
	{"name": "landscape-640x360", "orientation": "landscape", "window": Vector2i(640, 360), "extra": LANDSCAPE_EXTRA, "endless": false},
	{"name": "portrait-360x640", "orientation": "portrait", "window": Vector2i(360, 640), "extra": PORTRAIT_EXTRA, "endless": false},
	{"name": "portrait-360x780", "orientation": "portrait", "window": Vector2i(360, 780), "extra": PORTRAIT_EXTRA, "endless": false},
	{"name": "portrait-360x800", "orientation": "portrait", "window": Vector2i(360, 800), "extra": PORTRAIT_EXTRA, "endless": false},
	{"name": "portrait-360x640-reserve-open", "orientation": "portrait", "window": Vector2i(360, 640), "extra": PORTRAIT_EXTRA, "endless": false, "reserve": "open"},
	{"name": "portrait-360x800-reserve-open", "orientation": "portrait", "window": Vector2i(360, 800), "extra": PORTRAIT_EXTRA, "endless": false, "reserve": "open"},
	{"name": "portrait-480x640", "orientation": "portrait", "window": Vector2i(480, 640), "extra": PORTRAIT_EXTRA, "endless": false},
	{"name": "landscape-780x360", "orientation": "landscape", "window": Vector2i(780, 360), "extra": LANDSCAPE_EXTRA, "endless": false},
	{"name": "landscape-720x360", "orientation": "landscape", "window": Vector2i(720, 360), "extra": LANDSCAPE_EXTRA, "endless": false},
	{"name": "landscape-740x360", "orientation": "landscape", "window": Vector2i(740, 360), "extra": LANDSCAPE_EXTRA, "endless": false},
	{"name": "landscape-840x360", "orientation": "landscape", "window": Vector2i(840, 360), "extra": LANDSCAPE_EXTRA, "endless": false},
	{"name": "landscape-640x480", "orientation": "landscape", "window": Vector2i(640, 480), "extra": LANDSCAPE_EXTRA, "endless": false},
	{"name": "endless-landscape-640x360", "orientation": "landscape", "window": Vector2i(640, 360), "extra": LANDSCAPE_EXTRA, "endless": true},
	{"name": "endless-portrait-360x640", "orientation": "portrait", "window": Vector2i(360, 640), "extra": PORTRAIT_EXTRA, "endless": true},
]

# Hero Card reveal overlay (final state): every visible control inside the Design Size and
# every button a valid touch target. A fixture card keeps this independent of the shipped data.
const REVEAL_VIEWS := [
	{"name": "reveal-landscape-640x360", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"name": "reveal-portrait-360x640", "orientation": "portrait", "window": Vector2i(360, 640)},
]
const REVEAL_CARD := {"id": "l01_cat", "hero": "cat", "art": "card_l01_cat"}
const MIN_TOUCH_PX := 44.0
const REVEAL_SKIP_ROOTS := ["RevealRays", "RevealSparks", "RevealGlow"]

# Hero Card Collection (grid, then the enlarged card): headers/buttons/page arrows/slots inside the
# viewport (the grid scrolls vertically on small screens) and every touch target at least
# MIN_TOUCH_PX. The 30 Hero Cards are paged in 15 slots per page (5x3 / 3x5); both pages are checked.
const COLLECTION_VIEWS := [
	{"name": "collection-landscape-640x360", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"name": "collection-portrait-360x640", "orientation": "portrait", "window": Vector2i(360, 640)},
]
const COLLECTION_SLOT_COUNT := 15   # per page

var _failures: Array[String] = []
var _failure_keys := {}
var _save_before: Dictionary
var _view_name := ""

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	_save_before = _snapshot_save()
	var game = root.get_node_or_null("Game")
	if game == null:
		_fail("infrastructure", "Game autoload missing")
		_finish()
		return
	var sound_before: bool = bool(game.settings.get("sound", true))
	var save_path_before: String = game.save_path
	# The HUD contract includes enabled power buttons. The player's real inventory may have
	# run out of one power, so use the fresh-player stock in memory for every view.
	var inventory_before: Dictionary = game.progress.inventory.duplicate(true)
	game.progress.inventory = ProgressManager.DEFAULT_INVENTORY.duplicate(true)
	# Powers and the sound toggle persist through Game.save_path: keep them off the real save.
	game.save_path = THROWAWAY_SAVE
	for view in VIEWS:
		await _run_view(game, view)
	for view in REVEAL_VIEWS:
		await _run_reveal_view(game, view)
	for view in COLLECTION_VIEWS:
		await _run_collection_view(game, view)
	game.settings["sound"] = sound_before
	game.progress.inventory = inventory_before
	game.save_path = save_path_before
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	_finish()

func _run_view(game, view: Dictionary) -> void:
	_view_name = str(view["name"])
	var required: Array = COMMON_REQUIRED + view["extra"]
	var landscape: bool = view["orientation"] == "landscape"
	# Do not call Game.set_orientation(): it persists settings to the user save.
	game.settings["orientation"] = view["orientation"]
	game.apply_orientation()
	root.size = view["window"]
	for i in 3:
		await process_frame

	var endless: bool = view["endless"]
	if endless:
		game.start_endless()
	else:
		game.endless_run = null
		game.current_level_id = LEVEL_ID
		change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_for_level_scene()
	if scene == null:
		_fail("infrastructure", "LevelScreen did not become ready")
		return

	await _await_deal(scene)
	# Portrait: the Reserve drawer is collapsed unless the view asks for it open.
	var drawer := not landscape
	var reserve_open: bool = drawer and str(view.get("reserve", "closed")) == "open"
	if reserve_open:
		scene.call("_set_reserve_open", true, false)
		for i in 4:
			await process_frame
	var nodes := _required_nodes(scene, required)
	if nodes.size() != required.size():
		return
	var stable_frames := await _wait_for_stable_layout(scene, required)
	if stable_frames < 3:
		_fail("infrastructure", "HUD layout did not stabilize")

	var viewport_bounds := Rect2(Vector2.ZERO, scene.get_viewport_rect().size)
	var controller = scene.get("controller")
	var board := scene.find_child("Board", true, false) as Control
	var board_frame := nodes["BoardFrame"] as Control
	if endless:
		_verify_endless_round(game, scene, controller, board)
	else:
		_verify_deterministic_seed(controller, board, scene.get("last_envelope"), 0 if landscape else 1)

	print("HUD BOUNDS REPRO view=%s level=%s viewport=%s stable_frames=%d" % [
		_view_name, "endless-1" if endless else LEVEL_ID, str(viewport_bounds), stable_frames,
	])

	# Exact hierarchy contracts: every piece sits inside the Layout, the Board inside its window.
	for node_name in required:
		if node_name == "ClockPill":
			_assert_clock_art(nodes[node_name], nodes["Layout"].get_global_rect())
		elif node_name == "Reserve" and drawer and not reserve_open:
			continue  # slid out of sight below the footer tab
		elif node_name != "Layout":
			_assert_inside(nodes[node_name], nodes["Layout"].get_global_rect(), "container:%s-in-Layout" % node_name)
	_assert_inside(board, nodes["BoardFrame"].get_global_rect(), "container:Board-in-BoardFrame")
	var shade := board_frame.find_child("BoardShade", true, false) as Control
	var inner_local: Rect2 = board_frame.get_meta("inner_rect", Rect2())
	var inner_global := Rect2(board_frame.global_position + inner_local.position, inner_local.size)
	var border_safe := board_frame.get_global_rect().grow(-12.0)
	if shade == null:
		_fail("board-inner", "BoardShade missing")
	else:
		# (Both orientations use the HQ frame.) The shade is intentionally tucked underneath the painted frame bevel;
		# the board art is drawn over it. The cards remain constrained to inner_global.
		var shade_safe := Rect2(
			board_frame.global_position + Vector2(7.0, 7.0),
			Vector2(maxf(0.0, board_frame.size.x - 14.0), maxf(0.0, board_frame.size.y - 14.0)))
		_assert_inside(shade, shade_safe, "board-inner:shade-under-frame")
		# And it fills the painted hole at every landscape aspect (no unshaded strip at the rim).
		# (Hole = BoardFrameArt's measured inset, tucked 0.5 px under the bars.)
		var land_hole := Rect2(
			board_frame.global_position + Vector2(BoardFrameArt.HOLE_LEFT - 0.5, BoardFrameArt.HOLE_TOP - 0.5),
			board_frame.size - Vector2(
				BoardFrameArt.HOLE_LEFT + BoardFrameArt.HOLE_RIGHT - 1.0,
				BoardFrameArt.HOLE_TOP + BoardFrameArt.HOLE_BOTTOM - 1.0))
		var shade_rect := shade.get_global_rect()
		_check(absf(shade_rect.position.x - land_hole.position.x) <= 1.0
			and absf(shade_rect.position.y - land_hole.position.y) <= 1.0
			and absf(shade_rect.end.x - land_hole.end.x) <= 1.0
			and absf(shade_rect.end.y - land_hole.end.y) <= 1.0, "board-shade",
			"shade %s does not fill the painted hole %s" % [str(shade_rect), str(land_hole)])
	_assert_inside(board, shade.get_global_rect().grow(-2.0), "board-inner:cards-gap-from-rim")
	_assert_inside(board, inner_global, "board-inner:cards-viewport-in-painted-hole")
	for card_node in board.get_children():
		if card_node is Control and (card_node as Control).is_visible_in_tree():
			_assert_inside(card_node as Control, inner_global, "board-inner:card-face-in-painted-hole")
	_assert_regions_disjoint(nodes, landscape)
	if drawer:
		_assert_reserve_drawer(scene, nodes, viewport_bounds, reserve_open)
	_assert_top_bar(nodes, landscape, endless)
	_assert_sound_toggle(game, scene, nodes["SoundButton"])

	# Every visible Control under the HUD must stay inside the viewport. This is
	# the user-visible bottom-clipping invariant, independent of parent layout.
	_audit_viewport_descendants(nodes["Layout"], viewport_bounds, scene)
	_audit_clip_ancestors(nodes["Layout"], scene)

	# Relevant visual groups must also contain their own descendants.
	for owner_name in ["BoardFrame", "DeckA", "DeckB", "Reserve", "ClearingZone", "Powers", "Hud"]:
		if owner_name == "Reserve" and drawer and not reserve_open:
			continue
		var owner: Control = nodes[owner_name]
		var bounds := owner.get_global_rect()
		if owner_name == "ClearingZone":
			bounds = bounds.grow(ZONE_FLOAT_OVERHANG)
		_audit_subtree_against(owner, bounds, "visual-vs-%s" % owner_name, scene, false)

	if scene.find_child("InstructionOverlay", true, false) != null:
		_fail("instruction", "the instruction strip over the cards (InstructionOverlay) is back")
	_assert_blocked_cards_dimmed(scene, controller)

	var zone := scene.get("zone_container") as Control
	_assert_zone_rows(zone, scene, landscape)
	_assert_action_button(scene.get("deck_a_btn") as Button, "deck_a_btn", viewport_bounds, nodes["Layout"], scene)
	_assert_action_button(scene.get("deck_b_btn") as Button, "deck_b_btn", viewport_bounds, nodes["Layout"], scene)
	var power_buttons: Dictionary = scene.get("power_buttons")
	for power_name in PowerManager.POWERS:
		_assert_action_button(power_buttons.get(power_name) as Button, "power:%s" % power_name, viewport_bounds, nodes["Layout"], scene)
	await _assert_instruction_bubble(scene, nodes, viewport_bounds, landscape)

func _run_reveal_view(game, view: Dictionary) -> void:
	_view_name = str(view["name"])
	game.settings["orientation"] = view["orientation"]
	game.apply_orientation()
	root.size = view["window"]
	for i in 3:
		await process_frame
	game.endless_run = null
	game.current_level_id = LEVEL_ID
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_for_level_scene()
	if scene == null:
		_fail("infrastructure", "LevelScreen did not become ready (reveal view)")
		return
	await _await_deal(scene)
	var reveal = scene._show_hero_card_reveal(REVEAL_CARD.duplicate())
	reveal.skip()
	for i in 3:
		await process_frame
	var bounds := Rect2(Vector2.ZERO, scene.get_viewport_rect().size)
	_check(reveal.finished, "reveal", "skip did not reach the final state")
	var controls: Array[Control] = []
	_collect_reveal_controls(reveal, controls)
	for control in controls:
		var rect := control.get_global_rect()
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		if _max_overflow(_overflow(rect, bounds)) > EPSILON:
			_fail("reveal-viewport", "path=%s rect=%s viewport=%s" % [str(reveal.get_path_to(control)), str(rect), str(bounds)])
	for button_name in ["RevealContinue", "RevealCollection"]:
		var btn := reveal.find_child(button_name, true, false) as Button
		if btn == null:
			_fail("reveal-button", "%s missing" % button_name)
			continue
		var rect := btn.get_global_rect()
		_check(rect.size.y >= MIN_TOUCH_PX - EPSILON and rect.size.x >= MIN_TOUCH_PX, "reveal-touch", "%s too small: %s" % [button_name, str(rect.size)])
		_check(btn.mouse_filter == Control.MOUSE_FILTER_STOP and not btn.disabled, "reveal-button", "%s is not tappable" % button_name)
		_check(not btn.get_signal_connection_list(&"pressed").is_empty(), "reveal-button", "%s has no pressed connection" % button_name)
	var continue_rect := (reveal.find_child("RevealContinue", true, false) as Control).get_global_rect()
	var collection_rect := (reveal.find_child("RevealCollection", true, false) as Control).get_global_rect()
	_check(not continue_rect.intersects(collection_rect), "reveal-buttons", "buttons overlap")
	reveal.queue_free()
	await process_frame

func _run_collection_view(game, view: Dictionary) -> void:
	_view_name = str(view["name"])
	var progress_before = game.progress
	var p := ProgressManager.new()
	for l in range(1, 7):
		var id := str(l)
		p.record_victory(id, 2 if l == 4 else 3, [])
		if l != 4:
			p.grant_hero_card(id, 3, LevelLoader.hero_card_for_level(id))
	p.mark_seen("l02_wolf_ranger")
	game.progress = p
	game.settings["orientation"] = view["orientation"]
	game.apply_orientation()
	root.size = view["window"]
	for i in 3:
		await process_frame
	game.endless_run = null
	game.open_collection("l05_owl", "menu")
	var screen = null
	for i in 240:
		await process_frame
		if current_scene != null and current_scene.name == "CollectionScreen" and current_scene.find_child("CollectionGrid", true, false) != null:
			screen = current_scene
			break
	if screen == null:
		_fail("infrastructure", "CollectionScreen did not become ready")
		game.progress = progress_before
		return
	for i in 14:
		await process_frame
	var bounds := Rect2(Vector2.ZERO, screen.get_viewport_rect().size)
	print("HUD BOUNDS REPRO view=%s collection viewport=%s" % [_view_name, str(bounds)])
	var scroll := screen.find_child("CollectionScroll", true, false) as ScrollContainer
	var scrollable := false
	if scroll != null:
		var bar := scroll.get_v_scroll_bar()
		scrollable = bar.max_value > bar.page + 1.0
	for header_name in ["CollectionHeader", "BackButton", "CollectionCount"]:
		var header := screen.find_child(header_name, true, false) as Control
		if header == null:
			_fail("collection", "%s missing" % header_name)
			continue
		_assert_inside(header, bounds, "collection-viewport:%s" % header_name)
	var back := screen.find_child("BackButton", true, false) as Control
	if back != null:
		_check(back.size.x >= MIN_TOUCH_PX - EPSILON and back.size.y >= MIN_TOUCH_PX - EPSILON, "collection-touch", "BackButton too small: %s" % str(back.size))
	for nav_name in ["PagePrevButton", "PageNextButton"]:
		var nav := screen.find_child(nav_name, true, false) as Button
		if nav == null:
			_fail("collection", "%s missing" % nav_name)
			continue
		_assert_inside(nav, bounds, "collection-viewport:%s" % nav_name)
		_check(nav.size.x >= MIN_TOUCH_PX - EPSILON and nav.size.y >= MIN_TOUCH_PX - EPSILON,
			"collection-touch", "%s too small: %s" % [nav_name, str(nav.size)])
	var page_indicator := screen.find_child("PageIndicator", true, false) as Control
	if page_indicator != null:
		_assert_inside(page_indicator, bounds, "collection-viewport:PageIndicator")
	var slots: Array[Control] = []
	_collect_by_prefix(screen, "Slot_", slots)
	_check(slots.size() == COLLECTION_SLOT_COUNT, "collection", "expected %d slots, found %d" % [COLLECTION_SLOT_COUNT, slots.size()])
	for slot in slots:
		var rect := slot.get_global_rect()
		_check(rect.size.x >= MIN_TOUCH_PX - EPSILON and rect.size.y >= MIN_TOUCH_PX - EPSILON, "collection-touch", "%s too small: %s" % [slot.name, str(rect.size)])
		var overflow := _overflow(rect, bounds)
		if float(overflow["left"]) > EPSILON or float(overflow["right"]) > EPSILON:
			_fail("collection-viewport", "%s rect=%s viewport=%s" % [slot.name, str(rect), str(bounds)])
		if not scrollable and _max_overflow(overflow) > EPSILON:
			_fail("collection-viewport", "%s rect=%s viewport=%s (grid does not scroll)" % [slot.name, str(rect), str(bounds)])
	# Page 2: same 15-slot contract, then back to page 1 for the detail check.
	var next_page := screen.find_child("PageNextButton", true, false) as Button
	if next_page != null and not next_page.disabled:
		next_page.pressed.emit()
		for i in 4:
			await process_frame
		var page2_slots: Array[Control] = []
		_collect_by_prefix(screen, "Slot_", page2_slots)
		_check(page2_slots.size() == COLLECTION_SLOT_COUNT, "collection", "page 2 expected %d slots, found %d" % [COLLECTION_SLOT_COUNT, page2_slots.size()])
		_check(screen.find_child("Slot_l16_owl", true, false) != null, "collection", "page 2 should show l16_owl")
		for slot in page2_slots:
			var p2_rect := slot.get_global_rect()
			_check(p2_rect.size.x >= MIN_TOUCH_PX - EPSILON and p2_rect.size.y >= MIN_TOUCH_PX - EPSILON,
				"collection-touch", "%s too small: %s" % [slot.name, str(p2_rect.size)])
			var p2_overflow := _overflow(p2_rect, bounds)
			if float(p2_overflow["left"]) > EPSILON or float(p2_overflow["right"]) > EPSILON:
				_fail("collection-viewport", "%s rect=%s viewport=%s" % [slot.name, str(p2_rect), str(bounds)])
			if not scrollable and _max_overflow(p2_overflow) > EPSILON:
				_fail("collection-viewport", "%s rect=%s viewport=%s (grid does not scroll)" % [slot.name, str(p2_rect), str(bounds)])
		var prev_page := screen.find_child("PagePrevButton", true, false) as Button
		if prev_page != null and not prev_page.disabled:
			prev_page.pressed.emit()
			for i in 4:
				await process_frame
	# Everything else visible must sit inside the viewport horizontally (vertical only outside the scroll).
	var controls: Array[Control] = []
	_collect_reveal_controls(screen, controls)
	for control in controls:
		var crect := control.get_global_rect()
		if crect.size.x <= 0.0 or crect.size.y <= 0.0 or str(control.name) == "NewBadge" or (scroll != null and scroll.is_ancestor_of(control) and str(control.name) != "CollectionScroll"):
			continue
		if _max_overflow(_overflow(crect, bounds)) > EPSILON:
			_fail("collection-viewport", "path=%s rect=%s viewport=%s" % [str(screen.get_path_to(control)), str(crect), str(bounds)])
	# Enlarged card.
	var earned := screen.find_child("Slot_l01_cat", true, false) as BaseButton
	if earned == null:
		_fail("collection", "Slot_l01_cat missing")
	else:
		earned.pressed.emit()
		for i in 6:
			await process_frame
		var detail := screen.find_child("CardDetail", true, false) as Control
		if detail == null:
			_fail("collection-detail", "CardDetail did not open")
		else:
			for detail_name in ["DetailCard", "DetailName", "DetailLore", "DetailClose"]:
				var node := detail.find_child(detail_name, true, false) as Control
				if node == null:
					_fail("collection-detail", "%s missing" % detail_name)
					continue
				_assert_inside(node, bounds, "collection-detail-viewport:%s" % detail_name)
			var close := detail.find_child("DetailClose", true, false) as Control
			if close != null:
				_check(close.size.x >= MIN_TOUCH_PX - EPSILON and close.size.y >= MIN_TOUCH_PX - EPSILON, "collection-touch", "DetailClose too small: %s" % str(close.size))
	game.progress = progress_before

func _collect_by_prefix(node: Node, prefix: String, out: Array[Control]) -> void:
	for child in node.get_children():
		if child is Control and str(child.name).begins_with(prefix):
			out.append(child)
		_collect_by_prefix(child, prefix, out)

func _collect_reveal_controls(node: Node, out: Array[Control]) -> void:
	for child in node.get_children():
		if REVEAL_SKIP_ROOTS.has(str(child.name)):
			continue
		if child is Control and (child as Control).is_visible_in_tree():
			out.append(child)
		_collect_reveal_controls(child, out)

# Header controls and timer must remain visible at the expanded viewport size; the portrait
# brand/plaque stack and the landscape top row are checked without hard-coded design positions.
func _assert_top_bar(nodes: Dictionary, landscape: bool, endless: bool) -> void:
	var hud: Rect2 = nodes["Hud"].get_global_rect()
	var clock := nodes["ClockPill"] as Control
	var clock_rect := clock.get_global_rect()
	var stopwatch := nodes["Stopwatch"] as Control
	var stopwatch_rect := stopwatch.get_global_rect()
	# The time text is centred on the free wood of the plank (right of the stopwatch badge, inside
	# the painted rim) and vertically on the plank, for the widest and narrowest readings.
	var plank_text: Label = null
	for child in clock.get_children():
		if child is Label:
			plank_text = child
	_check(plank_text != null, "clock-text", "the plank carries a time label")
	if plank_text != null and not landscape:
		var rim := clock_rect.size.x * 0.045
		var wood_center_x := (stopwatch_rect.end.x + clock_rect.end.x - rim) * 0.5
		var text_center := plank_text.get_global_rect().get_center()
		_check(absf(text_center.x - wood_center_x) <= 1.0, "clock-text",
			"time text centre x %.1f is on the free wood centre %.1f" % [text_center.x, wood_center_x])
		_check(absf(text_center.y - clock_rect.get_center().y) <= 1.0, "clock-text",
			"time text centre y %.1f is on the plank centre %.1f" % [text_center.y, clock_rect.get_center().y])
		var font := plank_text.get_theme_font("font")
		var font_size := plank_text.get_theme_font_size("font_size")
		for sample in ["00:00", "12:34", "88:88", "0:05"]:
			var width := font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			_check(width <= plank_text.size.x, "clock-text", "'%s' (%.1f px) fits the time label (%.1f px)" % [sample, width, plank_text.size.x])
	_assert_inside(nodes["BackButton"], hud, "header:back-in-Hud")
	_check(not nodes.has("HelpButton"), "help", "no top-bar Help button in either orientation (it is in settings)")
	_assert_inside(nodes["PauseButton"], hud, "header:settings-in-Hud")
	_assert_inside(nodes["SoundButton"], hud, "header:sound-in-Hud")
	var logo := nodes["Hud"].find_child("Logo", true, false) as TextureRect
	_check(logo != null, "logo", "Claw & Crown wordmark exists in both orientations")
	if logo != null:
		_assert_inside(logo, hud, "header:logo-in-Hud")
		_check(logo.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
			"logo", "wordmark preserves its painted aspect")
	var gear := nodes["PauseButton"] as Control
	var sound := nodes["SoundButton"] as Control
	_check(gear.size.is_equal_approx(sound.size), "gear", "gear and sound controls have matching touch areas")
	var gear_icon := gear.get_node_or_null("Icon") as TextureRect
	_check(gear_icon != null and gear_icon.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		"gear", "gear uses linear filtering with mipmaps")
	if landscape:
		_assert_inside(stopwatch, hud, "stopwatch:landscape-icon-in-Hud")
	else:
		_check(stopwatch_rect.position.x >= clock_rect.position.x and stopwatch_rect.end.x <= clock_rect.end.x,
			"stopwatch", "portrait timer icon remains inside its responsive plank")
	var time_label := clock.get_child(0) as Label
	_check(time_label != null, "clock", "timer text exists")
	if time_label != null:
		_check(time_label.get_global_rect().position.x >= stopwatch_rect.end.x - EPSILON,
			"clock", "time text clears the stopwatch icon")
	var plaque: Control = nodes["Hud"].find_child("StarsPill", true, false)
	if plaque == null:
		plaque = nodes["Hud"].find_child("ScorePill", true, false) as Control
	_check(plaque != null, "plaque", "campaign stars or Endless score plate exists")
	if plaque != null and not endless:
		_check(plaque.size.is_equal_approx(Vector2(80, 32) if landscape else Vector2(80, 27)), "plaque", "star plaque keeps the painted ratio")
	# Touch controls in the header are separate even where the artwork is intentionally layered.
	var controls: Array[Control] = [nodes["BackButton"], gear, sound]
	if landscape:
		controls.append(clock)
	else:
		# Portrait: one header strip (back | clock | logo | music | menu), touch targets >= 44 px.
		for control in controls:
			_check(control.size.x >= MIN_TOUCH_PX - 2.0 and control.size.y >= MIN_TOUCH_PX - 2.0,
				"header-touch", "%s %s is below the touch size" % [control.name, str(control.size)])
		# The stars plaque straddles the Board frame's top rim (centred on it, half outside).
		var frame: Rect2 = nodes["BoardFrame"].get_global_rect()
		if plaque != null:
			_check(plaque.get_global_rect().position.y < frame.position.y and plaque.get_global_rect().end.y > frame.position.y,
				"plaque", "the plaque is not mounted over the Board frame's top edge")
	for i in controls.size():
		for j in range(i + 1, controls.size()):
			_check(not controls[i].get_global_rect().intersects(controls[j].get_global_rect()),
				"header-overlap", "%s and %s are separate touch targets" % [controls[i].name, controls[j].name])

# The sound toggle flips Game.sound_enabled() and its icon, and no sound is made while it is off.
func _assert_sound_toggle(game, scene, button: Button) -> void:
	if button.get_signal_connection_list(&"pressed").is_empty():
		_fail("sound", "SoundButton has no pressed connection")
		return
	var icon := button.get_node_or_null("Icon") as TextureRect
	if icon == null:
		_fail("sound", "SoundButton has no Icon")
		return
	var was_on: bool = game.sound_enabled()
	var texture_before := icon.texture
	button.pressed.emit()
	if game.sound_enabled() == was_on:
		_fail("sound", "pressing the toggle did not change Game.sound_enabled()")
	if icon.texture == texture_before:
		_fail("sound", "the icon did not change with the toggle")
	# The view starts with the sound as it found it.
	game.set_sound(was_on)
	icon.texture = scene.call("_sound_texture")

# The main layout regions are laid side by side or stacked: no two may share any area. In
# portrait the Hud is the whole screen by design (it holds the footer), so it is not a region
# to compare against the pieces it draws; the top-row/footer checks cover those instead.
func _assert_regions_disjoint(nodes: Dictionary, landscape: bool) -> void:
	var regions: Array = DISJOINT_REGIONS.duplicate()
	# Landscape has no header strip any more: the Hud overlay carries badges on the frame's corners
	# and rim by design, so (as in portrait) the individual pieces are checked instead.
	regions.erase("Hud")
	if not landscape:
		# The open drawer overlays the Clearing Zone on purpose; only its tab is a fixed region.
		regions.erase("Reserve")
		# Collapsed, the peek strip is a fixed region (open, it rides up over the zone on purpose).
		if nodes.has("ReserveTab") and (nodes["ReserveTab"] as Control).size.y >= 20.0:
			regions.append("ReserveTab")
	for i in regions.size():
		for j in range(i + 1, regions.size()):
			var a: Rect2 = nodes[regions[i]].get_global_rect()
			var b: Rect2 = nodes[regions[j]].get_global_rect()
			if regions[i] == "Hud":
				a.size.y -= HEADER_ART_BLEED
			elif regions[j] == "Hud":
				b.size.y -= HEADER_ART_BLEED
			if a.grow(-EPSILON).intersects(b.grow(-EPSILON)):
				_fail("overlap", "%s %s overlaps %s %s" % [regions[i], str(a), regions[j], str(b)])

# Portrait Reserve drawer: the collapsed tab is a thin, wide, in-viewport touch target showing the
# card count; the box is hidden when collapsed and, when open, rises from the tab over the zone.
func _assert_reserve_drawer(scene, nodes: Dictionary, viewport_bounds: Rect2, open: bool) -> void:
	var tab := nodes["ReserveTab"] as Control
	var panel := nodes["Reserve"] as Control
	var rect := tab.get_global_rect()
	var box := panel.get_global_rect()
	_assert_inside(tab, viewport_bounds, "reserve-tab:in-viewport")
	_check(tab.is_visible_in_tree() and panel.is_visible_in_tree(), "reserve-tab", "the Reserve plate is not visible")
	var count := tab.find_child("ReserveTabCount", true, false) as Label
	_check(count != null and count.text == "x%d" % scene.controller.reserve.size(), "reserve-tab", "tab count does not match the Reserve")
	# The plate keeps its painted aspect (never stretched) and is centred on the screen.
	_check(absf(box.size.x / box.size.y - LevelLayout.RESERVE_ART_ASPECT) < 0.05, "reserve-aspect", "plate %s is stretched (aspect %.2f)" % [str(box.size), box.size.x / box.size.y])
	_check(absf(box.get_center().x - viewport_bounds.get_center().x) < 1.0, "reserve-aspect", "plate is not centred")
	if open:
		_check(box.end.y <= viewport_bounds.end.y + EPSILON, "reserve-drawer", "open drawer %s leaves the viewport" % str(box))
		_check(rect.size.y >= 8.0 and rect.size.x >= MIN_TOUCH_PX, "reserve-tab", "open grab strip %s too small" % str(rect.size))
	else:
		# Closed: the top >= 20% of the plate peeks above the bottom edge, and that strip is a
		# comfortable touch target (>= 44 wide, >= 20 high).
		var visible_height := viewport_bounds.end.y - box.position.y
		_check(visible_height >= box.size.y * 0.2 - EPSILON, "reserve-peek", "only %.1f px of the %.1f px plate peek" % [visible_height, box.size.y])
		_check(rect.size.x >= MIN_TOUCH_PX and rect.size.y >= 20.0, "reserve-tab", "peek target %s is too small" % str(rect.size))
		_check(rect.end.y <= viewport_bounds.end.y + EPSILON, "reserve-tab", "peek target leaves the viewport")

# Blocked cards are dimmed (shader material) and darker the deeper they sit; available
# cards are untouched. Depth comes from the screen itself, the brightness from its table.
func _assert_blocked_cards_dimmed(scene, controller) -> void:
	var board := scene.find_child("Board", true, false) as Control
	if board == null or controller == null:
		return
	var depths: Dictionary = scene.call("_blocked_depths")
	var cards: Array = []
	for card in controller.board.cards:
		if not card.is_removed() and card.location == Card.Location.BOARD:
			cards.append(card)
	cards.sort_custom(func(a, b): return a.layer < b.layer)
	if cards.size() != board.get_child_count():
		_fail("dim", "board has %d nodes for %d cards" % [board.get_child_count(), cards.size()])
		return
	var brightness_by_depth := {}
	var blocked := 0
	for i in cards.size():
		var node := board.get_child(i) as Button
		var face := node.get_child(0) as Control
		var depth: int = int(depths.get(cards[i].id, 0))
		var available: bool = cards[i].state == Card.State.AVAILABLE
		if available != (depth == 0):
			_fail("dim", "card %s available=%s but depth=%d" % [cards[i].id, str(available), depth])
		if depth == 0:
			if face.material != null or node.disabled:
				_fail("dim", "available card %s is dimmed or disabled" % cards[i].id)
			continue
		blocked += 1
		if not node.disabled:
			_fail("dim", "blocked card %s is clickable" % cards[i].id)
		var material := face.material as ShaderMaterial
		if material == null:
			_fail("dim", "blocked card %s (depth %d) has no dim material" % [cards[i].id, depth])
			continue
		brightness_by_depth[depth] = float(material.get_shader_parameter("brightness"))
	var previous := 1.0
	var depth_keys: Array = brightness_by_depth.keys()
	depth_keys.sort()
	for depth in depth_keys:
		var brightness: float = brightness_by_depth[depth]
		if brightness >= previous or brightness > 0.5:
			_fail("dim", "depth %d brightness %.2f is not darker than the shallower depths (%.2f)" % [depth, brightness, previous])
		previous = brightness
	print("  dim check: %d blocked card(s), brightness by depth %s" % [blocked, str(brightness_by_depth)])

# Instruction line at level/round start: the Hero's bubble must show up, stay inside the
# viewport and keep clear of the cards, header elements,
# powers, decks, Reserve and Clearing Zone.
func _assert_instruction_bubble(scene, nodes: Dictionary, viewport_bounds: Rect2, landscape: bool) -> void:
	var mascot = scene.get("mascot")
	if mascot == null:
		_fail("mascot", "the Hero is missing")
		return
	var bubble := Rect2()
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < BUBBLE_WAIT_MS:
		await process_frame
		var rect := Rect2()
		if mascot != null:
			rect = mascot.bubble_global_rect()
		if rect.has_area() and rect.size.y > 14.0:
			bubble = rect
			await process_frame
			break
	if not bubble.has_area():
		_fail("bubble", "the instruction bubble never appeared")
		return
	var inner := viewport_bounds.grow(-2.0)
	if _max_overflow(_overflow(bubble, inner)) > EPSILON:
		_fail("bubble-viewport", "bubble=%s viewport=%s" % [str(bubble), str(viewport_bounds)])
	# Landscape: the bubble sits in the open header band and clears each actual HUD element.
	# Portrait: the Hud is the whole screen, so the bubble must stay in the sky band above
	# the panels and cards (clear of the powers, the board, the zone, the decks, the Reserve).
	var avoid := {}
	if landscape:
		for region in ["ClockPill", "BackButton", "PauseButton", "SoundButton", "Powers", "Reserve"]:
			avoid[region] = nodes[region].get_global_rect()
		var hud := nodes["Hud"] as Control
		var plaque: Control = hud.find_child("StarsPill", true, false)
		if plaque == null:
			plaque = hud.find_child("ScorePill", true, false) as Control
		if plaque != null:
			avoid["Plaque"] = plaque.get_global_rect()
		var logo := hud.find_child("Logo", true, false) as Control
		if logo != null:
			avoid["Logo"] = logo.get_global_rect()
		# The corner plate may rest on the frame's top rim (the window's empty padding); what it must
		# never touch is a card of the Board.
		for node in (scene.get("_board_nodes") as Dictionary).values():
			var card := node as Control
			if card != null and is_instance_valid(card) and card.is_visible_in_tree():
				avoid["Card %s" % card.name] = card.get_global_rect().grow(-1.5)
	else:
		# Portrait: the bubble sits over the (empty) Clearing Zone bar; it must clear everything else,
		# including the wordmark, the header icons and the Board.
		for region in ["Powers", "Reserve", "ClockPill", "BackButton", "PauseButton", "SoundButton"]:
			avoid[region] = nodes[region].get_global_rect()
		var hud_p := nodes["Hud"] as Control
		var logo_p := hud_p.find_child("Logo", true, false) as Control
		if logo_p != null:
			avoid["Logo"] = logo_p.get_global_rect()
		var board_p: Control = scene.get("board_container")
		if board_p != null:
			avoid["Board"] = board_p.get_global_rect()
	avoid["deck_a"] = (scene.get("deck_a_btn") as Control).get_global_rect()
	avoid["deck_b"] = (scene.get("deck_b_btn") as Control).get_global_rect()
	for key in avoid:
		if bubble.intersects(avoid[key]):
			_fail("bubble-overlap", "bubble %s overlaps %s %s" % [str(bubble), key, str(avoid[key])])
	# The large hero intentionally overlaps the board/HUD and is behind the foreground
	# panels; only the bubble must stay readable and inside the viewport.

func _wait_for_level_scene():
	for i in 60:
		await process_frame
		var scene = current_scene
		if scene == null or scene.name != "LevelScreen":
			continue
		var controller = scene.get("controller")
		var layout := scene.find_child("Layout", true, false) as Control
		var frame := scene.find_child("BoardFrame", true, false) as Control
		if controller != null and layout != null and frame != null and frame.size.x > 0.0:
			return scene
	return null

func _wait_for_stable_layout(scene, required: Array) -> int:
	var previous := ""
	var consecutive := 0
	for i in 60:
		await process_frame
		var current := _layout_signature(scene, required)
		if current == previous and current != "":
			consecutive += 1
		else:
			consecutive = 0
			previous = current
		if consecutive >= 3:
			return consecutive
	return consecutive

func _layout_signature(scene, required: Array) -> String:
	var parts: Array[String] = []
	for node_name in required:
		var node := scene.find_child(node_name, true, false) as Control
		if node == null:
			return ""
		var rect := node.get_global_rect()
		parts.append("%s:%.3f,%.3f,%.3f,%.3f" % [node_name, rect.position.x, rect.position.y, rect.size.x, rect.size.y])
	return "|".join(parts)

func _required_nodes(scene, required: Array) -> Dictionary:
	var out := {}
	for node_name in required:
		var node := scene.find_child(node_name, true, false) as Control
		if node == null:
			_fail("infrastructure", "required Control missing: %s" % node_name)
		else:
			out[node_name] = node
	return out

func _verify_deterministic_seed(controller, board: Control, envelope: Vector2, orientation_hint: int) -> void:
	# Level 6 opts out of per-attempt randomization, so two loads at the same
	# board size must agree with each other and with the scene's board.
	if controller == null or board == null:
		_fail("infrastructure", "controller or Board missing")
		return
	# Same inputs the LevelScreen used: its measured envelope and the viewport orientation (the
	# portrait Board window can be wider than tall, e.g. 480x640, so the shape cannot tell).
	var size := envelope if envelope.x > 0.0 and envelope.y > 0.0 else board.size
	var resolved: Dictionary = LevelLoader.load_level(LEVEL_ID, size, orientation_hint)
	var again: Dictionary = LevelLoader.load_level(LEVEL_ID, size, orientation_hint)
	if resolved.has("error") or again.has("error"):
		_fail("infrastructure", "fixed-seed load failed: %s" % str(resolved.get("error", again.get("error"))))
		return
	var seed_used := int(resolved.get("generation_metrics", {}).get("seed_used", -1))
	var seed_again := int(again.get("generation_metrics", {}).get("seed_used", -2))
	if seed_used != seed_again:
		_fail("infrastructure", "non-deterministic seed: %d vs %d" % [seed_used, seed_again])
	if not _same_board(resolved["cards"], controller.board.cards):
		_fail("infrastructure", "scene board differs from fixed-seed LevelLoader output")

# Endless round 1 is seeded by its round number, so a fresh run at the same board
# size must reproduce the scene's board. Also checks the score pill replaced the stars.
func _verify_endless_round(game, scene, controller, board: Control) -> void:
	if controller == null or board == null:
		_fail("infrastructure", "controller or Board missing")
		return
	if game.endless_run == null:
		_fail("infrastructure", "Game.endless_run missing in an endless view")
		return
	var resolved: Dictionary = EndlessRun.new().build_round_level(board.size)
	if resolved.has("error"):
		_fail("infrastructure", "endless round build failed: %s" % str(resolved["error"]))
	elif not _same_board(resolved["cards"], controller.board.cards):
		_fail("infrastructure", "scene board differs from deterministic endless round 1")
	if scene.get("score_label") == null or scene.get("stars_row") != null:
		_fail("endless-hud", "expected a score pill instead of the live stars")

func _same_board(resolved_cards: Array, runtime_cards: Array) -> bool:
	if resolved_cards.size() != runtime_cards.size():
		return false
	var expected := {}
	for data in resolved_cards:
		expected[str(data["id"])] = [Vector2(float(data["x"]), float(data["y"])), int(data["layer"])]
	for card in runtime_cards:
		if not expected.has(card.id):
			return false
		var value: Array = expected[card.id]
		if not card.position.is_equal_approx(value[0]) or card.layer != value[1]:
			return false
	return true

func _audit_viewport_descendants(root_control: Control, viewport_bounds: Rect2, scene) -> void:
	var controls: Array[Control] = []
	_collect_visible_controls(root_control, controls, true)
	var mascot_node = scene.get("mascot")
	for control in controls:
		# The portrait hero intentionally enters from just beyond the left screen edge.
		if mascot_node != null and (control == mascot_node or mascot_node.is_ancestor_of(control)):
			continue
		if _is_clock_art(control):
			continue
		# The portrait Reserve plate rests mostly below the screen edge by design (only its top peeks);
		# _assert_reserve_drawer checks the peek strip and the open position instead.
		var drawer_panel = scene.get("_reserve_panel")
		if drawer_panel != null and (control == drawer_panel or drawer_panel.is_ancestor_of(control)):
			continue
		var rect := control.get_global_rect()
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		var overflow := _overflow(rect, viewport_bounds)
		if overflow["bottom"] > EPSILON:
			_fail("viewport-bottom", "path=%s rect=%s viewport=%s overflow=%s" % [
				str(scene.get_path_to(control)), str(rect), str(viewport_bounds), str(overflow),
			])
		elif _max_overflow(overflow) > EPSILON:
			_fail("viewport-other", "path=%s rect=%s viewport=%s overflow=%s" % [
				str(scene.get_path_to(control)), str(rect), str(viewport_bounds), str(overflow),
			])

func _audit_clip_ancestors(root_control: Control, scene) -> void:
	var controls: Array[Control] = []
	_collect_visible_controls(root_control, controls, true)
	for control in controls:
		_audit_control_clip_ancestors(control, root_control, scene, "clip-ancestor")

func _audit_control_clip_ancestors(control: Control, root_control: Control, scene, kind: String) -> void:
	var ancestor: Node = control.get_parent()
	while ancestor != null:
		if ancestor is Control:
			var ancestor_control := ancestor as Control
			if ancestor_control.clip_contents:
				var rect := control.get_global_rect()
				var bounds := ancestor_control.get_global_rect()
				var overflow := _overflow(rect, bounds)
				if _max_overflow(overflow) > EPSILON:
					_fail(kind, "path=%s clip_ancestor=%s rect=%s bounds=%s overflow=%s" % [
						str(scene.get_path_to(control)), str(scene.get_path_to(ancestor_control)),
						str(rect), str(bounds), str(overflow),
					])
		if ancestor == root_control:
			break
		ancestor = ancestor.get_parent()

func _assert_zone_rows(zone: Control, scene, landscape: bool) -> void:
	if zone == null:
		_fail("zone", "zone_container missing")
		return
	var visible: Array[Control] = []
	for child in zone.get_children():
		if child is Control and (child as Control).is_visible_in_tree():
			visible.append(child as Control)
	_check(visible.size() == 7, "zone-count", "expected 7 visible cards/placeholders, got %d" % visible.size())
	if visible.is_empty():
		return
	var rows: Dictionary = {}
	var min_x := INF
	var max_x := -INF
	var zone_bounds := (zone.get_parent() as Control).get_global_rect().grow(ZONE_FLOAT_OVERHANG)
	for child in visible:
		var rect := child.get_global_rect()
		var row_key := roundi(rect.position.y)
		rows[row_key] = int(rows.get(row_key, 0)) + 1
		min_x = minf(min_x, rect.position.x)
		max_x = maxf(max_x, rect.end.x)
		_check(rect.size.x >= ZONE_MIN_CARD_PX and rect.size.y >= ZONE_MIN_CARD_PX,
			"zone-size", "card %s is smaller than the responsive touch/readability minimum" % str(rect.size))
		_check(zone_bounds.encloses(rect), "zone-bounds", "card %s exceeds the Clearing Zone bar" % str(rect))
		_check(not landscape or rect.size.x >= 44.0, "zone-size", "landscape zone card %s is under the 44 px floor" % str(rect.size))
	var row_counts: Array[int] = []
	for count in rows.values():
		row_counts.append(int(count))
	row_counts.sort()
	var expected := [7] if landscape else [3, 4]  # landscape: one wide row; portrait: tall panel, 4 + 3
	_check(row_counts == expected, "zone-rows", "expected rows %s, got %s" % [str(expected), str(row_counts)])
	var bar: Rect2 = (zone.get_parent() as Control).get_global_rect()
	var left := min_x - bar.position.x
	var right := bar.end.x - max_x
	_check(absf(left - right) <= 2.0, "zone-centre", "card group is not centred (left %.1f, right %.1f)" % [left, right])

func _assert_action_button(button: Button, label: String, viewport_bounds: Rect2, root_control: Control, scene) -> void:
	if button == null:
		_fail("button", "%s missing" % label)
		return
	if not button.is_visible_in_tree():
		_fail("button-visible", "%s path=%s is not visible" % [label, str(scene.get_path_to(button))])
		return
	var rect := button.get_global_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		_fail("button-size", "%s path=%s has non-positive rect=%s" % [label, str(scene.get_path_to(button)), str(rect)])
	var viewport_overflow := _overflow(rect, viewport_bounds)
	if _max_overflow(viewport_overflow) > EPSILON:
		_fail("button-viewport", "%s path=%s rect=%s viewport=%s overflow=%s" % [
			label, str(scene.get_path_to(button)), str(rect), str(viewport_bounds), str(viewport_overflow),
		])
	_audit_control_clip_ancestors(button, root_control, scene, "button-clip:%s" % label)
	if button.disabled:
		_fail("button-disabled", "%s path=%s is disabled" % [label, str(scene.get_path_to(button))])
	if button.get_signal_connection_list(&"pressed").is_empty():
		_fail("button-signal", "%s path=%s has no pressed connection" % [label, str(scene.get_path_to(button))])

func _audit_subtree_against(root_control: Control, bounds: Rect2, kind: String, scene, include_root: bool) -> void:
	var controls: Array[Control] = []
	_collect_visible_controls(root_control, controls, include_root)
	var mascot_node = scene.get("mascot")
	for control in controls:
		# The hero is a BoardFrame child that intentionally overflows it; it is not
		# part of the frame's layout contract.
		if mascot_node != null and (control == mascot_node or mascot_node.is_ancestor_of(control)):
			continue
		if _is_clock_art(control):
			continue
		var rect := control.get_global_rect()
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		var overflow := _overflow(rect, bounds)
		if _max_overflow(overflow) > EPSILON:
			_fail(kind, "path=%s rect=%s bounds=%s overflow=%s" % [
				str(scene.get_path_to(control)), str(rect), str(bounds), str(overflow),
			])

func _collect_visible_controls(node: Node, out: Array[Control], include_self: bool) -> void:
	if include_self and node is Control:
		var control := node as Control
		if control.is_visible_in_tree():
			out.append(control)
	for child in node.get_children():
		if child is Control:
			var child_control := child as Control
			if not child_control.is_visible_in_tree():
				continue
			out.append(child_control)
			_collect_visible_controls(child_control, out, false)

func _is_clock_art(control: Control) -> bool:
	return control.name == &"ClockPill" or control.name == &"ClockShadow"

# The hand-tuned clock plank: fully inside the layout sideways and at the bottom, and no more than
# CLOCK_TOP_BLEED above the top edge.
func _assert_clock_art(control: Control, layout_bounds: Rect2) -> void:
	var rect := control.get_global_rect()
	var overflow := _overflow(rect, layout_bounds)
	if float(overflow["top"]) > CLOCK_TOP_BLEED or float(overflow["bottom"]) > EPSILON \
			or float(overflow["left"]) > EPSILON or float(overflow["right"]) > EPSILON:
		_fail("clock-art", "rect=%s bounds=%s overflow=%s (top bleed allowed: %.0f)" % [
			str(rect), str(layout_bounds), str(overflow), CLOCK_TOP_BLEED])

func _assert_inside(control: Control, bounds: Rect2, kind: String) -> void:
	var rect := control.get_global_rect()
	var overflow := _overflow(rect, bounds)
	if _max_overflow(overflow) > EPSILON:
		_fail(kind, "rect=%s bounds=%s overflow=%s" % [str(rect), str(bounds), str(overflow)])

func _overflow(rect: Rect2, bounds: Rect2) -> Dictionary:
	return {
		"top": maxf(0.0, bounds.position.y - rect.position.y),
		"bottom": maxf(0.0, rect.end.y - bounds.end.y),
		"left": maxf(0.0, bounds.position.x - rect.position.x),
		"right": maxf(0.0, rect.end.x - bounds.end.x),
	}

func _max_overflow(overflow: Dictionary) -> float:
	return maxf(maxf(float(overflow["top"]), float(overflow["bottom"])), maxf(float(overflow["left"]), float(overflow["right"])))

func _fail(kind: String, detail: String) -> void:
	var key := "%s|%s|%s" % [_view_name, kind, detail]
	if _failure_keys.has(key):
		return
	_failure_keys[key] = true
	_failures.append("view=%s kind=%s %s" % [_view_name, kind, detail])

func _check(condition: bool, kind: String, detail: String) -> void:
	if not condition:
		_fail(kind, detail)

func _snapshot_save() -> Dictionary:
	var path := SaveManager.DEFAULT_PATH
	var exists := FileAccess.file_exists(path)
	var bytes := PackedByteArray()
	if exists:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return {"exists": true, "bytes": bytes, "read_error": FileAccess.get_open_error()}
		bytes = file.get_buffer(file.get_length())
	return {"exists": exists, "bytes": bytes}

func _finish() -> void:
	var save_after := _snapshot_save()
	if _save_before.has("read_error") or save_after.has("read_error"):
		_fail("save", "could not verify save preservation")
	elif _save_before["exists"] != save_after["exists"] or _save_before["bytes"] != save_after["bytes"]:
		_fail("save", "user save changed during repro")

	if _failures.is_empty():
		print("HUD BOUNDS REPRO GREEN: all visible HUD Controls fit viewport and containers")
		quit(0)
		return
	printerr("HUD BOUNDS REPRO RED: %d violation(s)" % _failures.size())
	for failure in _failures:
		printerr("  " + failure)
	quit(1)

# Waits (wall clock) until the level's initial deal has finished: the board is at its final geometry.
func _await_deal(scene) -> void:
	var start := Time.get_ticks_msec()
	while scene != null and is_instance_valid(scene) and scene.has_method("is_dealing") and scene.is_dealing() and Time.get_ticks_msec() - start < 10000:
		await process_frame
