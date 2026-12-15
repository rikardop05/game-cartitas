extends SceneTree

## Native-window proof for the Settings plate on a Note9-sized portrait viewport.
## Usage: godot --path . --script res://tests/capture_typo_note9.gd -- <out_dir> <before|after>

const Typography := preload("res://scripts/ui/ui_typography.gd")
const OPTION_SLICES := [[0, 110, true], [110, 867, false], [867, 977, true]]
const OPTION_MARGINS := Rect2(0.098, 0.20, 0.098, 0.20)
const RESET_MARGINS := Rect2(0.114, 0.18, 0.114, 0.18)
const NOTE9_WINDOW := Vector2i(1080, 2220)
const DESIGN_SIZE := Vector2i(360, 640)
const SAVE := "user://capture_typo_note9_save.json"

var _measurements: Array[Dictionary] = []

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _safe_file_component(value: String) -> String:
	return value.to_lower().replace(" ", "_").replace(":", "").replace("/", "_")

func _physical_rect(control: Control, local_rect: Rect2) -> Rect2i:
	var transform := root.get_final_transform() * control.get_global_transform_with_canvas()
	var p0 := transform * local_rect.position
	var p1 := transform * Vector2(local_rect.end.x, local_rect.position.y)
	var p2 := transform * local_rect.end
	var p3 := transform * Vector2(local_rect.position.x, local_rect.end.y)
	var left := floori(minf(minf(p0.x, p1.x), minf(p2.x, p3.x)))
	var top := floori(minf(minf(p0.y, p1.y), minf(p2.y, p3.y)))
	var right := ceili(maxf(maxf(p0.x, p1.x), maxf(p2.x, p3.x)))
	var bottom := ceili(maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y)))
	return Rect2i(left, top, maxi(1, right - left), maxi(1, bottom - top))

func _source_inner_rect(style: NativeBarStyle, kind: String, rect: Rect2) -> Rect2:
	var drawn := style.drawn_rect(rect)
	var source_size := style.texture.get_size() if style.texture != null else Vector2.ONE
	var left_fraction := 0.0
	var right_fraction := 0.0
	var top_fraction := 0.0
	var bottom_fraction := 0.0
	if kind == "reset":
		left_fraction = RESET_MARGINS.position.x
		right_fraction = RESET_MARGINS.size.x
		top_fraction = RESET_MARGINS.position.y
		bottom_fraction = RESET_MARGINS.size.y
	else:
		left_fraction = float(OPTION_SLICES[0][1]) / source_size.x
		right_fraction = 1.0 - float(OPTION_SLICES[2][0]) / source_size.x
		top_fraction = OPTION_MARGINS.position.y
		bottom_fraction = OPTION_MARGINS.size.y
	return Rect2(drawn.position + Vector2(drawn.size.x * left_fraction, drawn.size.y * top_fraction),
		Vector2(drawn.size.x * maxf(0.0, 1.0 - left_fraction - right_fraction),
			drawn.size.y * maxf(0.0, 1.0 - top_fraction - bottom_fraction)))

func _measure_and_crop(image: Image, control: Control, label_control: Control, tag: String,
		locale: String, mode: String, out: String, menu: Control) -> void:
	var text_rect := Typography.visual_text_rect(label_control)
	var inner := Rect2()
	var style := control.get_theme_stylebox("normal") as NativeBarStyle if control is Button else null
	if style != null:
		var kind := "reset" if control.name == "ResetButton" else "option"
		inner = _source_inner_rect(style, kind, Rect2(Vector2.ZERO, control.size))
	else:
		# The title's painted header has a fixed free-stone section between its ornaments.
		var header := control.find_child("TitleArt", true, false) as Control
		if header != null:
			var h := float(header.size.y)
			var scale := h / 182.0
			var left := 200.0 * scale
			var right := 155.0 * scale
			inner = Rect2(left, 0.0, maxf(1.0, control.size.x - left - right), control.size.y)
		else:
			inner = Rect2(Vector2.ZERO, control.size)
	var parent_rect := Rect2(label_control.position + text_rect.position, text_rect.size) if label_control != control else text_rect
	if control is Button:
		parent_rect = Typography.visual_text_rect(control)
	# Crops retain native screenshot pixels, not a rescaled crop. Include the plate around each line.
	var crop_local := style.drawn_rect(Rect2(Vector2.ZERO, control.size)) if style != null \
		else Rect2(Vector2.ZERO, control.size)
	var crop_rect := _physical_rect(control, crop_local).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if crop_rect.has_area():
		image.get_region(crop_rect).save_png("%s/%s_%s_%s_1to1.png" % [out, mode, locale, tag])
	var left_clearance := parent_rect.position.x - inner.position.x
	var right_clearance := inner.end.x - parent_rect.end.x
	var left_pct := 100.0 * left_clearance / maxf(1.0, inner.size.x)
	var right_pct := 100.0 * right_clearance / maxf(1.0, inner.size.x)
	var vertical_delta := parent_rect.get_center().y - inner.get_center().y
	var text: String = (control as Button).text if control is Button else str(label_control.get("text"))
	if control.name == "OptionsTitle":
		text = str(control.get_meta("label", ""))
	var result := {
		"locale": locale, "mode": mode, "tag": tag, "text": text,
		"inner_rect_design": inner, "text_rect_design": parent_rect,
		"inner_rect_screen": _physical_rect(control, inner), "text_rect_screen": _physical_rect(control, parent_rect),
		"left_pct": left_pct, "right_pct": right_pct, "vertical_delta_design": vertical_delta,
		"vertical_delta_screen": vertical_delta * root.get_final_transform().get_scale().y,
		"pass": left_pct >= 10.0 and right_pct >= 10.0 and absf(vertical_delta) * root.get_final_transform().get_scale().y <= 2.0,
		"button_size": control.size, "render_font_size": label_control.get_theme_font_size("font_size"),
	}
	_measurements.append(result)
	print("TYPO_METRIC ", JSON.stringify(result))

func _apply_before_look(menu: Control) -> void:
	var original := load("res://assets/ui/settings/font/settings_glyphs.fnt") as Font
	for node in menu.find_children("*", "Button", true, false):
		var button := node as Button
		if button == null or button.text.is_empty() or button.get_node_or_null("TypographyText") == null:
			continue
		var painted := button.get_node("TypographyText") as Label
		button.remove_child(painted)
		painted.free()
		button.add_theme_font_override("font", original)
		button.add_theme_font_size_override("font_size", 16)
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(color_name, Color.WHITE)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	var title := menu.find_child("OptionsTitle", true, false) as Control
	var title_label := title.find_child("TitleText", true, false) as Label if title != null else null
	if title != null and title_label != null:
		title_label.add_theme_font_override("font", original)
		title_label.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		var scale := title.size.y / 182.0
		var left := SettingsUi.HEADER_LEFT_SRC * scale
		var right := SettingsUi.HEADER_RIGHT_SRC * scale
		var size := int(round(title.size.y * 0.62))
		var width := original.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		while size > 9 and left + right + width + 18.0 > 255.0:
			size -= 1
			width = original.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		title_label.add_theme_font_size_override("font_size", size)
		var old_title_width := maxf(floorf(649.0 * scale), ceilf(left + right + width + 18.0))
		title.custom_minimum_size.x = old_title_width
		title.size.x = old_title_width
		var art := title.find_child("TitleArt", true, false) as Control
		if art != null:
			art.size.x = old_title_width
		title_label.position = Vector2(left, 0.0)
		title_label.size = Vector2(maxf(8.0, old_title_width - left - right), title.size.y)
	# Restore the pre-fix portrait panel geometry so this is a real before/after comparison.
	var panel := menu.find_child("OptionsPanel", true, false) as Control
	if panel != null:
		panel.custom_minimum_size.x = 344.0
		panel.size.x = 344.0
		var body := panel.find_child("Body", true, false) as MarginContainer
		if body != null:
			var old_side := int(round(344.0 * 0.117))
			body.add_theme_constant_override("margin_left", old_side)
			body.add_theme_constant_override("margin_right", old_side)

func _capture_locale(game: Node, out: String, mode: String, locale: String) -> void:
	game.set_locale(locale)
	game.settings["orientation"] = "landscape"
	var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(12)
	menu.call("_on_options")
	await _frames(16)
	if mode == "before":
		_apply_before_look(menu)
		await _frames(8)
	var image := root.get_texture().get_image()
	var full_path := "%s/%s_%s_portrait_1080x2220_options.png" % [out, mode, locale]
	image.save_png(full_path)
	print("NOTE9_SHOT ", full_path, " size=", image.get_size(), " window=", DisplayServer.window_get_size(),
		" viewport=", root.size, " design=", root.content_scale_size, " selected=", game.settings.get("orientation"),
		" final=", root.get_final_transform())
	var panel := menu.find_child("OptionsPanel", true, false) as Control
	var title := panel.find_child("OptionsTitle", true, false) as Control if panel != null else null
	if title != null:
		var title_text := title.find_child("TitleText", true, false) as Control
		if title_text != null:
			_measure_and_crop(image, title, title_text, "settings", locale, mode, out, menu)
	for tag in ["LanguageButton", "OrientationButton", "SoundPageButton", "DisplayPageButton", "ResetButton"]:
		var button := panel.find_child(tag, true, false) as Button if panel != null else null
		if button == null:
			continue
		var render_label := button.get_node_or_null("TypographyText") as Control
		if render_label == null:
			render_label = button
		_measure_and_crop(image, button, render_label, _safe_file_component(tag), locale, mode, out, menu)
	menu.queue_free()
	await _frames(2)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/typography/fix/01-settings-font/device"
	var mode: String = args[1] if args.size() > 1 else "after"
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(NOTE9_WINDOW)
	var game := root.get_node("Game")
	var saved_path: String = game.save_path
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate(true)
	var saved_locale := Localizer.current
	game.save_path = SAVE
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true
	game.settings["orientation"] = "portrait"
	game.sync_content_scale()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = DESIGN_SIZE
	for locale in ["pt", "en"]:
		await _capture_locale(game, out, mode, locale)
	game.settings = saved_settings
	game.progress = saved_progress
	game.save_path = saved_path
	Localizer.current = saved_locale
	print("NOTE9_TYPO_CAPTURE_DONE mode=", mode, " checks=", _measurements.size())
	quit(0)
