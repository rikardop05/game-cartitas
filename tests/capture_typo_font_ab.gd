extends SceneTree

## A/B proof of premultiplied multi-size SettingsGlyphs: linear vs. linear + FontFile mipmaps.
## Windowed GPU capture. Usage: godot --path . --script res://tests/capture_typo_font_ab.gd -- <out_dir>

const Typography := preload("res://scripts/ui/ui_typography.gd")
const Settings := preload("res://scripts/ui/settings_ui.gd")
const ROWS := [
	"Idioma: Português",
	"Orientação: Paisagem",
	"Ambient effects: On",
	"Apagar progresso",
]

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _label(text: String, position: Vector2, width: float, name: String) -> void:
	var button := Button.new()
	button.name = name
	button.text = text
	button.position = position
	button.size = Vector2(width, 36.0)
	button.custom_minimum_size = button.size
	Settings.apply_row(button, Settings.Kind.OPTION, 36, Color.WHITE)
	Settings.apply_font(button, 14, Typography.Role.ACTION)
	Settings.fit_text(button, Settings.Kind.OPTION, 36, 14, width)
	root.add_child(button)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/typography/fix/01-settings-font/ab"
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(640, 360))
	root.size = Vector2i(640, 360)
	root.content_scale_size = Vector2i(640, 360)
	var background := ColorRect.new()
	background.color = Color("#25211d")
	background.size = Vector2(640, 360)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(background)
	for entry in [
		{"title": "Linear", "x": 14.0, "mipmaps": false, "prefix": "linear"},
		{"title": "Linear + mipmaps", "x": 326.0, "mipmaps": true, "prefix": "mipmaps"},
	]:
		Typography.set_mipmaps_enabled(bool(entry["mipmaps"]))
		var heading := Label.new()
		heading.text = str(entry["title"])
		heading.position = Vector2(float(entry["x"]), 8.0)
		heading.size = Vector2(290.0, 25.0)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		heading.add_theme_font_size_override("font_size", 16)
		heading.add_theme_color_override("font_color", Color.WHITE)
		root.add_child(heading)
		for i in ROWS.size():
			_label(ROWS[i], Vector2(float(entry["x"]), 42.0 + float(i) * 47.0), 290.0,
				"%s_%d" % [str(entry["prefix"]), i])
	await _frames(8)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/linear_vs_mipmaps.png" % out)
	# 3x crops make edge pixels inspectable without any screenshot rescaling.
	for i in ROWS.size():
		var y := 42 + i * 47
		var crop := image.get_region(Rect2i(14, y, 602, 36))
		crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s/linear_vs_mipmaps_row%d_crop3x.png" % [out, i + 1])
	Typography.set_mipmaps_enabled(false)
	print("TYPO FONT A/B CAPTURE DONE ", out)
	quit(0)
