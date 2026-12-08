extends Control

const MAP_PATH := "res://assets/ui/map/world_map.png"
const MAP_SOURCE_SIZE := Vector2(1920.0, 1080.0)
const BACK_ICON_ART := "res://assets/ui/kit/v2/icon_back.png"
const NODE_SIZE := Vector2(48.0, 48.0)
const LOCK_BADGE_SOURCE_DIAMETER := 128.0   # art box incl. the corner gems; the ring itself is ~100
# "You are here" pin: size in map-source px, gap between its tip and the node, bob amplitude (design px).
const LOCK_NEIGHBOR_FILL := 1.0    # lock box <= distance to the nearest node (adjacent boxes just touch)
const PIN_SOURCE_SIZE := Vector2(112.0, 160.0)
const PIN_NODE_RADIUS := 24.0      # source px from the node centre to the top of its painted disc (it is a flat oval)
const PIN_TIP_INSET := 0.015       # transparent margin under the painted tip, fraction of the pin height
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
static var _back_icon_texture_cache: Texture2D = null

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
	var header := PanelContainer.new()
	header.name = "MapHeader"
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom = 54.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.12, 0.10, 0.84)
	style.border_color = Color("#c49a55", 0.8)
	style.border_width_bottom = 2
	header.add_theme_stylebox_override("panel", style)
	add_child(header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	header.add_child(row)

	var back := Button.new()
	back.name = "BackButton"
	back.tooltip_text = Localizer.t("back")
	back.set_meta("label", Localizer.t("back"))
	back.set_meta("source_path", BACK_ICON_ART)
	back.custom_minimum_size = Vector2(42.0, 40.0)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		back.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var back_icon := TextureRect.new()
	back_icon.name = "BackIcon"
	back_icon.texture = _cropped_back_icon()
	back_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	back_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	back_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	back_icon.offset_left = 4.0
	back_icon.offset_top = 2.0
	back_icon.offset_right = -4.0
	back_icon.offset_bottom = -2.0
	back.add_child(back_icon)
	if back_icon.texture == null:
		back.text = "‹"
		back.add_theme_font_size_override("font_size", 28)
	back.mouse_entered.connect(func(): back_icon.modulate = Color(1.14, 1.08, 0.90))
	back.mouse_exited.connect(func(): back_icon.modulate = Color.WHITE)
	back.button_down.connect(func():
		back_icon.position.y = 1.0
		back_icon.modulate = Color(0.78, 0.78, 0.78))
	back.button_up.connect(func():
		back_icon.position.y = 0.0
		back_icon.modulate = Color(1.14, 1.08, 0.90) if back.is_hovered() else Color.WHITE)
	back.pressed.connect(_on_back)
	row.add_child(back)

	var title_stack := VBoxContainer.new()
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(title_stack)
	var title := Label.new()
	title.name = "MapTitle"
	title.text = Localizer.t("select_level")
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	title_stack.add_child(title)
	var status := Label.new()
	status.name = "MapStatus"
	status.text = "Levels 16–30 · Em breve" if Localizer.current == "pt" else "Levels 16–30 · Coming soon"
	status.add_theme_font_size_override("font_size", 9)
	status.add_theme_color_override("font_color", UiHelpers.TEXT_MUTED)
	title_stack.add_child(status)

	var total_stars := UiHelpers.symbol_label(UiHelpers.total_stars_text(), 14)
	total_stars.name = "TotalStars"
	total_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	total_stars.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total_stars.add_theme_color_override("font_color", UiHelpers.GOLD)
	row.add_child(total_stars)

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

func _cropped_back_icon() -> Texture2D:
	if _back_icon_texture_cache != null:
		return _back_icon_texture_cache
	var source := UiHelpers.hires_texture(BACK_ICON_ART)
	if source == null:
		return null
	var image := source.get_image()
	if image == null:
		return source
	if image.is_compressed():
		image.decompress()
	var threshold := 24
	var left := image.get_width()
	var top := image.get_height()
	var right := -1
	var bottom := -1
	for y in image.get_height():
		for x in image.get_width():
			if roundi(image.get_pixel(x, y).a * 255.0) <= threshold:
				continue
			left = mini(left, x)
			top = mini(top, y)
			right = maxi(right, x)
			bottom = maxi(bottom, y)
	if right < left or bottom < top:
		return source
	var crop := AtlasTexture.new()
	crop.atlas = source
	crop.region = Rect2(left, top, right - left + 1, bottom - top + 1)
	crop.filter_clip = true
	_back_icon_texture_cache = crop
	return _back_icon_texture_cache

func _is_level_available(level_id: int) -> bool:
	return level_id <= CAMPAIGN_LEVEL_COUNT and LevelLoader.level_exists(level_id) and Game.progress.is_level_unlocked(level_id)

func _node_tooltip(level_id: int) -> String:
	if level_id > CAMPAIGN_LEVEL_COUNT:
		return "%s %d · %s" % [Localizer.t("level"), level_id, "Em breve" if Localizer.current == "pt" else "Coming soon"]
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
	_map_scale = maxf(scale_x, scale_y) if portrait else minf(scale_x, scale_y)
	var displayed_size := MAP_SOURCE_SIZE * _map_scale
	if portrait:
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
	if is_instance_valid(_endless_button):
		_endless_button.position = _map_position + ENDLESS_SOURCE_CENTER * _map_scale - _endless_button.size * 0.5

func _source_center(level_id: int) -> Vector2:
	return NODE_CENTERS[level_id - 1] * MAP_SOURCE_SIZE

func _on_map_input(event: InputEvent) -> void:
	# One pointer path: mouse events (real mouse, or touch through emulate_mouse_from_touch).
	# ScreenTouch / ScreenDrag are ignored on purpose, they would double every movement.
	var pannable := _map_viewport.size.x < _map_viewport.size.y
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
			_samples.append([Time.get_ticks_msec(), event.position.x])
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
			if not pannable or absf(event.position.x - _drag_start.x) < DRAG_THRESHOLD:
				return
			# Crossing the threshold starts the pan after the slop, so the map does not jump.
			_dragging = true
			_tap_target = null
			_drag_start.x += DRAG_THRESHOLD * signf(event.position.x - _drag_start.x)
			_drag_origin = _map_position
		_map_position.x = _drag_origin.x + event.position.x - _drag_start.x
		_clamp_map_pan()
		_layout_map_at_current_offset()
		var now := Time.get_ticks_msec()
		_samples.append([now, event.position.x])
		while _samples.size() > 2 and now - int(_samples[0][0]) > FLING_SAMPLE_WINDOW_MS:
			_samples.remove_at(0)
		_map_viewport.accept_event()

func _process(delta: float) -> void:
	if absf(_fling_velocity) < FLING_MIN_SPEED:
		_fling_velocity = 0.0
		set_process(false)
		return
	var before := _map_position.x
	_map_position.x += _fling_velocity * delta
	_clamp_map_pan()
	_layout_map_at_current_offset()
	if is_equal_approx(_map_position.x, before) or _at_pan_limit():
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
	var min_x := _map_viewport.size.x - MAP_SOURCE_SIZE.x * _map_scale
	return (_map_position.x <= min_x + 0.01 and _fling_velocity < 0.0) or (_map_position.x >= -0.01 and _fling_velocity > 0.0)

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

func _on_level_pressed(level_id: int) -> void:
	if _is_level_available(level_id):
		Game.start_level(str(level_id))

func _on_endless_pressed() -> void:
	if Game.progress.is_endless_unlocked():
		Game.start_endless()

func _on_back() -> void:
	Game.go_to_menu()
