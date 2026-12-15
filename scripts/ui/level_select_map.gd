extends Control

const KeyFocus := preload("res://scripts/ui/key_focus.gd")
const SafeArea := preload("res://scripts/ui/safe_area.gd")
const CardBackArt := preload("res://scripts/ui/card_back_art.gd")
const MAP_PATH := "res://assets/ui/map/world_map.png"
const MAP_SOURCE_SIZE := Vector2(1920.0, 1080.0)
const TOP_BAR_ART := "res://assets/ui/map/top_bar.png"
# top_bar.png is 2166x330 (322 visible rows from y=4). Slices in its own px: [from, to, fixed]; the
# left block (back ring + vines), the centre diamonds and the right block (star pocket + vines) keep
# their shape, the two slate runs between them stretch.
const TOP_BAR_SLICES := [[0, 372, true], [372, 1030, false], [1030, 1185, true], [1185, 1690, false], [1690, 2166, true]]
const TOP_BAR_SRC_HEIGHT := 322.0
const TOP_BAR_TRIM_TOP := 4.0
const TOP_BAR_BODY_BOTTOM := 284.0     # outer bottom edge of the painted rail (diamonds hang below it)
const TOP_BAR_RING_CENTER := Vector2(140.0, 165.0)
const TOP_BAR_RING_RADIUS := 125.0
const TOP_BAR_RAIL_TOP := 85.0         # inner slate band between the rails (heading)
const TOP_BAR_RAIL_BOTTOM := 255.0
const TOP_BAR_COUNTER_X := Vector2(1845.0, 2075.0)   # pocket text span, right of the painted star
const TOP_BAR_POCKET_Y := Vector2(120.0, 215.0)
const HEADER_HEIGHT := 64.0
const MIN_TOUCH := 44.0
const NODE_SIZE := Vector2(48.0, 48.0)
const LOCK_BADGE_SOURCE_DIAMETER := 128.0   # art box incl. the corner gems; the ring itself is ~100
# "You are here" pin: size in map-source px, gap between its tip and the node, bob amplitude (design px).
const LOCK_NEIGHBOR_FILL := 1.0    # lock box <= distance to the nearest node (adjacent boxes just touch)
const PIN_SOURCE_SIZE := Vector2(112.0, 160.0)
const PIN_NODE_RADIUS := 24.0      # source px from the node centre to the top of its painted disc (it is a flat oval)
const PIN_TIP_INSET := 0.015       # transparent margin under the painted tip, fraction of the pin height
const LOCK_RING_FRACTION := 0.4    # painted ring radius / art box width
const PIN_LOCK_GAP := 3.0          # design px kept between the pin box and a pushed lock ring
const PIN_BOB := 3.0
const PIN_BOB_PERIOD := 1.1
const STAR_SIZE := Vector2(34.0, 13.0)
const MEDAL_SIZE := Vector2(15.0, 15.0)
const MEDAL_ART := "res://assets/ui/rewards/medal.png"
# Endless chip on the castle wall at the bottom right, clear of the "coming soon" locks of the top row
# (it used to sit on two of them at 640x360).
const ENDLESS_SOURCE_CENTER := Vector2(1770.0, 915.0)
# Dedicated Memory button (D-M1): visible from the start on both map pages, fixed inside the map
# viewport below the top bar and moved to a free corner whenever the map pans under it.
const MEMORY_BUTTON_ART := "res://assets/ui/map/btn_memory.png"
const MEMORY_BUTTON_MIN_WIDTH := 112.0
const MEMORY_BUTTON_HEIGHT := 44.0
const MEMORY_BUTTON_MARGIN := 6.0
const MEMORY_BUTTON_CLEARANCE := 3.0
const LEVEL_COUNT := 30
const NODE_CENTERS: Array[Vector2] = [
	Vector2(0.126, 0.843), Vector2(0.214, 0.829), Vector2(0.302, 0.808),
	Vector2(0.387, 0.804), Vector2(0.449, 0.757), Vector2(0.501, 0.695),
	Vector2(0.581, 0.662), Vector2(0.661, 0.670), Vector2(0.749, 0.691),
	Vector2(0.855, 0.685), Vector2(0.865, 0.581), Vector2(0.811, 0.457),
	Vector2(0.897, 0.434), Vector2(0.922, 0.362), Vector2(0.871, 0.294),
	Vector2(0.795, 0.318), Vector2(0.666, 0.424), Vector2(0.576, 0.433),
	Vector2(0.514, 0.506), Vector2(0.416, 0.555), Vector2(0.303, 0.524),
	Vector2(0.207, 0.499), Vector2(0.119, 0.502), Vector2(0.351, 0.256),
	Vector2(0.416, 0.212), Vector2(0.491, 0.191), Vector2(0.583, 0.205),
	Vector2(0.689, 0.193), Vector2(0.781, 0.177), Vector2(0.866, 0.161),
]
var _header: Control = null
var _header_width := -1.0

var _map_viewport: Control
var _map_art: TextureRect
var _endless_button: Button
var _memory_button: Button
var _node_buttons: Array[Button] = []
var _star_art: Array[TextureRect] = []
var _medal_art: Array[TextureRect] = []
var _lock_marks: Array[Control] = []
var _pin: Control = null          # "you are here" marker; _pin_bob is its floating child
var _pin_bob: Control = null
var _pin_level := 1
var _playable_level_count := 0
var _map_scale: float = 1.0
var _map_position := Vector2.ZERO
var _drag_active := false
var _drag_start := Vector2.ZERO
var _drag_origin := Vector2.ZERO
# Drag / fling state. A pointer contact pans only after moving past DRAG_THRESHOLD px; a contact
# that never does is a tap and opens the node under it on release. Touch arrives as an emulated
# mouse (emulate_mouse_from_touch), so only mouse events are read: one path, no doubled motion.
const DRAG_THRESHOLD := 10.0
const FLING_FRICTION := 3.2        # velocity decay per second (exponential)
const FLING_MIN_SPEED := 18.0      # px/s below which the fling stops
const FLING_MAX_SPEED := 5000.0
const FLING_SAMPLE_WINDOW_MS := 100
const FLING_MIN_SPAN_MS := 12
var _dragging := false
var _fling_velocity := 0.0
var _samples: Array = []           # [ticks_ms, x] of recent motion events
var _tap_target: Control = null
var _press_stopped_fling := false
# W1.5: the locked node under the press (tap feedback), the node under the mouse (hover), and a latch
# so a double click (or a tap while the scene is already changing) starts only one Level.
var _tap_locked: Button = null
var _hovered: Button = null
var _launching := false
const HOVER_RING_FRACTION := 0.72   # ring diameter / node box, around the painted number medallion
const LOCK_SHAKE_PX := 4.0

func _ready() -> void:
	set_process(false)
	theme = UiHelpers.warm_theme()
	_build_scene()
	resized.connect(_layout_map)
	call_deferred("_layout_map")
	# Earned final art whose reveal never played (skipped win, migrated save): show it here once.
	call_deferred("_show_pending_final_art")

func _show_pending_final_art() -> void:
	FinalArtReveal.show_pending(self, Game)

# Playable campaign Levels: the longest consecutive run of ids starting at 1 among the shipped
# Level files, capped at LEVEL_COUNT. A gap stops the run; an empty list gives 0.
# Subtitle under the map title: "Levels 16-30 coming soon" only while the campaign has fewer than
# LEVEL_COUNT playable Levels; once 16-30 exist the status line disappears.
static func map_status_text(playable_count: int) -> String:
	if playable_count >= LEVEL_COUNT:
		return ""
	return Localizer.t("map_more_levels")

static func playable_level_count(ids: Array) -> int:
	var present := {}
	for id in ids:
		var text := str(id)
		if text.is_valid_int():
			present[int(text)] = true
	var count := 0
	while count < LEVEL_COUNT and present.has(count + 1):
		count += 1
	return count

func _build_scene() -> void:
	_playable_level_count = playable_level_count(LevelLoader.load_all_level_ids())
	var backdrop := ColorRect.new()
	backdrop.name = "MapBackdrop"
	backdrop.color = Color("#26352c")
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	_map_viewport = Control.new()
	_map_viewport.name = "MapViewport"
	_map_viewport.set_anchors_preset(Control.PRESET_FULL_RECT)
	# The map lives below the top bar's painted base (its centre/edge diamonds overlap the map a little):
	# fit, pan clamp and taps use this area.
	_map_viewport.offset_top = roundf(HEADER_HEIGHT * (TOP_BAR_BODY_BOTTOM - TOP_BAR_TRIM_TOP) / TOP_BAR_SRC_HEIGHT)
	_map_viewport.clip_contents = true
	_map_viewport.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_viewport.gui_input.connect(_on_map_input)
	add_child(_map_viewport)

	_map_art = TextureRect.new()
	_map_art.name = "WorldMapArt"
	_map_art.texture = UiHelpers.hires_texture(MAP_PATH)
	_map_art.set_meta("source_path", MAP_PATH)
	_map_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_art.stretch_mode = TextureRect.STRETCH_SCALE
	_map_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_map_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_viewport.add_child(_map_art)

	# A small leaf-toned brush mark conceals the screenshot's lone translate badge.
	var stray_icon_cover := Panel.new()
	stray_icon_cover.name = "MapStrayIconCover"
	stray_icon_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cover_style := StyleBoxFlat.new()
	cover_style.bg_color = Color("#506b3d", 0.86)
	cover_style.border_color = Color("#73874a", 0.72)
	cover_style.set_border_width_all(1)
	cover_style.set_corner_radius_all(7)
	stray_icon_cover.add_theme_stylebox_override("panel", cover_style)
	_map_viewport.add_child(stray_icon_cover)
	stray_icon_cover.set_meta("map_fraction", Vector2(0.7255, 0.8213))
	stray_icon_cover.set_meta("map_patch_size", Vector2(50.0, 42.0))

	for i in LEVEL_COUNT:
		var level_id := i + 1
		var button := Button.new()
		button.name = "LevelNode%02d" % level_id
		button.custom_minimum_size = NODE_SIZE
		button.size = NODE_SIZE
		button.tooltip_text = _node_tooltip(level_id)
		# Pointer input is read once by the map (tap vs drag); the node itself stays keyboard-activatable.
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		button.add_theme_font_size_override("font_size", 1)
		button.disabled = not _is_level_available(level_id)
		# Keyboard: only open Levels take focus, so the arrows and Tab skip the locks.
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		if not button.disabled:
			button.pressed.connect(_on_level_pressed.bind(level_id))
			_add_node_ring(button)
			button.focus_entered.connect(_on_node_focus.bind(button, true))
			button.focus_exited.connect(_on_node_focus.bind(button, false))
		_map_viewport.add_child(button)
		_node_buttons.append(button)

		var stars := TextureRect.new()
		stars.name = "LevelStars%02d" % level_id
		stars.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stars.stretch_mode = TextureRect.STRETCH_SCALE
		stars.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map_viewport.add_child(stars)
		_star_art.append(stars)

		# W4.6: the bonus medal of the Level (rewards/medal.png), beside its stars; hidden until earned.
		var medal := TextureRect.new()
		medal.name = "LevelMedal%02d" % level_id
		medal.texture = UiHelpers.hires_texture(MEDAL_ART)
		medal.set_meta("source_path", MEDAL_ART)
		medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		medal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		medal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medal.size = MEDAL_SIZE
		medal.visible = false
		_map_viewport.add_child(medal)
		_medal_art.append(medal)

		var lock_mark: Control = null
		if button.disabled:
			lock_mark = _make_lock_mark("LockedLevel%02d" % level_id, Vector2.ONE * _lock_diameter(level_id), MapArt.theme_for_level(level_id))
			lock_mark.set_meta("source_diameter", _lock_diameter(level_id))
			_map_viewport.add_child(lock_mark)
		_lock_marks.append(lock_mark)

	_make_pin()
	_endless_button = _make_endless_button()
	_map_viewport.add_child(_endless_button)
	_memory_button = _make_memory_button()
	_map_viewport.add_child(_memory_button)
	_refresh_stars()
	_make_header()

func _make_header() -> void:
	_header = Control.new()
	_header.name = "MapHeader"
	_header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_header.offset_bottom = HEADER_HEIGHT
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_header)
	_header.resized.connect(_layout_header)
	_apply_safe_area()
	_layout_header()

# W2.5: the top bar (Back, star pocket) and the map's tap area start below / beside the camera
# cutout; the map art itself stays full-bleed under it.
var _safe := Rect2()
var _safe_applied_header := false
var _safe_applied_map := false

# Offsets are written only when the insets change (or the node is new): re-setting an offset
# recomputes the size from the anchors and would undo a size set from outside (tests, resizes).
func _apply_safe_area() -> void:
	var insets := SafeArea.insets(get_viewport())
	if insets != _safe:
		_safe_applied_header = false
		_safe_applied_map = false
	_safe = insets
	if is_instance_valid(_header) and not _safe_applied_header:
		_safe_applied_header = true
		_header.offset_left = _safe.position.x
		_header.offset_right = -_safe.size.x
		_header.offset_top = _safe.position.y
		_header.offset_bottom = _safe.position.y + HEADER_HEIGHT
	if is_instance_valid(_map_viewport) and not _safe_applied_map:
		_safe_applied_map = true
		# The map (fit, pan, nodes) lives in the safe width too: no node can sit under a side cutout.
		_map_viewport.offset_left = _safe.position.x
		_map_viewport.offset_right = -_safe.size.x
		_map_viewport.offset_top = _safe.position.y + roundf(HEADER_HEIGHT * (TOP_BAR_BODY_BOTTOM - TOP_BAR_TRIM_TOP) / TOP_BAR_SRC_HEIGHT)

# The Endless chip stays inside the map's view.
func _place_endless_button() -> void:
	if not is_instance_valid(_endless_button):
		return
	var pos := _map_position + ENDLESS_SOURCE_CENTER * _map_scale - _endless_button.size * 0.5
	pos.x = clampf(pos.x, 0.0, maxf(0.0, _map_viewport.size.x - _endless_button.size.x))
	_endless_button.position = pos

func _text_with_fallback(key: String, pt: String, en: String) -> String:
	var text := Localizer.t(key)
	if text != key:
		return text
	return pt if Localizer.current == "pt" else en

func _memory_title_text() -> String:
	return _text_with_fallback("memory_title", "Memória", "Memory")

func _memory_tip_text() -> String:
	return _text_with_fallback("memory_tip", "Jogo da memória de pares", "Pair-matching memory game")

# Same visual language as the Endless chip right on the map: a dark translucent rounded plate with
# a gold rim, icon + text. Height 44 px for the touch target; the text comes from Localizer.
func _make_memory_button() -> Button:
	var button := Button.new()
	button.name = "MemoryButton"
	button.tooltip_text = _memory_tip_text()
	button.focus_mode = Control.FOCUS_ALL
	# Pointer taps go through the map's single pointer path (_tap_candidates / _node_at), like
	# the Level nodes and the Endless chip; keyboard/gamepad activation uses pressed directly.
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.pressed.connect(_on_memory_pressed)
	button.focus_entered.connect(func(): _update_hover(Vector2(-INF, -INF)))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("#3b332b", 0.94)
		plate.border_color = Color("#c79a45", 0.95)
		plate.set_border_width_all(2)
		plate.set_corner_radius_all(9)
		plate.content_margin_left = 6
		plate.content_margin_right = 6
		plate.shadow_color = Color(0, 0, 0, 0.35)
		plate.shadow_size = 3
		plate.shadow_offset = Vector2(1, 2)
		if state == "hover":
			plate.bg_color = Color("#59452b", 0.96)
		elif state == "pressed":
			plate.bg_color = Color("#29241f", 0.96)
		elif state == "focus":
			plate.bg_color = Color("#463a2d", 0.98)
			plate.border_color = Color("#fff0c0")
		button.add_theme_stylebox_override(state, plate)
	var row := HBoxContainer.new()
	row.name = "Content"
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 7.0
	row.offset_right = -9.0
	row.offset_top = 3.0
	row.offset_bottom = -3.0
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var icon_box := Control.new()
	icon_box.name = "Icon"
	icon_box.custom_minimum_size = Vector2(28.0, 28.0)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon_box)
	if ResourceLoader.exists(MEMORY_BUTTON_ART):
		var art := TextureRect.new()
		art.name = "IconArt"
		art.texture = UiHelpers.hires_texture(MEMORY_BUTTON_ART)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon_box.add_child(art)
		button.set_meta("source_path", MEMORY_BUTTON_ART)
	else:
		# Placeholder icon drawn in code: two cards fanned, the back from CardBackArt + a painted face.
		var card_size := Vector2(16.0, 16.0)
		var back := TextureRect.new()
		back.name = "CardBack"
		back.texture = CardBackArt.back_texture()
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_SCALE
		back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.position = Vector2(4.5, 6.0)
		back.size = card_size
		back.pivot_offset = card_size * 0.5
		back.rotation = deg_to_rad(-18.0)
		icon_box.add_child(back)
		var face := TextureRect.new()
		face.name = "CardFace"
		face.texture = UiHelpers.card_texture("cat")
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_SCALE
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.position = Vector2(9.0, 6.0)
		face.size = card_size
		face.pivot_offset = card_size * 0.5
		face.rotation = deg_to_rad(18.0)
		icon_box.add_child(face)
	var label := Label.new()
	label.name = "Text"
	label.text = _memory_title_text()
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color("#fff0c0"))
	row.add_child(label)
	var font := label.get_theme_default_font()
	var text_width := 0.0
	if font != null:
		text_width = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var width := maxf(MEMORY_BUTTON_MIN_WIDTH, 7.0 + 28.0 + 5.0 + text_width + 9.0)
	button.custom_minimum_size = Vector2(ceilf(width), MEMORY_BUTTON_HEIGHT)
	button.size = button.custom_minimum_size
	if button.disabled:
		button.focus_mode = Control.FOCUS_NONE
	return button

func _place_memory_button() -> void:
	if not is_instance_valid(_memory_button) or not is_instance_valid(_map_viewport):
		return
	var button_size := _memory_button.size
	var view := _map_viewport.size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var header_bottom := 0.0
	if is_instance_valid(_header):
		header_bottom = _header.get_global_rect().end.y - _map_viewport.get_global_rect().position.y
	else:
		header_bottom = HEADER_HEIGHT - roundf(HEADER_HEIGHT * (TOP_BAR_BODY_BOTTOM - TOP_BAR_TRIM_TOP) / TOP_BAR_SRC_HEIGHT)
	var margin := MEMORY_BUTTON_MARGIN
	var top := maxf(margin, header_bottom + margin)
	var right := maxf(margin, view.x - button_size.x - margin)
	var bottom := maxf(top, view.y - button_size.y - margin)
	var mid_x := maxf(margin, (view.x - button_size.x) * 0.5)
	var mid_y := clampf((view.y - button_size.y) * 0.5, top, bottom)
	var spots: Array[Vector2] = [
		Vector2(margin, top),
		Vector2(right, top),
		Vector2(margin, bottom),
		Vector2(right, bottom),
		Vector2(margin, mid_y),
		Vector2(right, mid_y),
		Vector2(mid_x, top),
		Vector2(mid_x, bottom),
	]
	var obstacles := _memory_button_obstacles()
	var chosen := Vector2(margin, top)
	for spot in spots:
		if _memory_button_spot_free(Rect2(spot, button_size), view, obstacles):
			chosen = spot
			break
	_memory_button.position = chosen.round()

func _memory_button_obstacles() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for button in _node_buttons:
		if is_instance_valid(button):
			out.append(Rect2(button.position, button.size))
	for mark in _lock_marks:
		if is_instance_valid(mark) and mark.visible:
			out.append(Rect2(mark.position, mark.size))
	for art in _star_art:
		if is_instance_valid(art) and art.visible:
			out.append(Rect2(art.position, art.size))
	for art in _medal_art:
		if is_instance_valid(art) and art.visible:
			out.append(Rect2(art.position, art.size))
	if is_instance_valid(_pin) and _pin.visible:
		out.append(Rect2(_pin.position, _pin.size))
	if is_instance_valid(_endless_button) and _endless_button.visible:
		out.append(Rect2(_endless_button.position, _endless_button.size))
	return out

func _memory_button_spot_free(rect: Rect2, view: Vector2, obstacles: Array[Rect2]) -> bool:
	if not Rect2(Vector2.ZERO, view).encloses(rect):
		return false
	var padded := rect.grow(MEMORY_BUTTON_CLEARANCE)
	for obstacle in obstacles:
		if padded.intersects(obstacle):
			return false
	return true

# Painted top bar (assets/ui/map/top_bar.png): the diamonds, vines and the back ring keep their
# shape (fixed slices, only the slate between them stretches, as UiHelpers.sliced_bar does). The
# round back ring is the map's Back (the hit area is a transparent button >= 44 px over it), the
# star pocket on the right holds the earned/total star count, the slate holds the heading.
func _layout_header() -> void:
	if not is_instance_valid(_header) or is_equal_approx(_header.size.x, _header_width):
		return
	_header_width = _header.size.x
	for child in _header.get_children():
		child.queue_free()
		_header.remove_child(child)
	var width := maxf(_header.size.x, 1.0)
	var bar_size := Vector2(width, HEADER_HEIGHT)
	var texture := UiHelpers.hires_texture(TOP_BAR_ART)
	if texture == null:
		return
	var bar := UiHelpers.sliced_bar(texture, bar_size, TOP_BAR_SLICES, "map_top_bar")
	bar.name = "TopBarArt"
	bar.set_meta("source_path", TOP_BAR_ART)
	_header.add_child(bar)
	var scale := HEADER_HEIGHT / TOP_BAR_SRC_HEIGHT
	var edges := UiHelpers.sliced_bar_edges(TOP_BAR_SLICES, scale, width)
	# Source x/y -> header design px (the left slice is fixed from 0, the right one ends at the edge).
	var right_start := edges[edges.size() - 2]
	var map_x := func(src_x: float, slice: int) -> float:
		return edges[slice] + (src_x - float(TOP_BAR_SLICES[slice][0])) * scale
	var map_y := func(src_y: float) -> float:
		return (src_y - TOP_BAR_TRIM_TOP) * scale

	var ring_center := Vector2(map_x.call(TOP_BAR_RING_CENTER.x, 0), map_y.call(TOP_BAR_RING_CENTER.y))
	var touch := maxf(MIN_TOUCH, TOP_BAR_RING_RADIUS * 2.0 * scale)
	var back := Button.new()
	back.name = "BackButton"
	back.tooltip_text = Localizer.t("back")
	back.set_meta("label", Localizer.t("back"))
	back.set_meta("source_path", TOP_BAR_ART)
	back.size = Vector2.ONE * touch
	back.position = ring_center - back.size * 0.5
	back.focus_mode = Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed", "disabled"]:
		back.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	back.add_theme_stylebox_override("focus", _focus_ring(touch))
	back.pressed.connect(_on_back)
	_header.add_child(back)

	# Heading in the slate between the back ring and the star pocket.
	var text_left: float = edges[1] + 6.0
	var text_right: float = right_start - 6.0
	var title_stack := VBoxContainer.new()
	title_stack.name = "MapTitleStack"
	title_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	title_stack.position = Vector2(text_left, map_y.call(TOP_BAR_RAIL_TOP))
	title_stack.size = Vector2(maxf(0.0, text_right - text_left), map_y.call(TOP_BAR_RAIL_BOTTOM) - map_y.call(TOP_BAR_RAIL_TOP))
	title_stack.add_theme_constant_override("separation", 0)
	_header.add_child(title_stack)
	var title := Label.new()
	title.name = "MapTitle"
	title.text = Localizer.t("select_level")
	title.clip_text = true
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_stack.add_child(title)
	var status_text := map_status_text(_playable_level_count)
	var status := Label.new()
	status.name = "MapStatus"
	status.text = status_text
	status.visible = not status_text.is_empty()
	status.clip_text = true
	status.add_theme_font_size_override("font_size", 9)
	status.add_theme_color_override("font_color", UiHelpers.TEXT_MUTED)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_stack.add_child(status)

	# Earned / campaign maximum, right of the painted star (the star comes with the art).
	var counter_left: float = map_x.call(TOP_BAR_COUNTER_X.x, TOP_BAR_SLICES.size() - 1)
	var counter_right: float = map_x.call(TOP_BAR_COUNTER_X.y, TOP_BAR_SLICES.size() - 1)
	var total_stars := Label.new()
	total_stars.name = "TotalStars"
	total_stars.text = "%d/%d" % [Game.progress.total_stars(), LevelLoader.load_all_level_ids().size() * 3]
	total_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total_stars.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total_stars.add_theme_font_size_override("font_size", 13)
	total_stars.add_theme_color_override("font_color", UiHelpers.GOLD)
	total_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	total_stars.position = Vector2(counter_left, map_y.call(TOP_BAR_POCKET_Y.x))
	total_stars.size = Vector2(maxf(0.0, counter_right - counter_left), map_y.call(TOP_BAR_POCKET_Y.y) - map_y.call(TOP_BAR_POCKET_Y.x))
	_header.add_child(total_stars)

func _focus_ring(diameter: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = Color("#fff0c0", 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(int(diameter * 0.5))
	return style

func _make_endless_button() -> Button:
	var button := Button.new()
	button.name = "EndlessButton"
	button.custom_minimum_size = Vector2(112.0, 38.0)
	button.size = button.custom_minimum_size
	button.text = "∞  " + Localizer.t("endless")
	button.tooltip_text = Localizer.t("endless_tip") if Game.progress.is_endless_unlocked() else _endless_requirement()
	button.disabled = not Game.progress.is_endless_unlocked()
	button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	if not button.disabled:
		button.focus_entered.connect(func(): _scroll_into_view(button))
	if Game.progress.is_endless_unlocked() and Game.progress.endless_best > 0:
		button.text += "  ★ %s" % (Localizer.t("endless_best") % Game.progress.endless_best)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", Color("#fff0c0"))
	button.add_theme_color_override("font_disabled_color", Color("#c2b9a5"))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("#3b332b", 0.94)
		plate.border_color = Color("#c79a45", 0.95)
		plate.set_border_width_all(2)
		plate.set_corner_radius_all(9)
		plate.content_margin_left = 6
		plate.content_margin_right = 6
		if state == "hover":
			plate.bg_color = Color("#59452b", 0.96)
		elif state == "pressed":
			plate.bg_color = Color("#29241f", 0.96)
		elif state == "disabled":
			plate.bg_color = Color("#282a25", 0.78)
			plate.border_color = Color("#998b6f", 0.55)
		elif state == "focus":
			plate.bg_color = Color("#463a2d", 0.98)
		button.add_theme_stylebox_override(state, plate)
	button.pressed.connect(_on_endless_pressed)
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE  # tapped through the map's single pointer path
	if button.disabled:
		var lock := _make_lock_mark("EndlessLock", Vector2(24.0, 24.0))
		button.add_child(lock)
		lock.position = Vector2(2.0, 7.0)
	return button

# Lock size in map-source px: the art box, capped so two neighbouring locks never overlap
# (nearest other node centre * LOCK_NEIGHBOR_FILL) but never below the painted node (~101).
func _lock_diameter(level_id: int) -> float:
	var nearest := INF
	for other in LEVEL_COUNT:
		if other + 1 != level_id:
			nearest = minf(nearest, _source_center(level_id).distance_to(_source_center(other + 1)))
	return clampf(nearest * LOCK_NEIGHBOR_FILL, 101.0, LOCK_BADGE_SOURCE_DIAMETER)

# Painted lock ring (assets/ui/map/lock_<theme>.png). Its dark centre is opaque, so it hides the
# painted node number like the old drawn badge did; the badge scales with the map.
func _make_lock_mark(node_name: String, mark_size: Vector2, theme := MapArt.DEFAULT_THEME) -> Control:
	var mark := Control.new()
	mark.name = node_name
	mark.set_meta("source_diameter", LOCK_BADGE_SOURCE_DIAMETER)
	mark.set_meta("lock_theme", theme)
	mark.custom_minimum_size = mark_size
	mark.size = mark_size
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := TextureRect.new()
	art.name = "LockArt"
	art.texture = MapArt.lock_texture(theme)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_child(art)
	return mark

# Pin on the current Level (the furthest unlocked): the hero's face inside the blue core of the
# painted pin, floating gently. It ignores the pointer, so it never blocks a tap.
func _make_pin() -> void:
	_pin_level = clampi(Game.progress.get_unlocked_level(), 1, maxi(1, _playable_level_count))
	var theme := MapArt.theme_for_level(_pin_level)
	var art_texture := MapArt.pin_texture(theme)
	if art_texture == null:
		return
	_pin = Control.new()
	_pin.name = "LevelPin"
	_pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin.size = PIN_SOURCE_SIZE
	_pin_bob = Control.new()
	_pin_bob.name = "PinBob"
	_pin_bob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin_bob.size = PIN_SOURCE_SIZE
	_pin.add_child(_pin_bob)
	var pin_size := art_texture.get_size()
	var core := MapArt.pin_core(theme)
	var face := TextureRect.new()
	face.name = "PinFace"
	face.texture = MapArt.face_texture(HeroRoster.hero_for(str(_pin_level)))
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_SCALE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clip := ShaderMaterial.new()
	clip.shader = load("res://scripts/ui/circle_clip.gdshader")
	face.material = clip
	face.set_meta("core_fraction", Rect2(
		core.position.x / pin_size.x, core.position.y / pin_size.y, core.size.x / pin_size.x, core.size.y / pin_size.y))
	var art := TextureRect.new()
	art.name = "PinArt"
	art.texture = art_texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pin_bob.add_child(art)
	_pin_bob.add_child(face)   # above the art: the painted core is opaque blue; the round face covers it
	_map_viewport.add_child(_pin)
	if is_inside_tree():
		var tween := create_tween().set_loops()
		tween.tween_property(_pin_bob, "position:y", -PIN_BOB, PIN_BOB_PERIOD * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(_pin_bob, "position:y", 0.0, PIN_BOB_PERIOD * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# A lock ring that the pin would overlap slides sideways, away from the pin, just far enough to
# show beside it (the rule is geometric: any lock touching the pin, never a given level). The pin is
# tested by its painted shape, a round body plus a narrow tip, not by its box: the box's transparent
# corners used to push a lock off the medallion it hides, uncovering the painted number beneath.
const PIN_BODY_OVERLAP := 0.9      # a lock may tuck 10% under the pin's rim (the pin is drawn above it)
const PIN_TIP_HALF_WIDTH := 0.2    # tip half width / pin width

func _nudge_locks_from_pin() -> void:
	if not is_instance_valid(_pin):
		return
	var face := _pin_bob.get_node_or_null("PinFace") as Control if is_instance_valid(_pin_bob) else null
	var body_center := _pin.position + Vector2(_pin.size.x * 0.5, _pin.size.x * 0.5)
	if face != null:
		body_center = _pin.position + face.position + face.size * 0.5
	var body_radius := _pin.size.x * 0.5
	var tip := Rect2(Vector2(_pin.position.x + _pin.size.x * (0.5 - PIN_TIP_HALF_WIDTH), body_center.y),
		Vector2(_pin.size.x * PIN_TIP_HALF_WIDTH * 2.0, _pin.position.y + _pin.size.y - body_center.y))
	for mark in _lock_marks:
		if not is_instance_valid(mark):
			continue
		var center := mark.position + mark.size * 0.5
		var radius := mark.size.x * LOCK_RING_FRACTION
		var side := 1.0 if center.x >= body_center.x else -1.0
		var shift := 0.0
		# Round body: slide along x until the centres are (radius + body) * PIN_BODY_OVERLAP apart.
		var reach := (radius + body_radius) * PIN_BODY_OVERLAP
		var dy := center.y - body_center.y
		if absf(dy) < reach and center.distance_to(body_center) < reach:
			shift = side * sqrt(reach * reach - dy * dy) - (center.x - body_center.x)
		# Tip: the old box rule, on the narrow tip only.
		var nearest := Vector2(clampf(center.x, tip.position.x, tip.end.x), clampf(center.y, tip.position.y, tip.end.y))
		if nearest.distance_to(center) < radius + PIN_LOCK_GAP:
			var tip_shift := (tip.end.x + radius + PIN_LOCK_GAP - center.x) if side > 0.0 else (tip.position.x - radius - PIN_LOCK_GAP - center.x)
			if absf(tip_shift) > absf(shift):
				shift = tip_shift
		mark.position.x += clampf(shift, -mark.size.x, mark.size.x)

# Keeps the pin on its node while the map scales and pans (the bob is a child offset, so it never
# moves the anchor).
func _place_pin() -> void:
	if not is_instance_valid(_pin):
		return
	var center := _map_position + _source_center(_pin_level) * _map_scale
	var art_size := (_pin_bob.get_node("PinArt") as TextureRect).texture.get_size()
	var pin_size := Vector2(PIN_SOURCE_SIZE.y * art_size.x / art_size.y, PIN_SOURCE_SIZE.y) * _map_scale
	_pin.size = pin_size
	_pin_bob.size = pin_size
	# Tip on the node's top-centre, always: x = node centre, y = centre - node radius. The pin is drawn
	# above the lock rings, so over a neighbouring lock it simply stands in front.
	_pin.position = center + Vector2(0.0, -PIN_NODE_RADIUS * _map_scale) - Vector2(pin_size.x * 0.5, pin_size.y * (1.0 - PIN_TIP_INSET))
	var face := _pin_bob.get_node("PinFace") as TextureRect
	var fraction: Rect2 = face.get_meta("core_fraction")
	var diameter := minf(fraction.size.x * pin_size.x, fraction.size.y * pin_size.y) - 2.0 * _map_scale
	face.size = Vector2.ONE * diameter
	face.position = (fraction.position + fraction.size * 0.5) * pin_size - face.size * 0.5

func _is_level_available(level_id: int) -> bool:
	return level_id <= _playable_level_count and LevelLoader.level_exists(level_id) and Game.progress.is_level_unlocked(level_id)

func _node_tooltip(level_id: int) -> String:
	if level_id > _playable_level_count or not Game.progress.is_level_unlocked(level_id):
		return "%s %d · %s" % [Localizer.t("level"), level_id, _lock_requirement(level_id)]
	var tip := "%s %d · %d ★" % [Localizer.t("level"), level_id, Game.progress.get_stars(str(level_id))]
	# W4.6: the local record (W4.5 fills it): best time and the bonus medal, only when they exist.
	var best := _best_time(level_id)
	if best >= 0.0:
		tip += " · " + Localizer.t("map_best_time") % _format_time(best)
	if _has_medal(level_id):
		tip += " · " + Localizer.t("map_medal")
	return tip

func _best_time(level_id: int) -> float:
	return float(Game.progress.call("best_time", level_id)) if Game.progress.has_method("best_time") else -1.0

func _has_medal(level_id: int) -> bool:
	return bool(Game.progress.call("has_medal", level_id)) if Game.progress.has_method("has_medal") else false

static func _format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%02d:%02d" % [int(s / 60.0), s % 60]

func _layout_map() -> void:
	_apply_safe_area()
	if not is_instance_valid(_map_viewport) or not is_instance_valid(_map_art):
		return
	var viewport_size := _map_viewport.size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var portrait := viewport_size.y > viewport_size.x
	var scale_x := viewport_size.x / MAP_SOURCE_SIZE.x
	var scale_y := viewport_size.y / MAP_SOURCE_SIZE.y
	# Portrait fills the height (pan sideways). Landscape fills the WIDTH on screens wider than the
	# art (no dark side bars) and pans vertically for the overflow; narrower than the art it keeps
	# the whole map in view (contain).
	var wide := not portrait and scale_x > scale_y
	_map_scale = maxf(scale_x, scale_y) if (portrait or wide) else minf(scale_x, scale_y)
	var displayed_size := MAP_SOURCE_SIZE * _map_scale
	if wide:
		var wide_focus := _source_center(clampi(Game.progress.get_unlocked_level(), 1, maxi(1, _playable_level_count)))
		_map_position = Vector2(
			(viewport_size.x - displayed_size.x) * 0.5,
			clampf(viewport_size.y * 0.5 - wide_focus.y * _map_scale, viewport_size.y - displayed_size.y, 0.0))
	elif portrait:
		# Opens on the current node and its neighbours: the window is centred on the span of the three
		# consecutive nodes around it (the first three on a fresh save), so a tall 20:9 phone, whose
		# fill-the-height scale shows only ~1/3 of the map, still shows that stretch of path whole.
		# The current node itself always stays fully on screen.
		var focus_id := clampi(Game.progress.get_unlocked_level(), 1, maxi(1, _playable_level_count))
		var span := _focus_span_x(focus_id)
		var focus_x := _source_center(focus_id).x * _map_scale
		var x := viewport_size.x * 0.5 - (span.x + span.y) * 0.5 * _map_scale
		x = clampf(x, NODE_SIZE.x - focus_x, viewport_size.x - NODE_SIZE.x - focus_x)
		_map_position = Vector2(
			clampf(x, viewport_size.x - displayed_size.x, 0.0),
			(viewport_size.y - displayed_size.y) * 0.5)
	else:
		_map_position = (viewport_size - displayed_size) * 0.5
	_map_art.position = _map_position
	_map_art.size = displayed_size
	var cover: Panel = _map_viewport.get_node("MapStrayIconCover") as Panel
	var cover_fraction: Vector2 = cover.get_meta("map_fraction")
	var cover_size: Vector2 = cover.get_meta("map_patch_size") * _map_scale
	cover.size = cover_size
	cover.position = _map_position + cover_fraction * displayed_size - cover_size * 0.5
	for index in LEVEL_COUNT:
		var level_id := index + 1
		var center := _map_position + _source_center(level_id) * _map_scale
		var button := _node_buttons[index]
		button.position = center - NODE_SIZE * 0.5
		var stars := _star_art[index]
		stars.size = STAR_SIZE
		stars.position = center + Vector2(-STAR_SIZE.x * 0.5, NODE_SIZE.y * 0.31)
		# The medal sits beside the stars here too (it used to stay at 0,0 until the first pan).
		_medal_art[index].position = center + Vector2(STAR_SIZE.x * 0.5, NODE_SIZE.y * 0.31 + (STAR_SIZE.y - MEDAL_SIZE.y) * 0.5)
		var mark := _lock_marks[index]
		if is_instance_valid(mark):
			var badge_size := Vector2.ONE * float(mark.get_meta("source_diameter")) * _map_scale
			mark.custom_minimum_size = badge_size
			mark.size = badge_size
			mark.queue_redraw()
			mark.position = center - mark.size * 0.5
	_place_pin()
	_nudge_locks_from_pin()
	_place_focus_label()
	_place_endless_button()
	_place_memory_button()

# Horizontal extent (map-source px, min/max centre x) of the three consecutive campaign nodes around
# `focus_id`: the one before, itself and the one after, slid to stay inside 1..playable Level count.
func _focus_span_x(focus_id: int) -> Vector2:
	var playable := maxi(1, _playable_level_count)
	var first := clampi(focus_id - 1, 1, maxi(1, playable - 2))
	var span := Vector2(INF, -INF)
	for id in range(first, mini(first + 3, playable + 1)):
		var cx := _source_center(id).x
		span = Vector2(minf(span.x, cx), maxf(span.y, cx))
	return span

func _source_center(level_id: int) -> Vector2:
	return NODE_CENTERS[level_id - 1] * MAP_SOURCE_SIZE

func _on_map_input(event: InputEvent) -> void:
	# One pointer path: mouse events (real mouse, or touch through emulate_mouse_from_touch).
	# ScreenTouch / ScreenDrag are ignored on purpose, they would double every movement.
	var axis := _pan_axis()
	var pannable := axis >= 0
	var a := maxi(axis, 0)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_hide_lock_hint()
			_press_stopped_fling = absf(_fling_velocity) > 0.0
			_fling_velocity = 0.0
			set_process(false)
			_drag_active = true
			_dragging = false
			_drag_start = event.position
			_drag_origin = _map_position
			_samples.clear()
			_samples.append([Time.get_ticks_msec(), event.position[a]])
			_tap_target = null if _press_stopped_fling else _node_at(event.position)
			_tap_locked = null if (_press_stopped_fling or _tap_target != null) else _locked_at(event.position)
			# A pointer press takes over from the keyboard: the focus ring goes away.
			var focused := get_viewport().gui_get_focus_owner()
			if focused != null and (_node_buttons.has(focused) or focused == _endless_button or focused == _memory_button):
				focused.release_focus()
			_map_viewport.accept_event()
		elif _drag_active:
			_drag_active = false
			if _dragging:
				_dragging = false
				_start_fling()
			else:
				var target := _node_at(event.position)
				if target != null and target == _tap_target:
					_activate(target)
				elif _tap_locked != null and _locked_at(event.position) == _tap_locked:
					_locked_feedback(_tap_locked)
			_tap_target = null
			_tap_locked = null
			_map_viewport.accept_event()
	elif event is InputEventMouseMotion and not _drag_active:
		_update_hover(event.position)
	elif event is InputEventMouseMotion and _drag_active:
		if not _dragging:
			if not pannable or absf(event.position[a] - _drag_start[a]) < DRAG_THRESHOLD:
				return
			# Crossing the threshold starts the pan after the slop, so the map does not jump.
			_dragging = true
			_tap_target = null
			_tap_locked = null
			_update_hover(Vector2(-INF, -INF))
			_drag_start[a] += DRAG_THRESHOLD * signf(event.position[a] - _drag_start[a])
			_drag_origin = _map_position
		_map_position[a] = _drag_origin[a] + event.position[a] - _drag_start[a]
		_clamp_map_pan()
		_layout_map_at_current_offset()
		var now := Time.get_ticks_msec()
		_samples.append([now, event.position[a]])
		while _samples.size() > 2 and now - int(_samples[0][0]) > FLING_SAMPLE_WINDOW_MS:
			_samples.remove_at(0)
		_map_viewport.accept_event()

func _process(delta: float) -> void:
	if absf(_fling_velocity) < FLING_MIN_SPEED:
		_fling_velocity = 0.0
		set_process(false)
		return
	var a := maxi(_pan_axis(), 0)
	var before := _map_position[a]
	_map_position[a] += _fling_velocity * delta
	_clamp_map_pan()
	_layout_map_at_current_offset()
	if is_equal_approx(_map_position[a], before) or _at_pan_limit():
		_fling_velocity = 0.0  # hit an edge: stop dead
		set_process(false)
		return
	_fling_velocity *= exp(-FLING_FRICTION * delta)

func _start_fling() -> void:
	_fling_velocity = 0.0
	if _samples.size() >= 2:
		var first: Array = _samples[0]
		var last: Array = _samples[_samples.size() - 1]
		var span := int(last[0]) - int(first[0])
		if span >= FLING_MIN_SPAN_MS and Time.get_ticks_msec() - int(last[0]) <= FLING_SAMPLE_WINDOW_MS:
			_fling_velocity = clampf((float(last[1]) - float(first[1])) * 1000.0 / float(span),
				-FLING_MAX_SPEED, FLING_MAX_SPEED)
	if absf(_fling_velocity) >= FLING_MIN_SPEED:
		set_process(true)
	else:
		_fling_velocity = 0.0

func _at_pan_limit() -> bool:
	var a := maxi(_pan_axis(), 0)
	var min_p := _map_viewport.size[a] - MAP_SOURCE_SIZE[a] * _map_scale
	return (_map_position[a] <= min_p + 0.01 and _fling_velocity < 0.0) or (_map_position[a] >= -0.01 and _fling_velocity > 0.0)

func _tap_candidates() -> Array[Control]:
	var out: Array[Control] = []
	for button in _node_buttons:
		out.append(button)
	if is_instance_valid(_endless_button):
		out.append(_endless_button)
	if is_instance_valid(_memory_button):
		out.append(_memory_button)
	return out

# Enabled node (Level or Endless) whose plate holds the point, nearest centre first.
func _node_at(point: Vector2) -> Control:
	var best: Control = null
	var best_distance := INF
	for candidate in _tap_candidates():
		var button := candidate as Button
		if button == null or button.disabled or not button.visible:
			continue
		var rect := Rect2(button.position, button.size)
		if not rect.has_point(point):
			continue
		var distance := point.distance_to(rect.get_center())
		if distance < best_distance:
			best_distance = distance
			best = button
	# The "you are here" pin stands over its node and shows the hero's face: tapping anywhere on it
	# opens that node (the pin's Level comes from the progress, see _make_pin).
	if best == null and _pin_hit(point):
		var pinned := _node_buttons[_pin_level - 1]
		if not pinned.disabled and pinned.visible:
			best = pinned
	return best

func _pin_hit(point: Vector2) -> bool:
	return is_instance_valid(_pin) and _pin.visible and Rect2(_pin.position, _pin.size).has_point(point)

# W2.8: what is still missing to open a lock, said in the player's terms.
func _lock_requirement(level_id: int) -> String:
	if level_id > _playable_level_count:
		return Localizer.t("lock_hint_soon") % [_playable_level_count + 1, LEVEL_COUNT]
	var next_open := Game.progress.get_unlocked_level()
	if level_id - 1 <= next_open:
		return Localizer.t("lock_hint_level") % (level_id - 1)
	return Localizer.t("lock_hint_levels") % [next_open, level_id - 1]

func _endless_requirement() -> String:
	return Localizer.t("lock_hint_endless") % ProgressManager.endless_unlock_level()

# Locked Level node (campaign lock or "coming soon") or the locked Endless chip whose box holds the
# point, nearest centre first.
func _locked_at(point: Vector2) -> Button:
	var best: Button = null
	var best_distance := INF
	var candidates: Array = _node_buttons.duplicate()
	if is_instance_valid(_endless_button):
		candidates.append(_endless_button)
	for button in candidates:
		if not button.disabled or not button.visible:
			continue
		var rect := Rect2(button.position, button.size)
		if not rect.has_point(point):
			continue
		var distance := point.distance_to(rect.get_center())
		if distance < best_distance:
			best_distance = distance
			best = button
	return best

# A tap on a lock is never silent: the lock ring (or the locked Endless chip) shakes, the click sounds
# and a label next to it says what is still missing (W2.8) for LOCK_HINT_SECONDS.
const LOCK_HINT_SECONDS := 3.0
var _lock_hint: PanelContainer = null
var _lock_hint_token := 0

func _locked_feedback(button: Button) -> void:
	var index := _node_buttons.find(button)
	var mark: Control = _lock_marks[index] if index >= 0 and index < _lock_marks.size() else null
	if button == _endless_button:
		mark = button
	var audio := Audio
	if audio != null and audio.has_method("play_ui_click"):
		audio.call("play_ui_click")
	_show_lock_hint(button)
	if not is_instance_valid(mark) or mark.has_meta("shaking"):
		return
	mark.set_meta("shaking", true)
	var rest_x := mark.position.x
	var t := create_tween()
	for offset in [LOCK_SHAKE_PX, -LOCK_SHAKE_PX, LOCK_SHAKE_PX * 0.5, 0.0]:
		t.tween_property(mark, "position:x", rest_x + offset, 0.05)
	t.tween_callback(func():
		if is_instance_valid(mark):
			mark.remove_meta("shaking"))

func _show_lock_hint(button: Button) -> void:
	var text := ""
	if button == _endless_button:
		text = _endless_requirement()
	else:
		var level_id := _node_buttons.find(button) + 1
		text = "%s %d · %s" % [Localizer.t("level"), level_id, _lock_requirement(level_id)]
	if not is_instance_valid(_lock_hint):
		_lock_hint = _make_map_label("LockHint")
	_lock_hint.set_meta("target", button)
	_place_fixed_hint(_lock_hint, text)
	_lock_hint_token += 1
	get_tree().create_timer(LOCK_HINT_SECONDS).timeout.connect(_on_lock_hint_timeout.bind(_lock_hint_token))

func _on_lock_hint_timeout(token: int) -> void:
	if token == _lock_hint_token:
		_hide_lock_hint()

func _hide_lock_hint() -> void:
	_lock_hint_token += 1
	if is_instance_valid(_lock_hint):
		_lock_hint.visible = false

# --- Hover and keyboard focus (PC) -------------------------------------------------------------------
# The node art is painted on the map, so the highlight is a thin gold ring around the node's number
# medallion (the same ring style the map uses for focus); the pinned node lights the pin instead.

func _add_node_ring(button: Button) -> void:
	var diameter := NODE_SIZE.x * HOVER_RING_FRACTION
	var ring := Panel.new()
	ring.name = "NodeRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override("panel", _focus_ring(diameter))
	ring.size = Vector2.ONE * diameter
	ring.position = (NODE_SIZE - ring.size) * 0.5
	ring.visible = false
	button.add_child(ring)

func _set_node_lit(button: Button) -> void:
	if button == null or not is_instance_valid(button):
		return
	var lit := button == _hovered or button.has_focus()
	var pinned := _node_buttons.find(button) == _pin_level - 1 and is_instance_valid(_pin)
	var ring := button.get_node_or_null("NodeRing") as Control
	if ring != null:
		ring.visible = lit and not pinned
	if pinned and is_instance_valid(_pin_bob):
		var was_lit := _pin_bob.has_meta("focus_pulse")
		if was_lit != lit:
			KeyFocus.glow(_pin_bob, lit)

func _update_hover(point: Vector2) -> void:
	var target := _node_at(point) as Button
	var locked: Button = null if target != null else _locked_at(point)
	# Tooltip and cursor: the map viewport owns the pointer, so it carries them for the node under it.
	_map_viewport.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if target != null else Control.CURSOR_ARROW
	var tip_source: Button = target if target != null else locked
	_map_viewport.tooltip_text = tip_source.tooltip_text if tip_source != null else ""
	var level_target: Button = target if _node_buttons.has(target) else null
	if level_target == _hovered:
		return
	var previous := _hovered
	_hovered = level_target
	_set_node_lit(previous)
	_set_node_lit(_hovered)

func _on_node_focus(button: Button, _entered: bool) -> void:
	if button.has_focus():
		# The keyboard takes over from the mouse: drop the hover (its tooltip follows the cursor).
		_update_hover(Vector2(-INF, -INF))
	_set_node_lit(button)
	if button.has_focus():
		_scroll_into_view(button)
	_place_focus_label()

# --- Keyboard focus label --------------------------------------------------------------------------
# Godot's tooltip always follows the mouse, so the focused node gets its own label, anchored to it:
# the same theme styles as the hover tooltip (TooltipPanel / TooltipLabel), placed right above the
# node (above the pin on the current node), else below, left or right: the first spot that stays on
# screen and covers no lock ring, pin or other open node.
var _focus_label: PanelContainer = null
const FOCUS_LABEL_GAP := 7.0
# Air kept between a label and the plaque / stars / nodes it must not cover (Lupa: >= 6 dp).
const LABEL_CLEARANCE := 6.0
const LABEL_MAX_WIDTH_FRACTION := 0.6
const FIXED_HINT_MARGIN := 6.0
const FIXED_HINT_MIN_WIDTH := 110.0
# Height of the bottom band scanned for things the strip must not cover (up to 3 wrapped lines).
const FIXED_HINT_BAND := 64.0

func _focused_node() -> Button:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return focused as Button if focused is Button and _node_buttons.has(focused) else null

func _place_focus_label() -> void:
	var node := _focused_node()
	if node == null:
		if is_instance_valid(_focus_label):
			_focus_label.visible = false
		return
	if not is_instance_valid(_focus_label):
		_focus_label = _make_map_label("FocusLabel")
	_anchor_map_label(_focus_label, node, node.tooltip_text)

# A label in the hover tooltip's theme styles (TooltipPanel / TooltipLabel), inside the map viewport.
func _make_map_label(node_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.theme_type_variation = &"TooltipPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := Label.new()
	text.name = "Text"
	text.theme_type_variation = &"TooltipLabel"
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(text)
	_map_viewport.add_child(panel)
	return panel

# Shows `panel` with `text` next to `node` (and the pin, on the pinned node): the first spot that
# stays on screen and covers no lock ring, pin or other open node.
func _anchor_map_label(panel: PanelContainer, node: Button, text: String) -> void:
	var label := panel.get_node("Text") as Label
	# A long line (portrait is only ~360 wide) wraps to a narrower box instead of running under the
	# Endless plaque or over the stars of the nodes next to it.
	var size := _fit_label(panel, label, text, _map_viewport.size.x * LABEL_MAX_WIDTH_FRACTION)
	var anchor := Rect2(node.position, node.size)
	if _node_buttons.find(node) == _pin_level - 1 and is_instance_valid(_pin):
		anchor = anchor.merge(Rect2(_pin.position, _pin.size))
	var view := Rect2(Vector2.ZERO, _map_viewport.size)
	var spots: Array[Vector2] = [
		Vector2(anchor.get_center().x - size.x * 0.5, anchor.position.y - FOCUS_LABEL_GAP - size.y),
		Vector2(anchor.get_center().x - size.x * 0.5, anchor.end.y + FOCUS_LABEL_GAP),
		Vector2(anchor.position.x - FOCUS_LABEL_GAP - size.x, anchor.get_center().y - size.y * 0.5),
		Vector2(anchor.end.x + FOCUS_LABEL_GAP, anchor.get_center().y - size.y * 0.5),
		Vector2(anchor.position.x - FOCUS_LABEL_GAP - size.x, anchor.position.y - size.y * 0.5),
		Vector2(anchor.end.x + FOCUS_LABEL_GAP, anchor.position.y - size.y * 0.5),
		Vector2(anchor.position.x - FOCUS_LABEL_GAP - size.x, anchor.end.y - size.y * 0.5),
		Vector2(anchor.end.x + FOCUS_LABEL_GAP, anchor.end.y - size.y * 0.5),
	]
	var chosen := spots[0]
	var best_cost := INF
	for spot in spots:
		var clamped := Vector2(clampf(spot.x, 2.0, view.size.x - size.x - 2.0), clampf(spot.y, 2.0, view.size.y - size.y - 2.0))
		var rect := Rect2(clamped, size)
		# Judged with LABEL_CLEARANCE of air around it, so it never touches what it must not cover.
		var cost := _focus_label_overlap(rect.grow(LABEL_CLEARANCE), node) + clamped.distance_to(spot) * 4.0
		if cost < best_cost - 0.01:
			best_cost = cost
			chosen = clamped
		if cost <= 0.0:
			break
	if best_cost > 0.0:
		# No free spot beside the node in a dense map: the fixed edge strip (same as the lock hint).
		_place_fixed_hint(panel, text)
		return
	panel.position = chosen.round()
	panel.visible = true
	panel.move_to_front()

# Sets the text and sizes the panel: one line when it fits max_width, else wrapped to max_width with
# the height measured from the font (a wrapped Label only reports its height a frame later, which
# cut the second line off). Returns the panel size.
func _fit_label(panel: PanelContainer, label: Label, text: String, max_width: float) -> Vector2:
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size = Vector2.ZERO
	panel.reset_size()
	var size := panel.get_combined_minimum_size()
	if size.x > max_width:
		var line := label.get_minimum_size()
		var margins := size - line
		var inner_width := maxf(40.0, max_width - margins.x)
		var font := label.get_theme_font("font")
		var font_size := label.get_theme_font_size("font_size")
		var wrapped := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner_width, font_size, -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
		var inner_height := maxf(line.y, ceilf(wrapped.y) + 2.0)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(inner_width, inner_height)
		size = Vector2(inner_width + margins.x, inner_height + margins.y)
	panel.size = size
	return size

# W2.8 (decision O-33): the hint of a lock sits on a fixed strip at the bottom edge of the map, never
# floating over the dense map (it covered locks and the Endless plaque). When the Endless plaque
# lives on that edge the strip stops short of it; it goes to the top edge only if no room is left.
func _place_fixed_hint(panel: PanelContainer, text: String) -> void:
	# Both edges are tried; the one that covers less of the map wins (the bottom on a tie).
	var bottom := _edge_strip(panel, text, true)
	var top := _edge_strip(panel, text, false)
	var chosen := bottom
	if _focus_label_overlap(top.grow(LABEL_CLEARANCE), null) < _focus_label_overlap(bottom.grow(LABEL_CLEARANCE), null) - 0.01:
		chosen = top
	# Sizing the label for the loser left its text wrapped for it: size the panel for the winner.
	var label := panel.get_node("Text") as Label
	_fit_label(panel, label, text, chosen.size.x)
	panel.position = chosen.position.round()
	panel.visible = true
	panel.move_to_front()

# The strip's rectangle on the bottom (or top) edge, in the widest free stretch of that edge.
func _edge_strip(panel: PanelContainer, text: String, at_bottom: bool) -> Rect2:
	var label := panel.get_node("Text") as Label
	var view := _map_viewport.size
	var margin := FIXED_HINT_MARGIN
	# The widest free stretch of the edge band: the Endless plaque and the earned stars / medals that
	# sit there are walls (6 dp of air each side), so the strip goes beside them, not over them.
	var band := Rect2(0.0, view.y - margin - FIXED_HINT_BAND, view.x, FIXED_HINT_BAND + margin)
	if not at_bottom:
		band = Rect2(0.0, 0.0, view.x, FIXED_HINT_BAND + margin)
	var walls: Array[Vector2] = []
	var obstacles: Array[Control] = []
	if is_instance_valid(_endless_button) and _endless_button.visible:
		obstacles.append(_endless_button)
	if is_instance_valid(_memory_button) and _memory_button.visible:
		obstacles.append(_memory_button)
	for art in _star_art:
		if is_instance_valid(art) and art.visible:
			obstacles.append(art)
	for art in _medal_art:
		if is_instance_valid(art) and art.visible:
			obstacles.append(art)
	for obstacle in obstacles:
		var box := Rect2(obstacle.position, obstacle.size).grow(LABEL_CLEARANCE)
		if box.intersects(band):
			walls.append(Vector2(box.position.x, box.end.x))
	walls.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var gap_start := margin
	var best_start := margin
	var best_width := 0.0
	for wall in walls:
		if wall.x - gap_start > best_width:
			best_start = gap_start
			best_width = wall.x - gap_start
		gap_start = maxf(gap_start, wall.y)
	if view.x - margin - gap_start > best_width:
		best_start = gap_start
		best_width = view.x - margin - gap_start
	if best_width < FIXED_HINT_MIN_WIDTH:
		best_start = margin
		best_width = view.x - 2.0 * margin
	var size := _fit_label(panel, label, text, best_width - 2.0)  # 2 dp of slack for font rounding
	var y := view.y - margin - size.y if at_bottom else margin
	return Rect2(Vector2(best_start, y), size)

# Area of `rect` over the lock rings, the pin and the other open nodes' boxes.
func _focus_label_overlap(rect: Rect2, own: Button = null) -> float:
	var area := 0.0
	var own_index := _node_buttons.find(own) if own != null else -1
	# Never over the node it describes (a clamped spot can land on it).
	if own != null:
		area += rect.intersection(Rect2(own.position, own.size)).get_area() * 4.0
	for mark_index in _lock_marks.size():
		var mark := _lock_marks[mark_index]
		if mark_index != own_index and is_instance_valid(mark) and mark.visible:
			var r := mark.size.x * LOCK_RING_FRACTION
			area += rect.intersection(Rect2(mark.position + mark.size * 0.5 - Vector2(r, r), Vector2(r, r) * 2.0)).get_area()
	if is_instance_valid(_pin) and (own == null or _node_buttons.find(own) != _pin_level - 1):
		area += rect.intersection(Rect2(_pin.position, _pin.size)).get_area()
	for b in _node_buttons:
		if b != own and not b.disabled and b.visible:
			area += rect.intersection(Rect2(b.position, b.size)).get_area()
	# The Endless plaque and the earned stars / medals are read on the map: a label never covers them.
	if is_instance_valid(_endless_button) and _endless_button != own and _endless_button.visible:
		area += rect.intersection(Rect2(_endless_button.position, _endless_button.size)).get_area()
	if is_instance_valid(_memory_button) and _memory_button != own and _memory_button.visible:
		area += rect.intersection(Rect2(_memory_button.position, _memory_button.size)).get_area()
	for art in _star_art:
		if is_instance_valid(art) and art.visible:
			area += rect.intersection(Rect2(art.position, art.size)).get_area()
	for art in _medal_art:
		if is_instance_valid(art) and art.visible:
			area += rect.intersection(Rect2(art.position, art.size)).get_area()
	return area

# Pans the map (along its pan axis only) so the focused node is fully on screen.
func _scroll_into_view(target: Control) -> void:
	var axis := _pan_axis()
	if axis < 0:
		return
	var margin := NODE_SIZE[axis]
	var rect := Rect2(target.position, target.size)
	var view := _map_viewport.size[axis]
	var shift := 0.0
	if rect.position[axis] < margin:
		shift = margin - rect.position[axis]
	elif rect.end[axis] > view - margin:
		shift = (view - margin) - rect.end[axis]
	if is_zero_approx(shift):
		return
	_fling_velocity = 0.0
	set_process(false)
	_map_position[axis] += shift
	_clamp_map_pan()
	_layout_map_at_current_offset()

# Keyboard / gamepad with nothing focused yet: the first arrow, Tab or Enter lands on the current node.
# Read in _input, before the GUI: with no focus the Viewport would send Tab to the first node instead.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse or not (event.is_action_pressed("ui_accept") or KeyFocus.is_nav(event)):
		return
	if get_viewport().gui_get_focus_owner() != null:
		return
	var current := _node_buttons[_pin_level - 1] if _pin_level >= 1 and _pin_level <= _node_buttons.size() else null
	if current == null or current.disabled:
		return
	current.grab_focus()
	get_viewport().set_input_as_handled()

func _activate(target: Control) -> void:
	var button := target as Button
	if button != null and not button.disabled:
		button.pressed.emit()

func _layout_map_at_current_offset() -> void:
	if _map_art == null:
		return
	_map_art.position = _map_position
	var cover: Panel = _map_viewport.get_node("MapStrayIconCover") as Panel
	var cover_fraction: Vector2 = cover.get_meta("map_fraction")
	var cover_size: Vector2 = cover.get_meta("map_patch_size") * _map_scale
	cover.size = cover_size
	cover.position = _map_position + cover_fraction * (MAP_SOURCE_SIZE * _map_scale) - cover_size * 0.5
	for index in LEVEL_COUNT:
		var center := _map_position + _source_center(index + 1) * _map_scale
		_node_buttons[index].position = center - NODE_SIZE * 0.5
		_star_art[index].position = center + Vector2(-STAR_SIZE.x * 0.5, NODE_SIZE.y * 0.31)
		_medal_art[index].position = center + Vector2(STAR_SIZE.x * 0.5, NODE_SIZE.y * 0.31 + (STAR_SIZE.y - MEDAL_SIZE.y) * 0.5)
		var mark := _lock_marks[index]
		if is_instance_valid(mark):
			var badge_size := Vector2.ONE * float(mark.get_meta("source_diameter")) * _map_scale
			mark.custom_minimum_size = badge_size
			mark.size = badge_size
			mark.queue_redraw()
			mark.position = center - mark.size * 0.5
	_place_pin()
	_nudge_locks_from_pin()
	_place_focus_label()
	_place_endless_button()
	_place_memory_button()

func _refresh_stars() -> void:
	for index in _star_art.size():
		var level_id := index + 1
		var earned_stars := Game.progress.get_stars(str(level_id)) if level_id <= _playable_level_count else 0
		var stars := _star_art[index]
		stars.visible = earned_stars > 0
		_medal_art[index].visible = level_id <= _playable_level_count and _has_medal(level_id)
		if earned_stars > 0:
			var star_count := clampi(earned_stars, 1, 3)
			stars.texture = UiHelpers.hud_texture("stars_%d" % star_count)
			stars.set_meta("source_path", "res://assets/ui/hud/stars_%d.png" % star_count)

func _clamp_map_pan() -> void:
	var min_x := _map_viewport.size.x - MAP_SOURCE_SIZE.x * _map_scale
	_map_position.x = clampf(_map_position.x, min_x, 0.0)
	var min_y := _map_viewport.size.y - MAP_SOURCE_SIZE.y * _map_scale
	if min_y < 0.0:
		_map_position.y = clampf(_map_position.y, min_y, 0.0)

# The axis a drag pans: X in portrait (map wider than the screen), Y on landscape screens wider than
# the art (map taller than the screen), -1 when the whole map fits.
func _pan_axis() -> int:
	var size := _map_viewport.size
	if MAP_SOURCE_SIZE.x * _map_scale > size.x + 1.0:
		return Vector2.AXIS_X
	if MAP_SOURCE_SIZE.y * _map_scale > size.y + 1.0:
		return Vector2.AXIS_Y
	return -1

func _on_level_pressed(level_id: int) -> void:
	if _launching or not _is_level_available(level_id):
		return
	_launching = true
	Game.start_level(str(level_id))

func _on_endless_pressed() -> void:
	if _launching or not Game.progress.is_endless_unlocked():
		return
	_launching = true
	Game.start_endless()

func _on_memory_pressed() -> void:
	if _launching:
		return
	_launching = true
	Game.open_memory()

func _on_back() -> void:
	if _launching:
		return
	_launching = true
	Game.go_to_menu()

# W1.2: Esc / B and the Android back (quit_on_go_back is off) take the map back to the menu.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if FinalArtReveal.route_back(self):
			return
		_on_back()
