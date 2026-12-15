extends Control

enum Screen { MENU, OPTIONS, HELP }

# Same warm palette as the level screen, so menu and game read as one product.
const SafeArea := preload("res://scripts/ui/safe_area.gd")
const UiTypography := preload("res://scripts/ui/ui_typography.gd")
const WARM_BACKGROUND := UiHelpers.WARM_BACKGROUND
const TEXT_MUTED := UiHelpers.TEXT_MUTED
const GOLD := UiHelpers.GOLD

# The v2 art kit carries the whole menu now. Its painted banners are ~3.44:1, so the
# button box matches that ratio exactly and is drawn with linear filtering + mipmaps.
const V2_DIR := "res://assets/ui/kit/v2/"
const MENU_BUTTON_SIZE := Vector2(190, 55)
const MENU_BUTTON_ASPECT := 1130.0 / 330.0
const MENU_BUTTON_HEIGHT_LANDSCAPE := 42.0
const MENU_BUTTON_ART := {
	"play": "Iniciar).png",
	"options": "Opcoes_.png",
	"quit": "sair_.png",
}
# English plates: "NEW GAME" and "EXIT" are the ones the end panel uses; "OPTIONS" is Options_en.png.
const MENU_BUTTON_ART_EN := {"play": "Layer 3.png", "options": "Options_en.png", "quit": "Layer 1.png"}
const MENU_ICON_SIZE := 36.0
const CONTINUE_ART := {"pt": "Continuar_.png", "en": "Layer 2.png"}

# Portrait stacks logo, plaque and stars with fixed gaps; landscape pins the logo/stars
# to the top-left and the plaque to the right.
const MENU_GAP_LOGO := 10.0
const MENU_GAP_STARS := 6.0
const MENU_EDGE := 14.0
const STARS_BAND := 22.0
const LANDSCAPE_MARGIN := 6.0

# Portrait, from the user's reference print (08/12), all as fractions of the sign so they hold on every
# height: the logo is LOGO_WIDTH_SHARE_PORTRAIT of the sign's art width; its base (ribbon, leaves, the
# crown's diamond) covers ~3/4 of the sign's top stone band, i.e. it overlaps the sign by
# LOGO_OVERLAP_SHARE_PORTRAIT of the sign's height; the menu plates are MENU_BUTTON_WIDTH_SHARE_PORTRAIT
# of the sign's width (~0.63 of the pillar-to-pillar stone).
const LOGO_WIDTH_SHARE_PORTRAIT := 0.83
const LOGO_OVERLAP_SHARE_PORTRAIT := 0.157
const MENU_BUTTON_WIDTH_SHARE_PORTRAIT := 0.535

# Landscape tuning (hand-adjusted in the editor at 1280x720 = 640x360 logical px), kept as
# fractions of the board so it holds on other window sizes.
const LOGO_SCALE_LANDSCAPE := 1.35
const LOGO_CENTER_SHIFT_LANDSCAPE := -2.7
const LOGO_RISE_LANDSCAPE := 16.2 # logo top sits this far above the sign's visible top (y = 10 at 640x360)
const BOARD_TRIM_LANDSCAPE := 0.0911
const BOARD_TILT_DEG_LANDSCAPE := 0.3
const PANEL_DROP_LANDSCAPE := 0.0598

# v2 menu boards: the tall stone/banner board in portrait and the square three-slot
# wooden board in landscape. The rectangles below are the safe button areas (fractions
# of each art), so the plates sit on stone/wood and never over the carved frames.
const BOARDS := {
	"portrait": {
		"art": "panel_menu_board.png",
		"aspect": 1134.0 / 1387.0,
		"art_top": 8.0 / 1387.0,
		"art_bottom": 1234.0 / 1387.0,
		"art_left": 15.0 / 1134.0,
		"art_right": 1118.0 / 1134.0,
		# The whole dark slate between the pillars (y 0.197-0.807 of the art), less a small margin, so
		# four reference-size plates fit.
		"stone": Rect2(0.216, 0.205, 0.570, 0.575),
	},
	"landscape": {
		"art": "panel_menu_board.png",
		"aspect": 1134.0 / 1387.0,
		"art_top": 8.0 / 1387.0,
		"art_bottom": 1234.0 / 1387.0,
		"art_left": 15.0 / 1134.0,
		"art_right": 1118.0 / 1134.0,
		"stone": Rect2(0.216, 0.216, 0.570, 0.508),
	},
}
const BOARD_SHADOW_OFFSET := Vector2(0, 10)
const BOARD_SHADOW_SCALE := 1.012

# Options screen and help overlay art.
const OPTIONS_TITLE_ART := {"pt": "config_2.png", "en": "Configu.png"}
const GEAR_ART := "Config_Icon.png"
const HELP_ART := "interrog.png"
const VOLUME_HANDLE_ART := "Regulagem_botton.png"
# New Atele additions: the Options overlay frame, its row plates and the confirm/close badges.
const OPTIONS_PANEL_ART := "panel_options.png"
const OPTIONS_PANEL_ASPECT := 1227.0 / 1202.0
const OPTIONS_TITLE_HEIGHT_LANDSCAPE := 38.0
const OPTIONS_TITLE_HEIGHT_PORTRAIT := 46.0
const OPTIONS_TITLE_MAX_WIDTH := 280.0  # portrait panel body is ~290 px after the Note9 margin correction
const CONFIG_ROW_ART :=["config_row_1.png", "config_row_2.png", "config_row_3.png"]
const ACCEPT_V2_ART := "icon_accept_v2.png"
const CLOSE_V2_ART := "icon_close_v2.png"

# Branding shown over the selected menu painting.
const LOGO_ART := "res://assets/ui/branding/logo_claw_and_crown.png"
const BACK_ICON_ART := "res://assets/ui/kit/v2/icon_back.png"
const LOGO_HEIGHT_LANDSCAPE := 84.0
const LOGO_HEIGHT_PORTRAIT := 92.0
const MENU_BACKGROUNDS: Array[Dictionary] = [
	# Every supplied scene has at least one painted character, so separate character sprites stay off.
	{"path": "res://assets/ui/menu_backgrounds/menu_bg_harbor.png", "show_heroes": false, "mirror": true},
	{"path": "res://assets/ui/menu_backgrounds/menu_bg_training.png", "show_heroes": false, "mirror": true},
	{"path": "res://assets/ui/menu_backgrounds/menu_bg_cathedral.png", "show_heroes": false},
	{"path": "res://assets/ui/menu_backgrounds/menu_bg_library.png", "show_heroes": false, "mirror": true},
	{"path": "res://assets/ui/menu_backgrounds/menu_bg_castle.png", "show_heroes": false},
	{"path": "res://assets/ui/menu_backgrounds/menu_bg_forest.png", "show_heroes": false, "mirror": true},
]
static var _session_menu_background := ""
static var _back_icon_texture_cache: Texture2D = null

# Parallax kept in logical pixels: the far background moves least, the sign a bit more and the
# title/buttons column the most. The layers are shifted as whole containers, never per button.
# The strength was reduced ~30% so the menu reads as gentle depth instead of sliding around.
const PARALLAX_BG := Vector2(2.8, 2.1)
const PARALLAX_BOARD := Vector2(6.3, 4.2)
const PARALLAX_CONTENT := Vector2(8.4, 5.6)
const PARALLAX_LERP := 6.0
const PARALLAX_BLEED := 12.0

var _screen: Screen = Screen.MENU
var _reset_armed := false
# W2.1: the Options panel shows its Sound page (volume per category) instead of the main rows.
var _sound_page := false
# W2.10 (PC only): the Options panel shows its Display page (mode, window, monitor, VSync, FPS).
var _display_page := false
var _bg_layer: Control
var _board_layer: Control
var _hero: TextureRect
var _hero_secondary: TextureRect
var _board: TextureRect
var _board_shadow: TextureRect
var _content: Control
var _logo: Control
var _panel: Control
var _stars: Label
var _menu_buttons: Array[Button] = []
var _menu_icons: Array[Control] = []
var _content_base := Vector2.ZERO
var _pointer := Vector2.ZERO
var _pointer_goal := Vector2.ZERO
var _manual_pointer := false
var _prefer_device_tilt_for_testing := false
var _clock := 0.0
var _resize_queued := false
var _menu_background_path := ""
var _menu_background_show_heroes := false
var prewarm_only := false
var prewarm_complete := false
var _snap_controls_before := true

# The parallax layers move by fractions of a design pixel per frame. With the viewport's
# snap-controls-to-pixels on (default) Godot rounds each Control to a whole pixel and the
# parallax advances in a few visible steps instead of smoothly. This runs on EVERY enter: the
# loading screen pre-warms the menu, removes it and adds it to the root again, and _exit_tree
# restores the flag in between, so setting it only in _ready would leave the first menu snapped.
func _enter_tree() -> void:
	_snap_controls_before = get_viewport().gui_snap_controls_to_pixels
	get_viewport().gui_snap_controls_to_pixels = false

func _ready() -> void:
	theme = UiHelpers.warm_theme()
	DeviceTiltService.availability_changed.connect(_on_device_tilt_availability_changed)
	_menu_background_path = _pick_session_menu_background()
	resized.connect(_on_viewport_resized)
	_build()
	if prewarm_only:
		prewarm_complete = true
		return
	var audio := Audio
	if audio != null:
		audio.play_menu(self)
	call_deferred("_show_pending_final_art")

func finish_prewarm() -> void:
	if not prewarm_only or not prewarm_complete:
		return
	prewarm_only = false
	var audio := Audio
	if audio != null:
		audio.play_menu(self)
	call_deferred("_show_pending_final_art")

# Earned final art whose reveal never played (skipped win, migrated save): show it here once.
func _show_pending_final_art() -> void:
	if not prewarm_only:
		FinalArtReveal.show_pending(self, Game)

# Menu music fades out here, but only if no other scene has claimed the audio already.
func _exit_tree() -> void:
	var viewport := get_viewport()
	if viewport != null:
		viewport.gui_snap_controls_to_pixels = _snap_controls_before
	var audio := Audio
	if audio != null:
		audio.release(self)

func _process(delta: float) -> void:
	if _content == null:
		return
	_clock += delta
	if not _manual_pointer:
		var tilt_available := Game.gyro_parallax_enabled() and DeviceTiltService.is_available()
		if tilt_available and (OS.get_name() == "Android" or _prefer_device_tilt_for_testing or not _is_mouse_driving()):
			_pointer_goal = DeviceTiltService.tilt()
		else:
			_pointer_goal = _mouse_pointer()
	# Frame-rate independent smoothing; snap the last sub-pixel so the menu never trembles.
	_pointer = _pointer.lerp(_pointer_goal, 1.0 - exp(-PARALLAX_LERP * delta))
	if _pointer.distance_squared_to(_pointer_goal) < 0.000001:
		_pointer = _pointer_goal
	var bob := sin(_clock * 0.85) * 2.0
	var tilt := sin(_clock * 0.6) * 0.007
	if is_instance_valid(_bg_layer):
		_bg_layer.position = Vector2(-PARALLAX_BLEED, -PARALLAX_BLEED) - _pointer * PARALLAX_BG
	if is_instance_valid(_board_layer):
		_board_layer.position = Vector2(0, bob) - _pointer * PARALLAX_BOARD
	if is_instance_valid(_board):
		_board.rotation = tilt
	if is_instance_valid(_board_shadow):
		_board_shadow.rotation = tilt
	_content.position = _content_base - _pointer * PARALLAX_CONTENT

# Drives the layered parallax directly (used by the visual check instead of a real mouse):
# -1..1 per axis, smoothed by _process like the pointer.
func set_parallax(value: Vector2) -> void:
	_manual_pointer = true
	_pointer = value.limit_length(1.0)
	_pointer_goal = _pointer

func set_device_tilt_priority_for_testing(prefer: bool) -> void:
	_prefer_device_tilt_for_testing = prefer
	_manual_pointer = false

func _is_mouse_driving() -> bool:
	var window := get_window()
	if window == null or not window.has_focus():
		return false
	return Rect2i(window.position, window.size).has_point(DisplayServer.mouse_get_position())

func _mouse_pointer() -> Vector2:
	var window := get_window()
	if window == null or not window.has_focus():
		return Vector2.ZERO
	var cursor := DisplayServer.mouse_get_position()
	if not Rect2i(window.position, window.size).has_point(cursor):
		return Vector2.ZERO
	var rel := Vector2(cursor - window.position) / Vector2(window.size)
	return (rel * 2.0 - Vector2.ONE).limit_length(1.0)

func _build() -> void:
	_bg_layer = null
	_board_layer = null
	_hero = null
	_hero_secondary = null
	_board = null
	_board_shadow = null
	_content = null
	_logo = null
	_panel = null
	_stars = null
	_menu_buttons.clear()
	_menu_icons.clear()
	# Reset the parallax on every rebuild: coming back from Options must not inherit
	# the pointer/offset of the screen that was just torn down. Keep the manual test
	# hook state so a scripted set_parallax() stays stable across the rebuild.
	_pointer = Vector2.ZERO
	_pointer_goal = Vector2.ZERO
	_content_base = Vector2.ZERO
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if _screen == Screen.MENU:
		_build_menu()
	else:
		var background_path := _menu_background_path if _screen == Screen.OPTIONS else ""
		var background := UiHelpers.make_background(_landscape(), 0, background_path)
		_apply_menu_background_mirror(background)
		if _screen == Screen.OPTIONS:
			# Options is an overlay on the menu's already-picked painting, not a new scene.
			background.material = null
		add_child(background)
		if _screen == Screen.OPTIONS:
			AmbientLayer.attach(self, background_path, background)
		match _screen:
			Screen.HELP:
				_build_help()
			_:
				_build_options()
	_connect_click_sounds(self)

# Every button of the menu screens (main menu, Level selector, Options) clicks. Connected once
# per rebuild: the nodes are recreated each time, so nothing is connected twice.
func _connect_click_sounds(node: Node) -> void:
	for child in node.get_children():
		if child is BaseButton:
			(child as BaseButton).pressed.connect(_play_click)
		_connect_click_sounds(child)

func _play_click() -> void:
	var audio := Audio
	if audio != null:
		audio.play_ui_click()

func _landscape() -> bool:
	var viewport_size := get_viewport_rect().size
	return viewport_size.x >= viewport_size.y

func _has_progress() -> bool:
	return Game.progress != null and (
		Game.progress.total_stars() > 0
		or Game.progress.get_unlocked_level() > 1
		or Game.progress.endless_best > 0)

# Pick one of the six delivered paintings once per application session. The stored
# zero-based index points at the image currently shown, so the next launch advances.
func _pick_session_menu_background() -> String:
	if not _session_menu_background.is_empty():
		var session_spec := _menu_background_spec(_session_menu_background)
		_menu_background_show_heroes = bool(session_spec.get("show_heroes", false))
		return _session_menu_background
	var previous := int(Game.settings.get("menu_bg_index", -1))
	var next_index := posmod(previous + 1, MENU_BACKGROUNDS.size())
	var selected: Dictionary = MENU_BACKGROUNDS[next_index]
	_session_menu_background = str(selected["path"])
	_menu_background_show_heroes = bool(selected["show_heroes"])
	Game.settings["menu_bg_index"] = next_index
	Game.save_progress()
	return _session_menu_background

func _menu_background_spec(path: String) -> Dictionary:
	for spec in MENU_BACKGROUNDS:
		if str(spec["path"]) == path:
			return spec
	return {}

func _apply_menu_background_mirror(background: Control) -> void:
	var texture_rect := background as TextureRect
	if texture_rect != null:
		texture_rect.flip_h = _landscape() and bool(
			_menu_background_spec(_menu_background_path).get("mirror", false))

func _on_viewport_resized() -> void:
	if _resize_queued or not is_inside_tree():
		return
	_resize_queued = true
	call_deferred("_relayout_after_resize")

func _relayout_after_resize() -> void:
	# Deferred: the menu may already have left the tree (a scene change right after a resize), and
	# then get_tree() is null. Check before each wait.
	for i in 2:
		if not is_inside_tree():
			_resize_queued = false
			return
		await get_tree().process_frame
	_resize_queued = false
	if is_inside_tree():
		_build()

# W3.7: the Quit plate exists only on desktop. `mobile_override` lets tests force a platform
# (-1 = the real OS, 0 = desktop, 1 = mobile).
static var mobile_override := -1

static func _is_mobile() -> bool:
	if mobile_override >= 0:
		return mobile_override == 1
	return OS.has_feature("mobile")

func _quit_available() -> bool:
	return not _is_mobile()

func _build_menu() -> void:
	var landscape := _landscape()

	_bg_layer = Control.new()
	_bg_layer.name = "BackgroundLayer"
	_bg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_layer.offset_left = -PARALLAX_BLEED
	_bg_layer.offset_top = -PARALLAX_BLEED
	_bg_layer.offset_right = PARALLAX_BLEED
	_bg_layer.offset_bottom = PARALLAX_BLEED
	_bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_layer)
	var background := UiHelpers.make_background(landscape, 0, _menu_background_path)
	_apply_menu_background_mirror(background)
	# The painted menu scenes already have their own legibility; avoid the gameplay
	# background filter's fullscreen samples while moving the parallax layers.
	background.material = null
	_bg_layer.add_child(background)
	# Ambient weather (leaves, wind, small particles) of this painting, right after it so it rides
	# the background's parallax and stays behind the sign, logo and buttons.
	AmbientLayer.attach(_bg_layer, _menu_background_path, background)

	_board_layer = Control.new()
	_board_layer.name = "BoardLayer"
	_board_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board_layer)
	_make_menu_board()

	_content = Control.new()
	_content.name = "MenuContent"
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	# The hero is in front of the sign in portrait (z=1); content stays above it (z=2).
	_content.z_index = 2
	add_child(_content)
	_content_base = Vector2.ZERO
	_content.position = _content_base
	# Absolute layout everywhere: the sign, the logo, the buttons and the stars are placed
	# by _layout_board() once the button sizes are known, so the logo can never slide over
	# the plaque in one orientation and the hero never covers the buttons in the other.
	_logo = _make_logo(landscape)
	_content.add_child(_logo)
	_panel = _make_menu_panel()
	_content.add_child(_panel)
	_stars = _make_total_stars(16)
	if landscape:
		_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(_stars)
	# v2 shortcuts: the gear opens Options and the "?" opens the help overlay.
	_menu_icons.clear()
	_menu_icons.append(_make_collection_button())
	_menu_icons.append(_make_v2_icon_button("ConfigButton", GEAR_ART, Localizer.t("options"), _on_options))
	_menu_icons.append(_make_v2_icon_button("HelpButton", HELP_ART, Localizer.t("help"), _on_help))
	for icon in _menu_icons:
		_content.add_child(icon)
	_layout_after_frame()

# Small painted v2 icon (gear/settings, question mark/help) used as a menu shortcut.
func _make_v2_icon_button(node_name: String, art_name: String, label: String, callback: Callable, art_path: String = "") -> TextureButton:
	var btn := TextureButton.new()
	btn.name = node_name
	# `art_path` (a full res:// path) is for icons that live outside the v2 kit folder.
	if art_path != "":
		btn.texture_normal = UiHelpers.hires_texture(art_path) if ResourceLoader.exists(art_path) else null
		btn.set_meta("source_path", art_path)
	else:
		btn.texture_normal = _v2_texture(art_name)
		btn.set_meta("source_path", V2_DIR + art_name)
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.custom_minimum_size = Vector2(MENU_ICON_SIZE, MENU_ICON_SIZE)
	btn.size = Vector2(MENU_ICON_SIZE, MENU_ICON_SIZE)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.tooltip_text = label
	btn.set_meta("label", label)
	btn.pressed.connect(callback)
	btn.button_down.connect(func(): btn.modulate = Color(0.82, 0.82, 0.82))
	btn.button_up.connect(func(): btn.modulate = Color.WHITE)
	btn.mouse_entered.connect(func(): btn.modulate = Color(1.12, 1.12, 1.12))
	btn.mouse_exited.connect(func(): btn.modulate = Color.WHITE)
	return btn

# Hero Card Collection shortcut: the golden trophy icon (assets/ui/icons/collection_trophy.png), and a
# red dot while the Collection holds a card the player has not seen.
const COLLECTION_ICON_ART := "res://assets/ui/icons/collection_trophy.png"

func _make_collection_button() -> TextureButton:
	var label := Localizer.t("menu_collection")
	var btn := _make_v2_icon_button("CollectionButton", "", label, _on_collection, COLLECTION_ICON_ART)
	var dot := Panel.new()
	dot.name = "UnseenBadge"
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -9.0
	dot.offset_right = 3.0
	dot.offset_top = -3.0
	dot.offset_bottom = 9.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#d9402e")
	style.border_color = Color("#ffe9a8")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	dot.add_theme_stylebox_override("panel", style)
	dot.visible = Game.progress.has_unseen()
	btn.add_child(dot)
	return btn

func _on_collection() -> void:
	# Deferred like _on_play: the click sound (connected after this callback) still needs the tree.
	Game.call_deferred("open_collection", "", "menu")

# Loads a texture straight from the v2 kit (mipmapped/cached), or null when missing.
func _v2_texture(art_name: String) -> Texture2D:
	var path := V2_DIR + art_name
	if not ResourceLoader.exists(path):
		return null
	return UiHelpers.hires_texture(path)

func _make_menu_panel() -> Control:
	var panel := Control.new()
	panel.name = "MenuPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_buttons.clear()
	if _has_progress():
		var locale := "pt" if Localizer.current == "pt" else "en"
		_menu_buttons.append(_make_menu_button(
			"ContinueButton", "continue", str(CONTINUE_ART[locale]), _on_continue))
	_menu_buttons.append(_make_menu_button("PlayButton", "play", MENU_BUTTON_ART["play"], _on_play))
	_menu_buttons.append(_make_menu_button("OptionsButton", "options", MENU_BUTTON_ART["options"], _on_options))
	# W3.7: Quit is a desktop convention; on Android/iOS the system closes the app.
	if _quit_available():
		_menu_buttons.append(_make_menu_button("QuitButton", "quit", MENU_BUTTON_ART["quit"], _on_quit))
	for btn in _menu_buttons:
		panel.add_child(btn)
	return panel

func _make_total_stars(font_size: int) -> Label:
	var total_stars := UiHelpers.symbol_label(UiHelpers.total_stars_text(), font_size)
	total_stars.name = "TotalStars"
	total_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total_stars.add_theme_color_override("font_color", GOLD)
	return total_stars

# Painted Claw & Crown logo in the old title slot: intrinsic aspect, centred, and
# never wider than the sign it sits over. Falls back to the localized title if the
# art is missing so the menu still reads.
func _make_logo(landscape: bool) -> Control:
	var texture := UiHelpers.hires_texture(LOGO_ART)
	if texture == null:
		var title := Label.new()
		title.name = "Logo"
		title.text = Localizer.t("title")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 30 if landscape else 34)
		title.custom_minimum_size = Vector2(240.0, 44.0 if landscape else 52.0)
		return title
	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.texture = texture
	logo.set_meta("source_path", LOGO_ART)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var height := LOGO_HEIGHT_LANDSCAPE if landscape else LOGO_HEIGHT_PORTRAIT
	var aspect := float(texture.get_width()) / float(maxi(1, texture.get_height()))
	logo.custom_minimum_size = Vector2(height * aspect, height)
	return logo

func _layout_after_frame() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_layout_board()

func _board_spec() -> Dictionary:
	return BOARDS["landscape" if _landscape() else "portrait"]

func _make_menu_board() -> void:
	_make_hero()
	var spec := _board_spec()
	var texture := _v2_texture(str(spec["art"]))
	if texture == null:
		return
	_board_shadow = _make_shadow_rect(texture, 14.0, 0.55)
	_board_shadow.name = "BoardShadow"
	_board_shadow.scale = Vector2(BOARD_SHADOW_SCALE, BOARD_SHADOW_SCALE)
	_board_layer.add_child(_board_shadow)

	_board = _make_texture_rect(texture)
	_board.name = "Board"
	_board.set_meta("source_path", V2_DIR + str(spec["art"]))
	_board_layer.add_child(_board)

# The round-2 paintings include characters of their own. The per-background policy
# controls this optional foreground pair without relying on filenames or orientation.
func _make_hero() -> void:
	if not _landscape() or not _menu_background_show_heroes:
		return
	var view := get_viewport_rect().size
	var art_paths := [
		"res://assets/ui/heroes/hero_bunny.png",
		"res://assets/ui/heroes/hero_cat_mage.png",
	]
	for i in art_paths.size():
		var texture := UiHelpers.hires_texture(str(art_paths[i]))
		if texture == null:
			continue
		var aspect := float(texture.get_width()) / float(maxi(1, texture.get_height()))
		var width := view.x * 0.27
		var height := minf(view.y * 0.78, width / maxf(0.1, aspect))
		width = height * aspect
		var rect := _make_texture_rect(texture)
		rect.name = "MenuHero" if i == 0 else "MenuHeroSecondary"
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.size = Vector2(width, height)
		rect.position = Vector2(view.x * (0.50 + i * 0.22), view.y - height + 8.0)
		rect.z_index = 0
		_board_layer.add_child(rect)
		if i == 0:
			_hero = rect
		else:
			_hero_secondary = rect

func _make_texture_rect(texture: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

# The soft shadow is pre-rendered once (blurred alpha in a small texture) and cached:
# no per-frame 9-tap shader over the large sign art, and no pixelated edge.
func _make_shadow_rect(texture: Texture2D, softness: float, strength: float) -> TextureRect:
	var shadow := UiHelpers.shadow_texture(texture, softness, strength)
	if shadow == null:
		return _make_texture_rect(texture)
	var rect := _make_texture_rect(shadow)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return rect

# Responsive four-button composition. The portrait art board is used in both orientations;
# its intrinsic stone area is scaled to fit four banners, with the landscape panel anchored left.
func _layout_board() -> void:
	if not is_instance_valid(_board) or not is_instance_valid(_board_shadow):
		return
	if _menu_buttons.is_empty() or not is_instance_valid(_menu_buttons[0]):
		return
	if not is_instance_valid(_panel) or not is_instance_valid(_logo) or not is_instance_valid(_stars):
		return
	# W2.5: the sign, its buttons and the corner icons are laid out in the safe area (camera cutout);
	# the painting behind them stays full-bleed.
	var safe := SafeArea.rect(get_viewport())
	var view := safe.size
	var landscape := _landscape()
	var spec := _board_spec()
	var aspect: float = spec["aspect"]
	var art_top: float = spec["art_top"]
	var art_bottom: float = spec["art_bottom"]
	var visible_fraction: float = art_bottom - art_top
	var logo_size: Vector2 = _logo.custom_minimum_size
	var board_size: Vector2
	if landscape:
		var height := minf(view.y - 12.0, view.x * 0.45 / aspect)
		board_size = Vector2(height * aspect, height)
	else:
		# Portrait: the logo is LOGO_WIDTH_SHARE_PORTRAIT of the sign's width (so it scales with the
		# sign on every height), and the sign shrinks only when logo + sign would not fit below the
		# top icons. Logo height per unit of sign height: k.
		var logo_aspect := logo_size.x / maxf(1.0, logo_size.y)
		var k := LOGO_WIDTH_SHARE_PORTRAIT * aspect / logo_aspect
		var fixed := _icons_bottom() + MENU_GAP_STARS + STARS_BAND + MENU_EDGE
		var height := minf((view.y - fixed) / (visible_fraction + k - LOGO_OVERLAP_SHARE_PORTRAIT), (view.x - 12.0) / aspect)
		board_size = Vector2(height * aspect, height)
		logo_size = Vector2(LOGO_WIDTH_SHARE_PORTRAIT * board_size.x, k * height)
	var visible_height := visible_fraction * board_size.y
	var origin := Vector2.ZERO
	var logo_pos := Vector2.ZERO
	var stars_pos := Vector2.ZERO
	if landscape:
		var visible_top := (view.y - visible_height) * 0.5
		origin = Vector2(10.0, visible_top - art_top * board_size.y)
		# Hand-tuned at 1280x720: a 1.35x logo, a touch left of the board's centre, top at y = 10.
		logo_size *= LOGO_SCALE_LANDSCAPE
		logo_pos = Vector2(
			origin.x + board_size.x * 0.5 + LOGO_CENTER_SHIFT_LANDSCAPE - logo_size.x * 0.5,
			maxf(2.0, visible_top - LOGO_RISE_LANDSCAPE))
		stars_pos = Vector2(0.0, view.y - STARS_BAND - 2.0)
	else:
		# The ribbon and crown at the logo's base sit over the top of the sign's stone arch.
		var logo_overlap := board_size.y * LOGO_OVERLAP_SHARE_PORTRAIT
		var total := logo_size.y + visible_height - logo_overlap + MENU_GAP_STARS + STARS_BAND
		var top := maxf(_icons_bottom(), (view.y - total) * 0.5)
		origin = Vector2((view.x - board_size.x) * 0.5, top + logo_size.y - logo_overlap - art_top * board_size.y)
		logo_pos = Vector2((view.x - logo_size.x) * 0.5, top)
		stars_pos = Vector2(0.0, top + logo_size.y - logo_overlap + visible_height + MENU_GAP_STARS)
	origin.x = _clamp_inside(origin.x, view.x, spec["art_left"], spec["art_right"], board_size.x)
	origin.y = _clamp_inside(origin.y, view.y, art_top, art_bottom, board_size.y)
	origin += safe.position
	logo_pos += safe.position
	stars_pos += safe.position
	# Both the sign and its shadow live in the parallax layer; subtract the layer's
	# current offset so the origin stays expressed in the untransformed layout space.
	var layer_offset := _board_layer.position
	# Landscape sign: squashed from the top (bottom edge fixed) and tilted a hair, as tuned by hand.
	var art_origin := origin
	var art_size := board_size
	var tilt := 0.0
	var panel_drop := 0.0
	if landscape:
		var trim := board_size.y * BOARD_TRIM_LANDSCAPE
		art_origin.y += trim
		art_size.y -= trim
		tilt = BOARD_TILT_DEG_LANDSCAPE
		panel_drop = board_size.y * PANEL_DROP_LANDSCAPE
	_board.size = art_size
	_board.position = art_origin - layer_offset
	_board.pivot_offset = board_size * 0.5
	_board.rotation_degrees = tilt
	_board_shadow.size = art_size
	_board_shadow.position = art_origin + BOARD_SHADOW_OFFSET - layer_offset
	_board_shadow.pivot_offset = board_size * 0.5
	_board_shadow.rotation_degrees = tilt

	# Buttons: the panel is a full-board container, so plates are placed in board space.
	# In landscape the panel top sits PANEL_DROP lower, which slides the whole stack down.
	_panel.size = Vector2(board_size.x, board_size.y - panel_drop)
	_panel.position = origin + Vector2(0.0, panel_drop)
	var stone: Rect2 = spec["stone"]
	var area := Rect2(stone.position * board_size, stone.size * board_size)
	var gap := 4.0 if landscape else 5.0
	var max_height := MENU_BUTTON_HEIGHT_LANDSCAPE if landscape else board_size.x * MENU_BUTTON_WIDTH_SHARE_PORTRAIT / MENU_BUTTON_ASPECT
	var button_height := minf(max_height, (area.size.y - gap * (_menu_buttons.size() - 1)) / float(_menu_buttons.size()))
	var button_width := minf(area.size.x - 8.0, button_height * MENU_BUTTON_ASPECT)
	var button_size := Vector2(button_width, button_height)
	var stack := button_height * _menu_buttons.size() + gap * (_menu_buttons.size() - 1)
	var y := area.position.y + (area.size.y - stack) * 0.5
	for btn in _menu_buttons:
		btn.custom_minimum_size = button_size
		btn.size = button_size
		btn.position = Vector2((board_size.x - button_size.x) * 0.5, y)
		y += button_height + gap
	_logo.size = logo_size
	_logo.position = logo_pos
	_stars.size = Vector2(view.x, STARS_BAND)
	_stars.position = stars_pos
	# Total stars are available in the level selector; on the menu they collide with the scenic
	# composition at narrow and tablet aspect ratios, so keep the accessible node but hide it.
	_stars.visible = false
	_place_icons(safe.position + Vector2(view.x - 8.0 - _icons_width(), 7.0))

# Lowest y of the top-right icon row (placed at y = 7) plus a small gap: the portrait logo starts below it.
func _icons_bottom() -> float:
	return 7.0 + MENU_ICON_SIZE + 4.0

func _icons_width() -> float:
	var gap := 10.0
	return MENU_ICON_SIZE * _menu_icons.size() + gap * maxf(0.0, _menu_icons.size() - 1.0)

func _place_icons(at: Vector2) -> void:
	var x := at.x
	for icon in _menu_icons:
		icon.size = Vector2(MENU_ICON_SIZE, MENU_ICON_SIZE)
		icon.position = Vector2(x, at.y)
		x += MENU_ICON_SIZE + 10.0

func _clamp_inside(origin: float, extent: float, art_from: float, art_to: float, board_extent: float) -> float:
	var low := 6.0 - art_from * board_extent
	var high := extent - 6.0 - art_to * board_extent
	if low > high:
		return (extent - (art_to - art_from) * board_extent) * 0.5 - art_from * board_extent
	return clampf(origin, low, high)

# v2 banner button, in the game's language: PT uses the baked Portuguese plates, EN the baked English ones
# (MENU_BUTTON_ART_EN). The wording is also in the tooltip, the meta label and the accessibility name.
func _make_menu_button(node_name: String, key: String, art_name: String, callback: Callable) -> Button:
	if Localizer.current != "pt" and MENU_BUTTON_ART_EN.has(key):
		art_name = str(MENU_BUTTON_ART_EN[key])
	var texture := _v2_texture(art_name)
	if texture == null:
		texture = UiHelpers.kit_texture("pill")
	var btn := _make_face_button(texture, MENU_BUTTON_SIZE)
	btn.name = node_name
	btn.set_meta("source_path", V2_DIR + art_name)
	var label := Localizer.t(key)
	btn.tooltip_text = Localizer.t(key + "_tip")
	btn.set_meta("label", label)
	if btn.has_method("set_accessibility_name"):
		btn.call("set_accessibility_name", label)
	btn.pressed.connect(callback)
	return btn

# Button hosting a texture "Face" over a soft drop shadow: hover lifts it 2px, press dips it 3px.
func _make_face_button(texture: Texture2D, min_size: Vector2, nine_slice: bool = false) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = min_size
	btn.size = min_size
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var icon_side := minf(min_size.x, min_size.y)
	var icon_rect := Rect2(Vector2((min_size.x - icon_side) * 0.5, 0.0), Vector2.ONE * icon_side)
	var shadow := _make_shadow_rect(texture, 1.8, 0.5)
	shadow.name = "Shadow"
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_SCALE if nine_slice else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if nine_slice:
		shadow.position = icon_rect.position + Vector2(0.0, 5.0)
		shadow.size = icon_rect.size
	else:
		shadow.set_anchors_preset(Control.PRESET_FULL_RECT)
		shadow.offset_top = 5
		shadow.offset_bottom = 5
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(shadow)
	var face: Control = UiHelpers.oversampled_badge(texture, icon_rect.size) if nine_slice else TextureRect.new()
	face.name = "Face"
	if face is TextureRect:
		(face as TextureRect).texture = texture
		(face as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		(face as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# The v2 plates are painted art; linear filtering + mipmaps keep them clean at any scale.
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
	else:
		face.position = icon_rect.position
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(face)
	var lift := func(hovered: bool):
		face.position.y = -2 if hovered else 0
		if nine_slice:
			shadow.position.y = 7.0 if hovered else 5.0
		else:
			shadow.offset_top = 7 if hovered else 5
			shadow.offset_bottom = 7 if hovered else 5
	btn.mouse_entered.connect(func():
		face.modulate = Color(1.12, 1.12, 1.12)
		lift.call(true))
	btn.mouse_exited.connect(func():
		face.modulate = Color.WHITE
		lift.call(false))
	btn.button_down.connect(func():
		face.position.y = 3
		face.modulate = Color(0.85, 0.85, 0.85)
		if nine_slice:
			shadow.position.y = 2.0
		else:
			shadow.offset_top = 2
			shadow.offset_bottom = 2)
	btn.button_up.connect(func():
		var hovered := btn.is_hovered()
		lift.call(hovered)
		face.modulate = Color(1.12, 1.12, 1.12) if hovered else Color.WHITE)
	return btn

func _make_margin(parent: Control) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	parent.add_child(margin)
	return margin

func _build_options() -> void:
	var landscape := _landscape()
	var margin := _make_margin(self)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)
	# panel_options.png is the Options overlay background; the rows live inside its stone. The same
	# pattern in both orientations: title plate inside the panel, red X at the top-right corner,
	# green check on the bottom edge (no back arrow).
	var row_height := 32 if landscape else 40
	# Landscape: the reset plate is as wide as the option bars (native aspect), so it is taller than a row.
	# Portrait: the option bars are limited by the panel body (~263 px); the reset takes 90% of that.
	var reset_height := SettingsUi.reset_row_height(row_height) if landscape else SettingsUi.reset_row_height(row_height, 263.0, 0.9)
	var row_count := 5 + (1 if SettingsUi.gyro_on_main_page() else 0) + (1 if SettingsUi.extra_page_available() and not landscape else 0)
	if _sound_page:
		row_count = 5  # three labelled sliders + Restore defaults (SettingsUi.add_sound_rows)
	elif _display_page:
		row_count = SettingsUi.display_row_count(Game.settings)
	var panel := _make_options_panel(landscape, row_count, row_height)
	col.add_child(panel)
	var vbox := panel.find_child("OptionsBody", true, false) as VBoxContainer
	if vbox == null:
		return
	vbox.add_child(_make_options_title(OPTIONS_TITLE_HEIGHT_LANDSCAPE if landscape else OPTIONS_TITLE_HEIGHT_PORTRAIT))
	if _sound_page:
		_build_sound_page(panel, vbox, row_height, landscape)
		return
	if _display_page:
		SettingsUi.add_display_rows(vbox, row_height, landscape,
			func(node_name: String, text: String, callback: Callable, index: int) -> Control:
				return _make_option_row(node_name, text, text, callback, row_height, CONFIG_ROW_ART[index % 2]),
			_build)
		SettingsUi.unify_fonts(vbox)
		if DisplaySettings.pending():
			# Only Keep / Revert answer "Keep these settings?" (Esc / back = Revert): no check / X.
			var version := SettingsUi.version_footer()
			if version != null:
				panel.add_child(version)
		else:
			_add_options_actions(panel)
		return
	vbox.add_child(_make_option_row("LanguageButton", Localizer.t("language"), Localizer.t("language"), _on_toggle_language, row_height, CONFIG_ROW_ART[0]))
	vbox.add_child(_make_option_row("OrientationButton", _orientation_label(), Localizer.t("orientation_label"), _on_toggle_orientation, row_height, CONFIG_ROW_ART[1]))
	var ambient_label := _ambient_fx_label()
	vbox.add_child(_make_option_row("AmbientFxButton", ambient_label, ambient_label, _on_toggle_ambient_fx, row_height, CONFIG_ROW_ART[2]))
	# On a phone the gyroscope row is on the Device page (W2.9), keeping landscape at 5 rows.
	if SettingsUi.gyro_on_main_page():
		var gyro_label := _gyro_parallax_label()
		vbox.add_child(_make_option_row("GyroParallaxButton", gyro_label, gyro_label, _on_toggle_gyro_parallax, row_height, CONFIG_ROW_ART[2]))
	# W2.1: the volume lives on the Sound page (one slider per category); this row opens it.
	# W2.10 / W2.9: the extra page is Display on PC (window mode, size, monitor, VSync, FPS) and Device
	# on a phone (Vibration). In landscape it shares the Sound row (no room for one more full row).
	if SettingsUi.extra_page_available() and landscape:
		vbox.add_child(SettingsUi.page_pair_row(row_height, _on_open_sound_page, _on_open_display_page))
	else:
		vbox.add_child(_make_option_row("SoundPageButton", Localizer.t("sound_label"), Localizer.t("sound_label"), _on_open_sound_page, row_height, CONFIG_ROW_ART[0]))
		if SettingsUi.extra_page_available():
			var extra_label := Localizer.t(SettingsUi.extra_page_title_key())
			vbox.add_child(_make_option_row("DisplayPageButton", extra_label, extra_label, _on_open_display_page, row_height, CONFIG_ROW_ART[1]))
	if _reset_armed:
		vbox.add_child(_make_reset_confirm(reset_height))
	else:
		vbox.add_child(_make_option_row("ResetButton", Localizer.t("reset"), Localizer.t("reset"), _on_reset, reset_height, CONFIG_ROW_ART[1]))
	SettingsUi.unify_fonts(vbox)
	_add_options_actions(panel)

# W2.1 Sound page: same panel, title "Sound", the shared labelled sliders + Restore defaults.
func _build_sound_page(panel: Control, vbox: VBoxContainer, row_height: int, landscape: bool) -> void:
	SettingsUi.add_sound_rows(vbox, row_height, landscape, Callable(), _on_audio_restore)
	_add_options_actions(panel)

func _on_open_sound_page() -> void:
	_sound_page = true
	_reset_armed = false
	_build()

func _on_open_display_page() -> void:
	_display_page = true
	DisplaySettings.close_picker()
	_reset_armed = false
	_build()

func _on_audio_restore() -> void:
	Game.reset_audio_defaults()
	_build()

# Check / X: on the Sound page they go back to the main Options rows; there they close Options.
func _on_options_close() -> void:
	if _display_page and DisplaySettings.pending():
		# Esc / back on "Keep these settings?" = Revert (the page stays open).
		DisplaySettings.revert(Game)
		_build()
		return
	if _display_page and DisplaySettings.picking():
		# Esc / back / check / X on an open list close the list, back onto the rows.
		DisplaySettings.close_picker()
		_build()
		return
	if _sound_page or _display_page:
		_sound_page = false
		_display_page = false
		_build()
		return
	_on_back()

# The green check on the bottom edge, the red X at the top-right corner and the version footer.
func _add_options_actions(panel: Control) -> void:
	var confirm := _make_options_action_icon(
		"OptionsConfirm", ACCEPT_V2_ART, Localizer.t("confirm"), _on_options_close,
		Vector2(317.04, 65.61))
	confirm.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	confirm.offset_left = -158.52
	confirm.offset_top = -65.61
	confirm.offset_right = 158.52
	confirm.offset_bottom = 0.0
	panel.add_child(confirm)
	var close := _make_options_action_icon(
		"OptionsClose", CLOSE_V2_ART, Localizer.t("close"), _on_options_close,
		Vector2(280.0, 78.0))
	close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close.offset_left = -280.0
	close.offset_top = 0.0
	close.offset_right = 0.0
	close.offset_bottom = 78.0
	_align_action_face_right(close)
	panel.add_child(close)
	var version := SettingsUi.version_footer()
	if version != null:
		panel.add_child(version)

# v2 settings title plate, localized: "Configuração" (config_2) or "Settings" (Configu).
func _make_options_title(height: float) -> Control:
	if SettingsUi.texture(SettingsUi.HEADER_ART) != null:
		var title_key := "sound_label" if _sound_page else (SettingsUi.extra_page_title_key() if _display_page else "settings")
		return SettingsUi.title_plate("OptionsTitle", Localizer.t(title_key), height,
			mini(24, int(round(height * 0.52))), Color.WHITE, OPTIONS_TITLE_MAX_WIDTH,
			SettingsUi.HEADER_ART, SettingsUi.HEADER_LEFT_SRC, SettingsUi.HEADER_RIGHT_SRC, 0.10)
	var art: String = OPTIONS_TITLE_ART["pt" if Localizer.current == "pt" else "en"]
	var texture := _v2_texture(art)
	if texture == null:
		var fallback := Label.new()
		fallback.name = "OptionsTitle"
		fallback.text = Localizer.t("options")
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback.add_theme_font_size_override("font_size", 22)
		return fallback
	var title := TextureRect.new()
	title.name = "OptionsTitle"
	title.texture = texture
	title.set_meta("source_path", V2_DIR + art)
	title.set_meta("label", Localizer.t("options"))
	title.tooltip_text = Localizer.t("options")
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var aspect := float(texture.get_width()) / float(maxi(1, texture.get_height()))
	title.custom_minimum_size = Vector2(height * aspect, height)
	return title

# The Options overlay: panel_options.png scaled to its own aspect, with a body margin that
# keeps every row on the painted stone (clear of the emblem and of the gold frame).
func _make_options_panel(landscape: bool, row_count := 4, row_height := 40) -> Control:
	# Portrait gives the Settings plates enough width to keep the required 10% air inside
	# the actual stone miolo (outside the gem end-caps), even for Orientation: Landscape.
	var width := 351.0 if landscape else 360.0
	var height := width / OPTIONS_PANEL_ASPECT
	if not landscape:
		# The title now lives inside the stone with the rows: grow the panel when they would not fit
		# (the body is 66% of the height).
		var needed := OPTIONS_TITLE_HEIGHT_PORTRAIT + float(row_count) * float(row_height + 4) + 12.0 + 14.0  # + taller reset
		height = maxf(height, needed / 0.66)
	var frame := Control.new()
	frame.name = "OptionsPanel"
	frame.custom_minimum_size = Vector2(width, height)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var art := TextureRect.new()
	art.name = "PanelArt"
	art.texture = _v2_texture(OPTIONS_PANEL_ART)
	art.set_meta("source_path", V2_DIR + OPTIONS_PANEL_ART)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.add_child(art)
	var body := MarginContainer.new()
	body.name = "Body"
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	var side := int(round(width * (0.117 if landscape else 0.096)))
	var vertical := int(round(height * 0.17))
	body.add_theme_constant_override("margin_left", side)
	body.add_theme_constant_override("margin_right", side)
	body.add_theme_constant_override("margin_top", vertical)
	body.add_theme_constant_override("margin_bottom", vertical)
	frame.add_child(body)
	var vbox := VBoxContainer.new()
	vbox.name = "OptionsBody"
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2 if landscape else 4)
	if landscape:
		var rows_center := HBoxContainer.new()
		rows_center.name = "OptionsRowsCenter"
		rows_center.alignment = BoxContainer.ALIGNMENT_CENTER
		rows_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(rows_center)
		vbox.custom_minimum_size.x = width - side * 2.0
		vbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rows_center.add_child(vbox)
	else:
		body.add_child(vbox)
	return frame

# Option row on a config_row_N.png plate (9-sliced so the gem ends keep their shape).
func _make_option_row(node_name: String, text: String, tooltip: String, callback: Callable, height: int, art_name: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	btn.custom_minimum_size = Vector2(0, height)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 16 if height >= 36 else 12)
	btn.tooltip_text = tooltip
	btn.pressed.connect(callback)
	if SettingsUi.texture(SettingsUi.OPTION_ART) != null:
		var kind := SettingsUi.Kind.OPTION
		if node_name == "ResetButton":
			kind = SettingsUi.Kind.RESET
		elif art_name == CONFIG_ROW_ART[1]:
			kind = SettingsUi.Kind.VARIANT
		SettingsUi.apply_row(btn, kind, height, Color.WHITE)
		var base_size := 16 if height >= 36 else 14
		SettingsUi.apply_font(btn, base_size)
		SettingsUi.fit_text(btn, kind, height, base_size, 291.0 if not _landscape() else 260.0,
			0.10 if not _landscape() else 0.0)
		btn.add_theme_stylebox_override("focus", btn.get_theme_stylebox("hover"))
		return btn
	_apply_v2_row_style(btn, art_name, height)
	return btn

func _apply_v2_row_style(btn: Button, art_name: String, row_height: int) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var tint := Color.WHITE
		match state:
			"hover":
				tint = Color(1.12, 1.12, 1.12)
			"pressed":
				tint = Color(0.82, 0.82, 0.82)
			"disabled":
				tint = Color(0.65, 0.65, 0.65, 0.85)
		btn.add_theme_stylebox_override(state, _v2_row_style(art_name, tint, row_height))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)

func _v2_row_style(art_name: String, tint := Color.WHITE, row_height: int = 36) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	var texture := _v2_texture(art_name)
	if texture != null:
		# Fit to the displayed row height, then 9-slice the gem end-caps while the centre expands.
		var aspect := float(texture.get_width()) / float(maxi(1, texture.get_height()))
		var target := Vector2(float(row_height) * aspect, float(row_height))
		var sliced := UiHelpers.trimmed_nine_patch(
			texture, target, Rect2(0.12, 0.14, 0.12, 0.14),
			"menu_row:%s:%d" % [art_name, row_height])
		style.texture = sliced.get("texture", texture)
		var margins: Rect2i = sliced.get("margins", Rect2i())
		style.texture_margin_left = margins.position.x
		style.texture_margin_top = margins.position.y
		style.texture_margin_right = margins.size.x
		style.texture_margin_bottom = margins.size.y
	style.draw_center = true
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.set_meta("source_path", V2_DIR + art_name)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	style.modulate_color = tint
	return style

# Volume keeps its shared slider/glyph controls without an extra backing plate.
func _style_v2_volume_row(row: Control, art_name: String, row_height: int, landscape: bool) -> void:
	row.custom_minimum_size.x = 0
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skinned := SettingsUi.texture(SettingsUi.OPTION_ART) != null
	var backing: StyleBox = StyleBoxEmpty.new()
	if not landscape:
		backing = SettingsUi.row_style(SettingsUi.OPTION_ART, row_height) if skinned else _v2_row_style(art_name, Color.WHITE, row_height)
	row.add_theme_stylebox_override("panel", backing)
	if not skinned:
		_apply_v2_volume_handle(row)

func _make_options_action_icon(node_name: String, art_name: String, tooltip: String, callback: Callable, button_size: Vector2) -> Button:
	var texture := _v2_texture(art_name)
	if texture == null:
		var fallback := Button.new()
		fallback.name = node_name
		fallback.text = tooltip
		fallback.custom_minimum_size = button_size
		fallback.size = button_size
		fallback.pressed.connect(callback)
		return fallback
	var button := _make_face_button(texture, button_size, true)
	button.name = node_name
	button.set_meta("source_path", V2_DIR + art_name)
	button.tooltip_text = tooltip
	button.set_meta("label", tooltip)
	button.pressed.connect(callback)
	return button

func _align_action_face_right(button: Button) -> void:
	var face := button.find_child("Face", true, false) as Control
	var shadow := button.find_child("Shadow", true, false) as Control
	if face != null:
		if face is NinePatchRect:
			face.position = Vector2(button.size.x - button.size.y, 0.0)
		else:
			face.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			face.offset_left = -button.size.y
			face.offset_top = 0.0
			face.offset_right = 0.0
			face.offset_bottom = button.size.y
	if shadow != null:
		shadow.position = Vector2(button.size.x - button.size.y + 2.0, 3.0)
		shadow.size = Vector2(button.size.y, button.size.y)

# Second step of "Reset progress": the warning plus the v2 Accept/Close badges.
func _make_reset_confirm(height: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "ResetConfirmRow"
	panel.custom_minimum_size = Vector2(0, height)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if SettingsUi.texture(SettingsUi.RESET_ART) != null:
		panel.add_theme_stylebox_override("panel", SettingsUi.row_style(SettingsUi.RESET_ART, height))
	else:
		panel.add_theme_stylebox_override("panel", _v2_row_style(CONFIG_ROW_ART[1], Color.WHITE, height))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)
	var warning := Label.new()
	warning.name = "ResetWarning"
	warning.text = Localizer.t("reset_confirm")
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warning.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	warning.add_theme_font_size_override("font_size", 12)
	if SettingsUi.texture(SettingsUi.RESET_ART) != null:
		SettingsUi.apply_font(warning, 12, UiTypography.Role.SECONDARY)
	row.add_child(warning)
	row.add_child(_make_v2_action_icon("ResetConfirm", ACCEPT_V2_ART, Localizer.t("confirm"), _on_reset, height))
	row.add_child(_make_v2_action_icon("ResetCancel", CLOSE_V2_ART, Localizer.t("cancel"), _on_reset_cancel, height))
	return panel

# Circular v2 badge button (Accept/Close) with the same hover/press feel as the banners.
func _make_v2_action_icon(node_name: String, art_name: String, tooltip: String, callback: Callable, icon_size: int) -> Button:
	var btn := _make_face_button(_v2_texture(art_name), Vector2(icon_size, icon_size))
	btn.name = node_name
	btn.set_meta("source_path", V2_DIR + art_name)
	btn.tooltip_text = tooltip
	btn.set_meta("label", tooltip)
	btn.pressed.connect(callback)
	return btn

# Replaces the shared VolumeRow handle with the v2 green gem (kept vertical, centred in
# the 32 px hit box). The row itself keeps working untouched for the in-game settings.
func _apply_v2_volume_handle(row: Control) -> void:
	var handle := row.find_child("Handle", true, false) as TextureRect
	var texture := _v2_texture(VOLUME_HANDLE_ART)
	if handle == null or texture == null:
		return
	handle.texture = texture
	handle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	handle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	handle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	handle.set_meta("source_path", V2_DIR + VOLUME_HANDLE_ART)

# Help overlay reached from the menu "?" badge: the localized rules and a v2 return plate.
func _build_help() -> void:
	# The same Fantasy Collection pack panel as the Level's Help (HelpPanel): veil, plaque, description
	# board and the red X. A tap outside, the X, Esc and Back all return to the menu.
	# W4.2: Rules / How to play tabs; "Replay tutorial" lives only here (it leaves the screen, so never in a Level).
	add_child(HelpPanel.build(get_viewport_rect().size, Localizer.t("help"), Localizer.t("help_text"), _on_back,
		{"tabs": true, "review": func(): Game.start_tutorial(true)}))

func _unhandled_input(event: InputEvent) -> void:
	if _screen == Screen.HELP and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()
	elif _screen == Screen.OPTIONS and event.is_action_pressed("ui_cancel"):
		# One screen per back: the Sound page returns to the main rows, then Options close.
		get_viewport().set_input_as_handled()
		_on_options_close()

# --- Android back (W1.2) -------------------------------------------------------------------------
# quit_on_go_back is off: Options and Help step back like Esc; on the root menu the first back only
# warns ("press back again to exit", 3 s) and a second back inside that window closes the game.
const QUIT_CONFIRM_MS := 3000
var _quit_armed_until := 0

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_go_back()

func _on_go_back() -> void:
	if FinalArtReveal.route_back(self):
		return
	match _screen:
		Screen.OPTIONS:
			_on_options_close()
		Screen.HELP:
			_on_back()
		_:
			if Time.get_ticks_msec() < _quit_armed_until:
				_on_quit()
				return
			_quit_armed_until = Time.get_ticks_msec() + QUIT_CONFIRM_MS
			_show_quit_toast()

# The warning uses the theme's tooltip plate (TooltipPanel / TooltipLabel), above the bottom edge.
func _show_quit_toast() -> void:
	var old := get_node_or_null("QuitToast")
	if old != null:
		old.name = "QuitToastClosing"
		old.queue_free()
	var toast := PanelContainer.new()
	toast.name = "QuitToast"
	toast.theme_type_variation = &"TooltipPanel"
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.z_index = 1000
	var text := Label.new()
	text.name = "Text"
	text.theme_type_variation = &"TooltipLabel"
	text.text = Localizer.t("quit_app_confirm")
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(text)
	add_child(toast)
	toast.reset_size()
	var toast_size := toast.get_combined_minimum_size()
	var view := get_viewport_rect().size
	toast.size = toast_size
	toast.position = Vector2(round((view.x - toast_size.x) * 0.5), round(view.y - toast_size.y - view.y * 0.12))
	# Never over the menu plate: landscape puts the plate on the left, so the warning centres in the
	# free space to its right.
	var board := find_child("Board", true, false) as Control
	if board != null and board.is_visible_in_tree():
		var plate := board.get_global_rect().grow(8.0)
		if plate.intersects(Rect2(toast.position, toast_size)):
			var free_x := plate.end.x
			if view.x - free_x >= toast_size.x:
				toast.position.x = round(free_x + (view.x - free_x - toast_size.x) * 0.5)
			else:
				toast.position.y = round(minf(plate.end.y + 8.0, view.y - toast_size.y - 4.0))
	var tween := toast.create_tween()
	tween.tween_interval(QUIT_CONFIRM_MS / 1000.0 - 0.3)
	tween.tween_property(toast, "modulate:a", 0.0, 0.3)
	tween.tween_callback(toast.queue_free)

# Gold painted back arrow. Keep the full rectangular hit target independent of the icon's
# visible alpha bounds; only the atlas region is cropped so the imported mipmaps stay intact.
func _make_back_button(button_size: Vector2 = Vector2(36.0, 36.0)) -> Button:
	var btn := Button.new()
	btn.name = "BackButton"
	btn.custom_minimum_size = button_size
	btn.size = button_size
	btn.tooltip_text = Localizer.t("back")
	btn.set_meta("label", Localizer.t("back"))
	btn.set_meta("source_path", BACK_ICON_ART)
	btn.pressed.connect(_on_back)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var icon := TextureRect.new()
	icon.name = "BackIcon"
	icon.texture = _cropped_back_icon()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 3.0
	icon.offset_top = 2.0
	icon.offset_right = -3.0
	icon.offset_bottom = -2.0
	btn.add_child(icon)
	if icon.texture == null:
		btn.text = "‹"
		btn.add_theme_font_size_override("font_size", 28)
	btn.mouse_entered.connect(func(): icon.modulate = Color(1.14, 1.08, 0.90))
	btn.mouse_exited.connect(func(): icon.modulate = Color.WHITE)
	btn.button_down.connect(func():
		icon.position.y = 1.0
		icon.modulate = Color(0.78, 0.78, 0.78))
	btn.button_up.connect(func():
		icon.position.y = 0.0
		icon.modulate = Color(1.14, 1.08, 0.90) if btn.is_hovered() else Color.WHITE)
	return btn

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

func _on_play() -> void:
	# W4.1: a new profile goes into the first-run tutorial (players from before it are marked done).
	if Game.tutorial_pending():
		Game.start_tutorial(false)
		return
	call_deferred("_open_level_select")

func _open_level_select() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/level_select.tscn")

func _on_continue() -> void:
	var ids: Array = LevelLoader.load_all_level_ids()
	if ids.is_empty():
		_on_play()
		return
	var next_level := Game.progress.get_unlocked_level()
	if next_level <= int(ids.back()):
		Game.start_level(next_level)
	elif Game.progress.is_endless_unlocked():
		Game.start_endless()
	else:
		Game.start_level(ids.back())

func _on_options() -> void:
	_screen = Screen.OPTIONS
	_build()

func _on_help() -> void:
	_screen = Screen.HELP
	_build()

func _on_quit() -> void:
	get_tree().quit()

func _on_back() -> void:
	_screen = Screen.MENU
	_reset_armed = false
	_sound_page = false
	_display_page = false
	DisplaySettings.revert(Game)  # an unanswered "Keep these settings?" does not survive Options
	DisplaySettings.close_picker()
	_build()

# Erasing progress is irreversible, so the first tap only arms it and the check mark confirms.
func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		_build()
		return
	_reset_armed = false
	Game.progress = ProgressManager.new()
	Game.save_progress()
	_build()

func _on_reset_cancel() -> void:
	_reset_armed = false
	_build()

func _on_toggle_language() -> void:
	var next := "en" if Localizer.current == "pt" else "pt"
	Game.set_locale(next)
	_build()

func _orientation_label() -> String:
	var cur := "landscape" if str(Game.settings.get("orientation", "portrait")) == "landscape" else "portrait"
	return "%s: %s" % [Localizer.t("orientation_label"), Localizer.t(cur)]

func _on_toggle_orientation() -> void:
	var landscape := str(Game.settings.get("orientation", "portrait")) != "landscape"
	Game.set_orientation(landscape)
	# A handheld rotates a few frames later: lay the menu out against the rotated viewport.
	await Game.await_orientation_settled()
	if is_inside_tree():
		_build()

func _ambient_fx_label() -> String:
	return "%s: %s" % [Localizer.t("ambient_fx_label"), Localizer.t("ambient_fx_on") if Game.ambient_fx_enabled() else Localizer.t("ambient_fx_off")]

func _on_toggle_ambient_fx() -> void:
	Game.set_ambient_fx_enabled(not Game.ambient_fx_enabled())
	_build()

func _gyro_parallax_label() -> String:
	return "%s: %s" % [Localizer.t("gyro_parallax_label"), Localizer.t("option_on") if Game.gyro_parallax_enabled() else Localizer.t("option_off")]

func _on_toggle_gyro_parallax() -> void:
	Game.set_gyro_parallax_enabled(not Game.gyro_parallax_enabled())
	_build()

func _on_device_tilt_availability_changed(_available: bool) -> void:
	if _screen == Screen.OPTIONS and is_inside_tree():
		_build()
