extends SceneTree

## Captures the character-forward-tilt comparison into docs/qa/card-3d/tilt_compare.

const OUT_DIR := "res://docs/qa/card-3d/tilt_compare"
const SIZE := 512
const MAX_CARD_TILT := 14.0
const FORWARD_ANGLES := [8.0, 12.0, 16.0]
const CARD_TILTS := [
	Vector2(MAX_CARD_TILT, MAX_CARD_TILT),
	Vector2(MAX_CARD_TILT, -MAX_CARD_TILT),
	Vector2(-MAX_CARD_TILT, MAX_CARD_TILT),
	Vector2(-MAX_CARD_TILT, -MAX_CARD_TILT),
]
const ROW_NAMES := [
	"Repouso",
	"X +14° / Y +14°",
	"X +14° / Y -14°",
	"X -14° / Y +14°",
	"X -14° / Y -14°",
]

var _renderer: Node
var _out := ""
var _captures: Dictionary = {}

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _run() -> void:
	_out = ProjectSettings.globalize_path(OUT_DIR)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	if _renderer == null or not _renderer.call("can_render"):
		printerr("TILT COMPARE FAIL: a real CardRender3D renderer is required")
		quit(1)
		return
	var views: Array[CardLiveView] = []
	for i in FORWARD_ANGLES.size():
		var view: CardLiveView = _renderer.call("acquire_live", "cat", Vector2i(SIZE, SIZE))
		if view == null:
			printerr("TILT COMPARE FAIL: could not acquire a 512 px live card")
			quit(1)
			return
		views.append(view)
	for column in FORWARD_ANGLES.size():
		var angle: float = FORWARD_ANGLES[column]
		var view: CardLiveView = views[column]
		if column == 0:
			await _capture_view(view, 0.0, Vector2.ZERO, "reference_rest")
		await _capture_view(view, angle, Vector2.ZERO, "rest")
		for card_tilt in CARD_TILTS:
			var tag := "tilt_x%+d_y%+d" % [int(card_tilt.x), int(card_tilt.y)]
			await _capture_view(view, angle, card_tilt, tag)
	for view in views:
		_renderer.call("release_live", view)
	await _make_comparison_sheet()
	print("TILT COMPARE OK dir=%s" % _out)
	quit(0)

func _capture_view(view: CardLiveView, forward_angle: float, card_tilt: Vector2, pose: String) -> void:
	view.set_face("cat")
	view.set_character_forward_tilt(forward_angle)
	view.set_tilt(card_tilt.x, card_tilt.y)
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image: Image = view.viewport.get_texture().get_image()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var angle_tag := "%02d" % int(forward_angle)
	var filename := "cat_%s_%s_512.png" % [angle_tag, pose]
	var path := "%s/%s" % [_out, filename]
	var error := image.save_png(path)
	if error != OK:
		printerr("TILT COMPARE FAIL: could not save %s" % path)
		return
	_captures["%d_%s" % [int(forward_angle), pose]] = image.duplicate()
	print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

func _make_comparison_sheet() -> void:
	var sheet_view := SubViewport.new()
	sheet_view.size = Vector2i(1920, 1080)
	sheet_view.transparent_bg = false
	sheet_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sheet_view)
	var canvas := Control.new()
	canvas.position = Vector2.ZERO
	canvas.size = Vector2(1920.0, 1080.0)
	sheet_view.add_child(canvas)
	var background := ColorRect.new()
	background.position = Vector2.ZERO
	background.size = Vector2(1920.0, 1080.0)
	background.color = Color(0.075, 0.085, 0.105)
	canvas.add_child(background)
	var header_height := 56.0
	var row_height := (1080.0 - header_height) / 5.0
	var col_width := 640.0
	for column in 3:
		var header := _label("%d°" % int(FORWARD_ANGLES[column]),
			Rect2(Vector2(column * col_width, 6.0), Vector2(col_width, 42.0)), 28)
		canvas.add_child(header)
	for row in 5:
		var y := header_height + row * row_height
		var stripe := ColorRect.new()
		stripe.position = Vector2(0.0, y)
		stripe.size = Vector2(1920.0, row_height)
		stripe.color = Color(0.10, 0.115, 0.14) if row % 2 == 0 else Color(0.08, 0.095, 0.12)
		canvas.add_child(stripe)
		canvas.add_child(_label(ROW_NAMES[row], Rect2(Vector2(8.0, y + 6.0), Vector2(190.0, row_height - 12.0)), 17, false))
		for column in 3:
			var pose := "rest" if row == 0 else "tilt_x%+d_y%+d" % [int(CARD_TILTS[row - 1].x), int(CARD_TILTS[row - 1].y)]
			var image: Image = _captures["%d_%s" % [int(FORWARD_ANGLES[column]), pose]]
			var texture := ImageTexture.create_from_image(image)
			var card := TextureRect.new()
			card.texture = texture
			card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			card.position = Vector2(column * col_width + 250.0, y + 6.0)
			card.size = Vector2(184.0, row_height - 12.0)
			canvas.add_child(card)
	await _frames(2)
	await RenderingServer.frame_post_draw
	var sheet := sheet_view.get_texture().get_image()
	var path := "%s/tilt_compare_1920x1080.png" % _out
	var error := sheet.save_png(path)
	if error != OK:
		printerr("TILT COMPARE FAIL: could not save %s" % path)
	else:
		print("SHOT %s %dx%d" % [path, sheet.get_width(), sheet.get_height()])
	sheet_view.queue_free()
	await _frames(2)

func _label(value: String, rect: Rect2, font_size: int, centered: bool = true) -> Label:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", ThemeDB.fallback_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.89))
	return label
