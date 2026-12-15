extends SceneTree

## Stage 1 typography smoke: menu/Level Options in PT+EN across the four design resolutions,
## plus both campaign and Memory combo plates. Run with --headless.

const UiTypography := preload("res://scripts/ui/ui_typography.gd")
const UiHelpers := preload("res://scripts/ui/ui_helpers.gd")
const SAVE := "user://smoke_typography_save.json"
const CASES := [
	{"tag": "portrait_360x640", "orientation": "portrait", "design": Vector2i(360, 640)},
	{"tag": "portrait_360x800", "orientation": "portrait", "design": Vector2i(360, 800)},
	{"tag": "landscape_640x360", "orientation": "landscape", "design": Vector2i(640, 360)},
	{"tag": "landscape_740x360", "orientation": "landscape", "design": Vector2i(740, 360)},
]

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)

func _text_control_check(control: Control, expected_role: int, tag: String, min_size: int = -1) -> void:
	if control == null or not is_instance_valid(control):
		_check(false, "%s: missing text control" % tag)
		return
	var font := control.get_theme_font("font")
	var size := control.get_theme_font_size("font_size")
	var floor_size := min_size if min_size > 0 else UiTypography.role_floor(expected_role)
	_check(UiTypography.role_for_control(control) == expected_role, "%s: expected typography role %d" % [tag, expected_role])
	_check(size >= floor_size, "%s: font size %d below floor %d" % [tag, size, floor_size])
	var is_game_role := UiTypography.role_uses_game_font(expected_role)
	_check(UiTypography.is_game_font(font) == is_game_role, "%s: unexpected font for role %d" % [tag, expected_role])
	var render_control := control.find_child("TypographyText", false, false) as Control if control is Button else control
	if is_game_role and render_control != null:
		_check(render_control.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR,
			"%s: SettingsGlyphs text must use per-CanvasItem linear filtering" % tag)
	var safe := UiTypography.text_safe_rect(control)
	var ink := UiTypography.visual_text_rect(control)
	_check(safe.has_area(), "%s: safe text area is empty" % tag)
	_check(safe.grow(0.5).encloses(ink), "%s: visual glyph bounds %s leave safe rect %s" % [tag, str(ink), str(safe)])
	_check(absf(ink.get_center().x - safe.get_center().x) <= 2.0,
		"%s: visual center x differs by %.2f px" % [tag, absf(ink.get_center().x - safe.get_center().x)])
	_check(absf(ink.get_center().y - safe.get_center().y) <= 2.0,
		"%s: visual center y differs by %.2f px" % [tag, absf(ink.get_center().y - safe.get_center().y)])

func _check_option_panel(panel: Control, tag: String) -> void:
	_check(panel != null, "%s: Options panel missing" % tag)
	if panel == null:
		return
	var title := panel.find_child("TitleText", true, false) as Label
	# The title plate has its own floor (10): on the short landscape plate the stone band is
	# shorter than the TITLE role floor, so the title shrinks to stay clear of the painted rim.
	_text_control_check(title, UiTypography.Role.TITLE, tag + " title", 10)
	var row_names := ["LanguageButton", "OrientationButton", "AmbientFxButton", "SoundPageButton", "DisplayPageButton", "ResetButton"]
	var row_sizes: Array[int] = []
	var sized_rows: Array[String] = []
	for node_name in row_names:
		var button := panel.find_child(node_name, true, false) as Button
		if button == null or button.text.is_empty():
			continue
		_text_control_check(button, UiTypography.Role.ACTION, tag + " " + node_name)
		var safe := UiTypography.text_safe_rect(button)
		_check(safe.position.x >= button.size.x * 0.10 - 0.5,
			"%s: %s left inset is below 10%%" % [tag, node_name])
		_check(button.size.x - safe.end.x >= button.size.x * 0.10 - 0.5,
			"%s: %s right inset is below 10%%" % [tag, node_name])
		row_sizes.append(button.get_theme_font_size("font_size"))
		sized_rows.append("%s=%d meta=%s parent=%s" % [node_name, button.get_theme_font_size("font_size"),
			str(button.get_meta("settings_row", false)), button.get_parent().name])
	if row_sizes.size() > 1:
		var expected := row_sizes[0]
		for size in row_sizes:
			_check(size == expected, "%s: option rows do not share one font size (%s)" % [tag, str(sized_rows)])

func _menu_case(game: Node, view: Dictionary, locale: String) -> void:
	game.settings["orientation"] = view["orientation"]
	root.content_scale_size = view["design"]
	root.size = view["design"]
	game.sync_content_scale()
	game.set_locale(locale)
	# The display viewport stays in portrait while the orientation row says Landscape.
	game.settings["orientation"] = "landscape"
	var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(8)
	menu.call("_on_options")
	await _frames(8)
	_check_option_panel(menu.find_child("OptionsPanel", true, false) as Control,
		"menu_%s_%s" % [locale, view["tag"]])
	var orientation := menu.find_child("OrientationButton", true, false) as Button
	_check(orientation != null and orientation.text == "%s: %s" % [Localizer.t("orientation_label"), Localizer.t("landscape")],
		"menu_%s_%s: portrait case must show the selected Landscape value" % [locale, view["tag"]])
	menu.call("_on_open_sound_page")
	await _frames(6)
	var sound := menu.find_child("OptionsPanel", true, false) as Control
	for node_name in ["VolumeLabel_master", "VolumeLabel_music", "VolumeLabel_sfx"]:
		_text_control_check(sound.find_child(node_name, true, false) as Control, UiTypography.Role.SECONDARY,
			"menu_%s_%s sound %s" % [locale, view["tag"], node_name])
	menu.call("_on_open_display_page")
	await _frames(6)
	var display := menu.find_child("OptionsPanel", true, false) as Control
	var display_buttons := display.find_children("*", "Button", true, false)
	var display_text_count := 0
	for node in display_buttons:
		var button := node as Button
		if button != null and not button.text.is_empty():
			_text_control_check(button, UiTypography.Role.ACTION, "menu_%s_%s display %s" % [locale, view["tag"], button.name])
			display_text_count += 1
	_check(display_text_count > 0, "menu_%s_%s: Display page has no text rows" % [locale, view["tag"]])
	menu.queue_free()
	await process_frame

func _level_case(game: Node, view: Dictionary, locale: String) -> void:
	game.settings["orientation"] = view["orientation"]
	root.content_scale_size = view["design"]
	root.size = view["design"]
	game.sync_content_scale()
	game.set_locale(locale)
	game.progress.tutorial_done = true
	game.current_level_id = "1"
	game.endless_run = null
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
	root.add_child(level)
	await _frames(50)
	if level.get("controller") == null:
		_check(false, "level_%s_%s: Level controller missing" % [locale, view["tag"]])
		level.queue_free()
		await process_frame
		return
	game.settings["orientation"] = "landscape"
	level.call("_on_settings")
	await _frames(6)
	_check_option_panel(level.find_child("SettingsPanel", true, false) as Control,
		"level_%s_%s" % [locale, view["tag"]])
	level.call("_on_settings_sound_page")
	await _frames(6)
	var sound := level.find_child("SettingsPanel", true, false) as Control
	for node_name in ["VolumeLabel_master", "VolumeLabel_music", "VolumeLabel_sfx"]:
		_text_control_check(sound.find_child(node_name, true, false) as Control, UiTypography.Role.SECONDARY,
			"level_%s_%s sound %s" % [locale, view["tag"], node_name])
	level.call("_on_settings_display_page")
	await _frames(6)
	var display := level.find_child("SettingsPanel", true, false) as Control
	for node in display.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and not button.text.is_empty():
			_text_control_check(button, UiTypography.Role.ACTION,
				"level_%s_%s display %s" % [locale, view["tag"], button.name])
	level.call("_close_settings")
	await _frames(6)
	var centre: Vector2 = Vector2(view["design"]) * 0.5
	level.call("_show_combo_popup", 3, [Rect2(centre - Vector2(18, 18), Vector2(36, 36))])
	await _frames(2)
	var combo := level.find_child("ComboPopup", true, false) as Control
	var combo_label := combo.find_child("ComboText", true, false) as Label if combo != null else null
	_text_control_check(combo_label, UiTypography.Role.HUD_LABEL,
		"level_%s_%s combo" % [locale, view["tag"]])
	level.queue_free()
	await process_frame

func _memory_combo_case(game: Node, view: Dictionary, locale: String) -> void:
	game.settings["orientation"] = view["orientation"]
	root.content_scale_size = view["design"]
	root.size = view["design"]
	game.sync_content_scale()
	game.set_locale(locale)
	var memory := (load("res://scenes/memory.tscn") as PackedScene).instantiate()
	root.add_child(memory)
	await _frames(5)
	memory.call("start_table", 1, 20261214)
	await _frames(8)
	var centre: Vector2 = Vector2(view["design"]) * 0.5
	memory.call("_show_combo_popup", 3, [Rect2(centre - Vector2(18, 18), Vector2(36, 36))])
	await _frames(2)
	var combo := memory.find_child("ComboPopup", true, false) as Control
	var combo_label := combo.find_child("ComboText", true, false) as Label if combo != null else null
	_text_control_check(combo_label, UiTypography.Role.HUD_LABEL,
		"memory_%s_%s combo" % [locale, view["tag"]])
	memory.queue_free()
	await process_frame

func _run() -> void:
	var game := root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE TYPOGRAPHY FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = game.save_path
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate(true)
	var saved_locale := Localizer.current
	game.save_path = SAVE
	game.progress = ProgressManager.new()
	var glyph_font := UiTypography.game_font(14, 1.0)
	_check(UiTypography.choose_game_font_size(14, 1.0) == 24, "1x canvas chooses the 24 px bitmap variant")
	_check(UiTypography.choose_game_font_size(14, 1.5) == 24, "1.5x canvas chooses the 24 px bitmap variant")
	_check(UiTypography.choose_game_font_size(14, 2.0) == 32, "2x canvas chooses the 32 px bitmap variant")
	_check(UiTypography.role_floor(UiTypography.Role.RIM_HINT) == 9,
		"thin HUD rim hints keep their art-specific nine-pixel type floor")
	_check(UiTypography.role_uses_game_font(UiTypography.Role.RIM_HINT),
		"rim hint labels use SettingsGlyphs rather than a platform font")
	_check(glyph_font != null and glyph_font.has_char(0x2013), "SettingsGlyphs has the generated en-dash")
	_check(glyph_font != null and glyph_font.has_char(0x00B7), "SettingsGlyphs has the generated middle-dot")
	var support_probe := Label.new()
	UiTypography.apply_role(support_probe, UiTypography.Role.BODY, 14)
	_check(support_probe.get_theme_font("font") == ThemeDB.fallback_font,
		"body role explicitly uses the deterministic bundled fallback font")
	support_probe.free()
	for view in CASES:
		for locale in ["pt", "en"]:
			await _menu_case(game, view, locale)
			await _level_case(game, view, locale)
			await _memory_combo_case(game, view, locale)
	game.settings = saved_settings
	game.progress = saved_progress
	game.save_path = saved_path
	Localizer.current = saved_locale
	for suffix in ["", ".bak", ".corrupt", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	await _frames(3)
	UiTypography.clear_cache()
	UiHelpers.clear_screen_caches()
	if _failures.is_empty():
		print("SMOKE TYPOGRAPHY OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE TYPOGRAPHY FAIL: ", failure)
	quit(1)
