class_name VolumeRow
extends PanelContainer

# Volume row from the kit: the painted Bar_adjust track with its Regulagem handle (drag or
# tap anywhere on the bar to set the volume) and the sound glyph (muted at zero) on a light
# plate, since the glyph is dark. Tapping the glyph mutes or brings back the last volume.
# Pieces are drawn at 2x like the rest of the menu art. Shared by the Options screen and the
# in-game settings overlay; it reads and writes the volume through the Game autoload and
# tells the owner (`changed`) so it can refresh anything that shows it.

signal changed

const SLIDER_TRACK_PX := 64
const SLIDER_TRACK_WIDTH := SLIDER_TRACK_PX * 2  # 128 px design width of the track
# The pack's track has no end caps (its ends are cut straight): the minus / plus buttons overlap this many
# px of each end so the cut is never seen, and the knob travels only the visible part between them.
const END_OVERLAP := 12.0
const V2_KIT_DIR := "res://assets/ui/kit/v2/"
const V2_VOLUME_TRACK_ART := SettingsUi.TRACK_ART
const V2_VOLUME_HANDLE_ART := SettingsUi.KNOB_ART
const BUTTON_PX := 26.0  # minus / plus (taller than the 20 px track so its cut ends stay covered)
# slider_knob.png is 140x195: the TextureRect keeps its aspect inside a 14x14 box drawn at 2x, so the
# visible knob is ~20 x 28 design px centred in a 28 x 28 box.
const HANDLE_ART_WIDTH := 140.0
const HANDLE_ART_HEIGHT := 195.0
const HANDLE_BOX_SIZE := 14.0
const HANDLE_SCALE := 2.0
const HANDLE_BOX_PX := HANDLE_BOX_SIZE * HANDLE_SCALE
const HANDLE_DRAWN_WIDTH := HANDLE_BOX_PX * (HANDLE_ART_WIDTH / HANDLE_ART_HEIGHT)
const HANDLE_INSET := (HANDLE_BOX_PX - HANDLE_DRAWN_WIDTH) * 0.5
# The pack's slider_track has straight-cut ends: the knob travels the whole track (minus / plus
# buttons sit outside it). Stored as fractions of the track width.
const GROOVE_LEFT := END_OVERLAP / float(SLIDER_TRACK_WIDTH)
const GROOVE_RIGHT := 1.0 - END_OVERLAP / float(SLIDER_TRACK_WIDTH)
# A press this close (fraction of the travel) to an end snaps to 0 / 1. It also absorbs the
# float32 rounding of the input position: a click exactly on the mute boundary would
# otherwise land a hair above zero and read as "sound on" at volume ~0.
const END_SNAP := 0.02

# Looked up at call time: naming the `Game` autoload here would stop this script compiling in
# the headless test runner (autoloads are not registered while it loads suites).
var _game
# W2.1: "" drives the General level (Game.volume); "music" / "sfx" / "ambient" drive that category
# (Game.bus_volume). `with_mute` false leaves the mute glyph out (the Sound page has its own Mute
# plate), so every track there has the same width and sits centred.
var _category := ""

func _init(height: int = 42, category: String = "", with_mute: bool = true) -> void:
	_game = (Engine.get_main_loop() as SceneTree).root.get_node("Game")
	_category = category
	name = "VolumeRow" if category.is_empty() else "VolumeRow_" + category
	custom_minimum_size = Vector2(280, height)
	tooltip_text = Localizer.t("sound_label")
	var style := UiHelpers.kit_stylebox("panel_reserve", 6, 8)
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	add_theme_stylebox_override("panel", style)
	var box := HBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -int(END_OVERLAP))
	add_child(box)
	var minus := _make_step_button("MinusButton", SettingsUi.MINUS_ART, 0.0)
	var plus := _make_step_button("PlusButton", SettingsUi.PLUS_ART, 1.0)
	minus.z_index = 1  # above the track ends they overlap
	plus.z_index = 1
	box.add_child(minus)
	box.add_child(_make_slider())
	box.add_child(plus)
	if not with_mute or not _category.is_empty():
		return
	var spacer := Control.new()  # undoes the negative separation between the plus and the glyph (+4 px)
	spacer.custom_minimum_size = Vector2(END_OVERLAP * 2.0 + 4.0, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	var mute := _make_kit_icon_button("SoundButton", _sound_icon_name(), _on_toggle_sound)
	mute.tooltip_text = Localizer.t("sound_label")
	box.add_child(mute)

func category() -> String:
	return _category

# The level this row shows: General (with its mute) or one category.
func _value() -> float:
	return float(_game.volume()) if _category.is_empty() else float(_game.bus_volume(_category))

func _set_value(value: float, persist: bool) -> void:
	if _category.is_empty():
		_game.set_volume(value, persist)
	else:
		_game.set_bus_volume(_category, value, persist)

func _sound_icon_name() -> String:
	return "icon_sound_on" if _game.sound_enabled() else "icon_sound_off"

# The glyph: the pack's music_on / music_off (kit icons when the pack is missing).
func _sound_texture() -> Texture2D:
	var path := SettingsUi.MUSIC_ON_ART if _game.sound_enabled() else SettingsUi.MUSIC_OFF_ART
	var tex := UiHelpers.hires_texture(path)
	if tex != null:
		return tex
	return UiHelpers.kit_texture(_sound_icon_name())

# Minus / plus: the volume goes to its end (the old painted '-' / '+' did the same on tap).
func _make_step_button(node_name: String, art: String, target: float) -> TextureButton:
	var btn := TextureButton.new()
	btn.name = node_name
	btn.texture_normal = UiHelpers.hires_texture(art)
	btn.set_meta("source_path", art)
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.custom_minimum_size = Vector2(BUTTON_PX, BUTTON_PX)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.tooltip_text = Localizer.t("sound_label")
	btn.pressed.connect(func():
		_set_value(target, true)
		_sync())
	btn.button_down.connect(func(): btn.modulate = Color(0.8, 0.8, 0.8))
	btn.button_up.connect(func(): btn.modulate = Color.WHITE)
	return btn

func _make_kit_icon_button(node_name: String, kit_name: String, callback: Callable) -> TextureButton:
	var btn := TextureButton.new()
	btn.name = node_name
	btn.texture_normal = _sound_texture()
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.custom_minimum_size = Vector2(32, 32)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(callback)
	btn.button_down.connect(func(): btn.modulate = Color(0.8, 0.8, 0.8))
	btn.button_up.connect(func(): btn.modulate = Color.WHITE)
	return btn

# The kit's 48 px bar is stretched to SLIDER_TRACK_PX keeping its rounded ends (9-slice),
# then drawn at 2x; the handle slides from the left end (muted) to the right end (full).
func _make_slider() -> Control:
	var slider := Control.new()
	slider.name = "VolumeSlider"
	slider.custom_minimum_size = Vector2(SLIDER_TRACK_PX * 2, 32)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.mouse_filter = Control.MOUSE_FILTER_STOP
	slider.tooltip_text = Localizer.t("sound_label")
	var track_texture := UiHelpers.hires_texture(V2_VOLUME_TRACK_ART)
	var bar: Control
	if track_texture != null:
		# The pack's track (ends cut straight) is stretched whole, at its own aspect, centred on the row.
		var track_h := float(SLIDER_TRACK_WIDTH) * float(track_texture.get_height()) / float(maxi(1, track_texture.get_width()))
		var v2_bar := TextureRect.new()
		v2_bar.texture = track_texture
		v2_bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		v2_bar.stretch_mode = TextureRect.STRETCH_SCALE
		v2_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		v2_bar.size = Vector2(float(SLIDER_TRACK_WIDTH), track_h)
		v2_bar.position = Vector2(0.0, (32.0 - track_h) * 0.5)
		v2_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v2_bar.set_meta("source_path", V2_VOLUME_TRACK_ART)
		bar = v2_bar
	else:
		var fallback_bar := Panel.new()
		var fallback_style := StyleBoxFlat.new()
		fallback_style.bg_color = Color("#5a4130")
		fallback_style.set_corner_radius_all(8)
		fallback_bar.add_theme_stylebox_override("panel", fallback_style)
		fallback_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar = fallback_bar
	bar.name = "Track"
	if track_texture == null:
		bar.size = Vector2(SLIDER_TRACK_PX * 2.0, 32.0)
	slider.add_child(bar)
	var handle := TextureRect.new()
	handle.name = "Handle"
	var handle_texture := UiHelpers.hires_texture(V2_VOLUME_HANDLE_ART)
	if handle_texture == null:
		handle_texture = UiHelpers.kit_texture("icon_accept")
		handle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		handle.set_meta("source_path", V2_VOLUME_HANDLE_ART)
		handle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	handle.texture = handle_texture
	handle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	handle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	handle.size = Vector2(HANDLE_BOX_SIZE, HANDLE_BOX_SIZE)
	handle.scale = Vector2(HANDLE_SCALE, HANDLE_SCALE)
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	handle.position = Vector2(_handle_x(_value()), 0)
	slider.add_child(handle)
	slider.gui_input.connect(_on_slider_input)
	return slider

# --- Value <-> position mapping (pure, so the headless suite can check it) --------------

static func groove_left_px() -> float:
	return float(SLIDER_TRACK_WIDTH) * GROOVE_LEFT

static func groove_right_px() -> float:
	return float(SLIDER_TRACK_WIDTH) * GROOVE_RIGHT

# Box position (slider px) of the handle for a volume. The VISIBLE handle travels only
# inside the groove: at 0 its left edge sits at the groove's left end, at 1 its right edge
# sits at the groove's right end (HANDLE_INSET keeps the transparent box overhang out).
static func handle_left_for(value: float) -> float:
	var travel := maxf(0.0, groove_right_px() - groove_left_px() - HANDLE_DRAWN_WIDTH)
	var drawn_left := groove_left_px() + clampf(value, 0.0, 1.0) * travel
	return drawn_left - HANDLE_INSET

# Volume for a click/drag x inside the slider: the handle is centred under the pointer.
# Presses on the painted '-' / '+' (outside the groove) clamp to 0 / 1, and a press within
# END_SNAP of an end snaps to it so mute/full are stable.
static func value_for_x(x: float) -> float:
	var travel := maxf(0.0001, groove_right_px() - groove_left_px() - HANDLE_DRAWN_WIDTH)
	var drawn_centre := groove_left_px() + HANDLE_DRAWN_WIDTH * 0.5
	var value := clampf((x - drawn_centre) / travel, 0.0, 1.0)
	if value <= END_SNAP:
		return 0.0
	if value >= 1.0 - END_SNAP:
		return 1.0
	return value

# Left edge of the handle's box (slider px) for a volume.
func _handle_x(value: float) -> float:
	return handle_left_for(value)

func _on_slider_input(event: InputEvent) -> void:
	var drag: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	var press: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if not drag and not press:
		return
	var value := value_for_x(event.position.x)
	# Save only when the finger lifts; while dragging just move the handle and the glyph.
	var released: bool = press and not event.pressed
	_set_value(value, released)
	_sync()

func _on_toggle_sound() -> void:
	_game.set_sound(not _game.sound_enabled())
	_sync()

# Moves the handle and the glyph to the current volume.
func _sync() -> void:
	var handle := find_child("Handle", true, false) as Control
	if handle != null:
		handle.position.x = _handle_x(_value())
	var mute := find_child("SoundButton", true, false) as TextureButton
	if mute != null:
		mute.texture_normal = _sound_texture()
	changed.emit()
