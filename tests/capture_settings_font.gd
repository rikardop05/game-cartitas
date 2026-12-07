extends SceneTree

## Proof capture of the Settings bitmap font (assets/ui/settings/font/settings_glyphs.fnt): four
## Labels in pt with accents/cedilla/tilde, at two sizes, over a dark backdrop and over the
## option_normal row art. Windowed (GPU), 640x360 design at x2. Usage:
##   godot --path . --script tests/capture_settings_font.gd -- <out_png_absolute>
## Keep a short timeout when running it.

const FONT := "res://assets/ui/settings/font/settings_glyphs.fnt"
const ROW_ART := "res://assets/ui/settings/option_normal.png"
const LINES := ["Configuração", "Idioma: Português", "Efeitos de ambiente: Ligado", "Resetar Progresso",
	"Language", "Progresso", "Ligado", "pqgjy"]
# Two lines in one Label: the tails of the first must clear the tallest accents of the second.
const STACKED := "pqgjy Language\nÁÔÉ Configuração"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/settings_font.png"
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var font := load(FONT) as Font
	if font == null:
		print("FONT LOAD FAIL")
		quit(1)
		return
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.1, 0.12)
	bg.size = Vector2(640, 360)
	root.add_child(bg)
	var col := VBoxContainer.new()
	col.position = Vector2(12, 4)
	col.add_theme_constant_override("separation", 0)
	root.add_child(col)
	for line in LINES:
		col.add_child(_label(font, line, 18))
	var row_tex := load(ROW_ART) as Texture2D
	var y := 6.0
	for line in LINES:
		var row := TextureRect.new()
		row.texture = row_tex
		row.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		row.stretch_mode = TextureRect.STRETCH_SCALE
		row.position = Vector2(352, y)
		row.size = Vector2(270, 270.0 * 126.0 / 977.0)
		root.add_child(row)
		var label := _label(font, line, 14)
		label.position = row.position
		label.size = row.size
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		root.add_child(label)
		y += 40.0
	var stacked := _label(font, STACKED, 22)
	stacked.position = Vector2(12, 196)
	root.add_child(stacked)
	var small := VBoxContainer.new()
	small.position = Vector2(12, 268)
	small.add_theme_constant_override("separation", 0)
	root.add_child(small)
	for line in ["Language: English", "Resetar Progresso", "pqgjy"]:
		small.add_child(_label(font, line, 14))
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("CAPTURE SETTINGS FONT DONE ", out)
	quit(0)

func _label(font: Font, text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	return label
