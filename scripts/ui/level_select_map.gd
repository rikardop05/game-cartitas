extends Control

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
const ENDLESS_SOURCE_CENTER := Vector2(1759.0, 269.0)
const LEVEL_COUNT := 30
const CAMPAIGN_LEVEL_COUNT := 15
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
var _node_buttons: Array[Button] = []
var _star_art: Array[TextureRect] = []
var _lock_marks: Array[Control] = []
var _pin: Control = null          # "you are here" marker; _pin_bob is its floating child
var _pin_bob: Control = null
var _pin_level := 1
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

func _ready() -> void:
	set_process(false)
	theme = UiHelpers.warm_theme()
	_build_scene()
	resized.connect(_layout_map)
	call_deferred("_layout_map")

func _build_scene() -> void:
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
		button.focus_mode = Control.FOCUS_ALL
		# Pointer input is read once by the map (tap vs drag); the node itself stays keyboard-activatable.
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		button.add_theme_font_size_override("font_size", 1)
		button.disabled = not _is_level_available(level_id)
		if not button.disabled:
			button.pressed.connect(_on_level_pressed.bind(level_id))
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

		var lock_mark: Control = null
		if button.disabled:
			lock_mark = _make_lock_mark("LockedLevel%02d" % level_id, Vector2.ONE * _lock_diameter(level_id), MapArt.theme_for_level(level_id))
			lock_mark.set_meta("source_diameter", _lock_diameter(level_id))
			_map_viewport.add_child(lock_mark)
		_lock_marks.append(lock_mark)

	_make_pin()
	_endless_button = _make_endless_button()
	_map_viewport.add_child(_endless_button)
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
	_layout_header()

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
	var status := Label.new()
	status.name = "MapStatus"
	status.text = Localizer.t("map_more_levels")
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
	button.tooltip_text = Localizer.t("endless_tip") if Game.progress.is_endless_unlocked() else (
		"%s %s" % [Localizer.t("endless"), Localizer.t("endless_locked") % ProgressManager.endless_unlock_level()])
	button.disabled = not Game.progress.is_endless_unlocked()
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
	_pin_level = clampi(Game.progress.get_unlocked_level(), 1, CAMPAIGN_LEVEL_COUNT)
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
# show beside it (the rule is geometric: any lock touching the pin's box, never a given level).
func _nudge_locks_from_pin() -> void:
	if not is_instance_valid(_pin):
		return
	var rect := Rect2(_pin.position, _pin.size)
	for mark in _lock_marks:
		if not is_instance_valid(mark):
			continue
		var center := mark.position + mark.size * 0.5
		var radius := mark.size.x * LOCK_RING_FRACTION
		var nearest := Vector2(clampf(center.x, rect.position.x, rect.end.x), clampf(center.y, rect.position.y, rect.end.y))
		if nearest.distance_to(center) >= radius + PIN_LOCK_GAP:
			continue
		var shift := 0.0
		if center.x >= rect.get_center().x:
			shift = rect.end.x + radius + PIN_LOCK_GAP - center.x
		else:
			shift = rect.position.x - radius - PIN_LOCK_GAP - center.x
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
	return level_id <= CAMPAIGN_LEVEL_COUNT and LevelLoader.level_exists(level_id) and Game.progress.is_level_unlocked(level_id)

func _node_tooltip(level_id: int) -> String:
	if level_id > CAMPAIGN_LEVEL_COUNT:
		return "%s %d · %s" % [Localizer.t("level"), level_id, Localizer.t("coming_soon")]
	if not Game.progress.is_level_unlocked(level_id):
		return "%s %d · %s" % [Localizer.t("level"), level_id, Localizer.t("locked")]
	return "%s %d · %d ★" % [Localizer.t("level"), level_id, Game.progress.get_stars(str(level_id))]

func _layout_map() -> void:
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
		var wide_focus := _source_center(clampi(Game.progress.get_unlocked_level(), 1, CAMPAIGN_LEVEL_COUNT))
		_map_position = Vector2(
			(viewport_size.x - displayed_size.x) * 0.5,
			clampf(viewport_size.y * 0.5 - wide_focus.y * _map_scale, viewport_size.y - displayed_size.y, 0.0))
	elif portrait:
		var focus_id := clampi(Game.progress.get_unlocked_level(), 1, CAMPAIGN_LEVEL_COUNT)
		var focus_center := _source_center(focus_id)
		_map_position = Vector2(
			clampf(viewport_size.x * 0.5 - focus_center.x * _map_scale, viewport_size.x - displayed_size.x, 0.0),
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
		var mark := _lock_marks[index]
		if is_instance_valid(mark):
			var badge_size := Vector2.ONE * float(mark.get_meta("source_diameter")) * _map_scale
			mark.custom_minimum_size = badge_size
			mark.size = badge_size
			mark.queue_redraw()
			mark.position = center - mark.size * 0.5
	_place_pin()
	_nudge_locks_from_pin()
	if is_instance_valid(_endless_button):
		_endless_button.position = _map_position + ENDLESS_SOURCE_CENTER * _map_scale - _endless_button.size * 0.5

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
			_tap_target = null
			_map_viewport.accept_event()
	elif event is InputEventMouseMotion and _drag_active:
		if not _dragging:
			if not pannable or absf(event.position[a] - _drag_start[a]) < DRAG_THRESHOLD:
				return
			# Crossing the threshold starts the pan after the slop, so the map does not jump.
			_dragging = true
			_tap_target = null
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
	return best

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
		var mark := _lock_marks[index]
		if is_instance_valid(mark):
			var badge_size := Vector2.ONE * float(mark.get_meta("source_diameter")) * _map_scale
			mark.custom_minimum_size = badge_size
			mark.size = badge_size
			mark.queue_redraw()
			mark.position = center - mark.size * 0.5
	_place_pin()
	_nudge_locks_from_pin()
	if is_instance_valid(_endless_button):
		_endless_button.position = _map_position + ENDLESS_SOURCE_CENTER * _map_scale - _endless_button.size * 0.5

func _refresh_stars() -> void:
	for index in _star_art.size():
		var level_id := index + 1
		var earned_stars := Game.progress.get_stars(str(level_id)) if level_id <= CAMPAIGN_LEVEL_COUNT else 0
		var stars := _star_art[index]
		stars.visible = earned_stars > 0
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
	if _is_level_available(level_id):
		Game.start_level(str(level_id))

func _on_endless_pressed() -> void:
	if Game.progress.is_endless_unlocked():
		Game.start_endless()

func _on_back() -> void:
	Game.go_to_menu()
