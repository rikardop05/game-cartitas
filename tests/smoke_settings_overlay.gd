extends SceneTree

# In-game Settings overlay smoke: the new Atele v2 pieces must be the real background,
# row plates and Accept/Close badges, in both orientations and both locales.

const THROWAWAY_SAVE := "user://smoke_settings_overlay_save.json"
const V2 := "res://assets/ui/kit/v2/"
const CASES := [
	{"orientation": "portrait", "locale": "pt", "window": Vector2i(360, 640)},
	{"orientation": "portrait", "locale": "en", "window": Vector2i(360, 640)},
	{"orientation": "landscape", "locale": "pt", "window": Vector2i(640, 360)},
	{"orientation": "landscape", "locale": "en", "window": Vector2i(640, 360)},
]

var _failures: Array[String] = []
var _game
var _tilt_service
var _saved_gyro_enabled := true

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = root.get_node_or_null("Game")
	_tilt_service = root.get_node_or_null("DeviceTiltService")
	if _game == null:
		_fail("Game autoload missing")
		_finish()
		return
	_saved_gyro_enabled = _game.gyro_parallax_enabled()
	_game.save_path = THROWAWAY_SAVE
	if OS.get_name() != "Android":
		_tilt_service.clear_availability_override_for_testing()
	for case in CASES:
		await _check_case(case)
	if OS.get_name() != "Android":
		var samples := {"gravity": Vector3(0.0, -1.0, 0.0), "gyroscope": Vector3.ZERO}
		_tilt_service.set_sensor_provider(func() -> Dictionary: return samples)
		_tilt_service.set_availability_for_testing(true)
		await _check_case({"orientation": "landscape", "locale": "en", "window": Vector2i(640, 360)})
	_finish()

func _check_case(case: Dictionary) -> void:
	var tag := "%s-%s" % [case["orientation"], case["locale"]]
	_game.endless_run = null
	_game.current_level_id = "1"
	_game.settings["orientation"] = case["orientation"]
	_game.apply_orientation()
	root.size = case["window"]
	_game.set_locale(case["locale"])
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level()
	if scene == null:
		_fail("%s: level did not load" % tag)
		return
	scene.call("_on_settings")
	await _frames(4)
	var overlay := scene.find_child("SettingsOverlay", true, false) as Control
	var panel := scene.find_child("SettingsPanel", true, false) as Control
	var panel_art := scene.find_child("SettingsPanelArt", true, false) as TextureRect
	var body := scene.find_child("SettingsBody", true, false) as VBoxContainer
	_check(overlay != null and panel != null and panel_art != null and body != null,
		"%s: settings overlay/panel/body exists" % tag)
	if panel == null or panel_art == null or body == null:
		return
	_check(str(panel_art.get_meta("source_path", "")) == V2 + "panel_options.png",
		"%s: panel_options is the real background" % tag)
	_check(panel_art.texture != null and panel_art.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		"%s: panel_options uses linear + mipmaps" % tag)
	var rows := [
		["LanguageButton", "option_normal.png"],
		["OrientationButton", "option_variant_2.png"],
	]
	var gyro_button := panel.find_child("GyroParallaxButton", true, false) as Button
	_check((gyro_button != null) == _tilt_service.is_available(),
		"%s: gyro row visibility follows sensor availability" % tag)
	if gyro_button != null:
		rows.append(["GyroParallaxButton", "option_normal.png"])
		_check(gyro_button.text.contains(Localizer.t("gyro_parallax_label")),
			"%s: gyro row is localized" % tag)
	_check(panel.find_child("MascotButton", true, false) == null,
		"%s: settings panel has no Mascot row" % tag)
	for row in rows:
		var btn := panel.find_child(str(row[0]), true, false) as Button
		_check(btn != null, "%s: %s exists" % [tag, row[0]])
		if btn == null:
			continue
		var style := btn.get_theme_stylebox("normal") as NativeBarStyle
		_check(style != null and style.texture != null and str(style.get_meta("source_path", "")).ends_with(str(row[1])),
			"%s: %s uses %s" % [tag, row[0], row[1]])
		if style != null and style.texture != null:
			# Never stretched: the art lands at its native aspect, whatever the row's rect.
			var art := style.texture.get_size()
			for rect in [Rect2(0, 0, 260, 30), Rect2(0, 0, 400, 30), Rect2(0, 0, 200, 40)]:
				var drawn := style.drawn_rect(rect)
				_check(absf(drawn.size.x / drawn.size.y - art.x / art.y) < 0.01,
					"%s: %s keeps its native aspect in %s" % [tag, row[0], rect.size])
				# (the variant plate is 3% taller than option_normal and shares its scale: <= 4% over)
				_check(drawn.size.x <= rect.size.x * 1.04 and drawn.size.y <= rect.size.y * 1.04,
					"%s: %s fits its row %s" % [tag, row[0], rect.size])
	var sound_row := panel.find_child("SoundPageButton", true, false) as Button
	_check(sound_row != null and sound_row.text == Localizer.t("sound_label"), "%s: the Sound row is on the main page" % tag)
	var rows_center := panel.find_child("SettingsRowsCenter", true, false) as HBoxContainer
	if str(case["orientation"]) == "landscape":
		_check(rows_center != null and rows_center.alignment == BoxContainer.ALIGNMENT_CENTER,
			"%s: settings rows are horizontally centred in the panel" % tag)
	else:
		_check(rows_center == null, "%s: portrait settings rows keep their previous layout" % tag)
	var corner := panel.find_child("SettingsCornerClose", true, false) as Button
	var close := panel.find_child("SettingsClose", true, false) as Button
	_check(corner != null and str(corner.get_meta("source_path", "")) == V2 + "icon_close_v2.png",
		"%s: corner close uses icon_close_v2" % tag)
	_check(close != null and str(close.get_meta("source_path", "")) == V2 + "icon_accept_v2.png",
		"%s: confirm close uses icon_accept_v2" % tag)
	if corner != null:
		var corner_face := corner.find_child("Face", true, false) as Control
		var corner_shadow := corner.find_child("Shadow", true, false) as Control
		_check(corner_face != null and corner_face.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
			"%s: close badge uses mipmapped filtering" % tag)
		# Both orientations share the same corner X / bottom check pattern.
		_check(corner_face is NinePatchRect,
			"%s: close uses the oversampled 9-slice" % tag)
		_check(corner_shadow != null and corner_shadow.get_parent() == corner,
			"%s: close shadow follows its hit target" % tag)
	var screen := Rect2(Vector2.ZERO, scene.get_viewport_rect().size)
	var panel_rect := panel.get_global_rect()
	_check(screen.grow(-2.0).encloses(panel_rect), "%s: panel %s fits %s" % [tag, str(panel_rect), str(screen)])
	for node_name in ["LanguageButton", "OrientationButton", "SoundPageButton", "SettingsClose"]:
		var node := panel.find_child(node_name, true, false) as Control
		_check(node != null and panel_rect.encloses(node.get_global_rect()),
			"%s: %s stays inside the painted panel" % [tag, node_name])
	# W2.1 Sound page: labelled sliders with the same backing rule as the old single row, all inside
	# the painted panel and the screen.
	scene.call("_on_settings_sound_page")
	await _frames(4)
	panel = scene.find_child("SettingsPanel", true, false) as Control
	if panel == null:
		_fail("%s: the Sound page has no panel" % tag)
		return
	panel_rect = panel.get_global_rect()
	_check(screen.grow(-2.0).encloses(panel_rect), "%s: Sound page panel %s fits %s" % [tag, str(panel_rect), str(screen)])
	for node_name in ["VolumeRow", "VolumeRow_music", "VolumeRow_sfx", "AudioRestoreButton", "SettingsClose"]:
		var node := panel.find_child(node_name, true, false) as Control
		_check(node != null and panel_rect.encloses(node.get_global_rect()),
			"%s: %s stays inside the painted panel" % [tag, node_name])
		if node is VolumeRow:
			var volume_style := node.get_theme_stylebox("panel")
			if str(case["orientation"]) == "landscape":
				_check(volume_style is StyleBoxEmpty, "%s: %s has no plank backing" % [tag, node_name])
			else:
				_check(volume_style is NativeBarStyle and
					str(volume_style.get_meta("source_path", "")).ends_with("option_normal.png"),
					"%s: portrait %s keeps the option plate backing" % [tag, node_name])

func _wait_level():
	for i in 120:
		await process_frame
		var scene = current_scene
		if scene != null and scene.name == "LevelScreen" and scene.get("controller") != null:
			return scene
	return null

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)

func _finish() -> void:
	if _game != null:
		_game.settings["gyro_parallax"] = _saved_gyro_enabled
		_tilt_service.set_enabled(_saved_gyro_enabled)
		_game.save_path = SaveManager.DEFAULT_PATH
	if _tilt_service != null:
		_tilt_service.set_sensor_provider(Callable())
		_tilt_service.clear_availability_override_for_testing()
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _failures.is_empty():
		print("SMOKE SETTINGS OVERLAY OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE SETTINGS FAIL: " + failure)
	quit(1)
