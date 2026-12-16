extends SceneTree

## Windowed captures of the real 3D card itself (docs/qa/card-3d): flattened PNG side by side with
## the 3D rest render for cat, rhino and back, a 50 percent overlay of both, the edge position
## error, live views with a 14 degree tilt on x and y with shine and holo on, one flip caught
## mid-turn and one live card at 512 px over a checkerboard (alpha check). 1920x1080 and
## 1080x1920. Kept apart from tests/capture_card_3d.gd (the level-screen integration captures).
##   godot --path . --script res://tests/capture_card_3d_rest.gd [out_dir]

const VIEWS := [
	{"tag": "landscape_1920x1080", "window": Vector2i(1920, 1080)},
	{"tag": "portrait_1080x1920", "window": Vector2i(1080, 1920)},
]
const FACES := ["cat", "rhino", "back"]
const OUT := "res://docs/qa/card-3d"
const TILT_DEG := 14.0
const EDGE_LIMIT := 0.01   # 1 percent of the card size, the position goal

var _renderer: Node
var _out := ""
var _view_tag := ""
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	if _renderer == null:
		printerr("CAPTURE CARD 3D FAIL: CardRender3D autoload missing")
		quit(1)
		return
	await _renderer.call("prewarm_all")
	_check_static_alpha()
	for view in VIEWS:
		await _set_view(view)
		await _capture()
	if _failures.is_empty():
		print("CAPTURE CARD 3D OK dir=%s" % _out)
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE CARD 3D FAIL: " + failure)
	quit(1)

# The static texture keeps the transparent margin: the corner pixel must have alpha 0.
func _check_static_alpha() -> void:
	if not bool(_renderer.call("can_render")):
		print("ALPHA SKIP: no renderer (headless keeps the flattened PNG)")
		return
	var texture = _renderer.call("static_texture", "cat")
	if texture == null or not (texture is Texture2D):
		_failures.append("static cat texture missing")
		return
	var image: Image = texture.get_image()
	if image == null:
		_failures.append("static cat texture has no image")
		return
	var corner := image.get_pixel(0, 0)
	var bottom := image.get_pixel(image.get_width() - 1, image.get_height() - 1)
	print("ALPHA static cat %dx%d format=%s corner=%s bottom=%s" % [
		image.get_width(), image.get_height(), str(image.get_format()), str(corner), str(bottom)])
	if corner.a > 0.01 or bottom.a > 0.01:
		_failures.append("static texture corner is not transparent (a=%.2f/%.2f)" % [corner.a, bottom.a])
	if image.get_format() != Image.FORMAT_RGBA8:
		_failures.append("static texture is not RGBA8 (%s)" % str(image.get_format()))

func _set_view(view: Dictionary) -> void:
	_view_tag = str(view["tag"])
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(view["window"])
	root.size = view["window"]
	await _frames(6)
	print("VIEW %s requested=%s real=%s oversample=%.1f" % [_view_tag, str(view["window"]), str(root.size), UiHelpers.ui_oversample()])

func _shot(tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s_%s.png" % [_out, tag, _view_tag]
	var err := image.save_png(path)
	if err != OK:
		_failures.append("%s: could not save %s (err %d)" % [_view_tag, path, err])
	else:
		print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

func _capture() -> void:
	var old := current_scene
	if old != null:
		old.queue_free()
	var screen := Control.new()
	screen.name = "Card3DCapture"
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(screen)
	current_scene = screen
	var bg := ColorRect.new()
	bg.color = Color("#1b1e2a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(bg)
	var size := Vector2(root.size)
	var margin := 20.0
	var cell := clampf(minf((size.x - margin * 2.0) / 5.2, (size.y - margin * 2.0) / 4.6), 72.0, 240.0)
	var page := VBoxContainer.new()
	page.name = "Page"
	page.position = Vector2(margin, margin)
	page.size = size - Vector2(margin * 2.0, margin * 2.0)
	page.add_theme_constant_override("separation", 8)
	screen.add_child(page)
	var live_views: Array[CardLiveView] = []
	var flip_view: CardLiveView = null
	for face in FACES:
		var row := HBoxContainer.new()
		row.name = "Rest_%s" % face
		row.add_theme_constant_override("separation", 8)
		page.add_child(row)
		row.add_child(_cell_label(face, cell))
		var flat := UiHelpers.hires_texture("res://assets/cards/card_%s.png" % face)
		row.add_child(_texture_cell(flat, cell, "flat"))
		var rendered: Texture2D = _renderer.call("static_texture", face)
		row.add_child(_texture_cell(rendered, cell, "3d"))
		row.add_child(_texture_cell(_overlay_texture(face, flat, rendered), cell, "overlay"))
		_report(face, flat, rendered)
	# Live views: strong tilt on both axes, shine and holo on; the cat flips during the shot.
	var live_row := HBoxContainer.new()
	live_row.name = "Live"
	live_row.add_theme_constant_override("separation", 10)
	page.add_child(live_row)
	var live_px := Vector2i(clampi(int(cell), 64, 512), clampi(int(cell), 64, 512))
	for face in FACES:
		var view: CardLiveView = _renderer.call("acquire_live", face, live_px)
		if view == null:
			_failures.append("%s: no live view for %s" % [_view_tag, face])
			continue
		live_views.append(view)
		view.set_tilt(TILT_DEG, TILT_DEG)
		view.set_shine(1.0)
		view.set_holo(0.6, 0.7)
		live_row.add_child(_texture_cell(view.texture, cell, "live_%s" % face, view))
		if face == "cat":
			flip_view = view
	if flip_view != null:
		flip_view.flip_to("rhino", 1.2)
	await _frames(26)   # ~mid-turn of the 1.2 s flip
	await _shot("card3d_rest_tilt_flip")
	for view in live_views:
		_renderer.call("release_live", view)
	await _frames(2)
	await _checker_live()

# One live card at 512 px over a checkerboard, saved straight from its viewport: proves the alpha.
func _checker_live() -> void:
	var view: CardLiveView = _renderer.call("acquire_live", "cat", Vector2i(512, 512))
	if view == null or view.viewport == null:
		_failures.append("%s: no live view for the checker capture" % _view_tag)
		return
	view.set_tilt(0.0, 0.0)
	view.set_shine(0.0)
	view.set_holo(0.0, 0.0)
	await _frames(3)
	await RenderingServer.frame_post_draw
	var card_image := view.viewport.get_texture().get_image()
	var size := view.viewport.size
	_renderer.call("release_live", view)
	if card_image == null:
		_failures.append("%s: checker capture could not read the live viewport" % _view_tag)
		return
	if card_image.get_format() != Image.FORMAT_RGBA8:
		card_image.convert(Image.FORMAT_RGBA8)
	var corner := card_image.get_pixel(0, 0)
	print("ALPHA live %s %dx%d corner=%s" % [_view_tag, size.x, size.y, str(corner)])
	if corner.a > 0.01:
		_failures.append("%s: live viewport corner is not transparent (a=%.2f)" % [_view_tag, corner.a])
	var checker := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var block := 32
	for y in size.y:
		for x in size.x:
			var light := ((x / block) + (y / block)) % 2 == 0
			checker.set_pixel(x, y, Color(0.86, 0.86, 0.86) if light else Color(0.42, 0.42, 0.46))
	checker.blend_rect(card_image, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	var path := "%s/checker_live_512_%s.png" % [_out, _view_tag]
	var err := checker.save_png(path)
	if err != OK:
		_failures.append("%s: could not save %s (err %d)" % [_view_tag, path, err])
	else:
		print("SHOT %s %dx%d" % [path, size.x, size.y])

func _cell_label(text: String, cell: float) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(minf(cell, 76.0), cell)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("#e8d9b0"))
	return label

func _texture_cell(texture: Texture2D, cell: float, tag: String, view: CardLiveView = null) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = Vector2(cell, cell)
	rect.size = Vector2(cell, cell)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.set_meta("tag", tag)
	if view != null:
		rect.set_meta("view", view)
	return rect

# 50 percent overlay of the flattened art and the render, both already in the same square space.
func _overlay_texture(face: String, flat: Texture2D, rendered: Texture2D) -> Texture2D:
	if flat == null or rendered == null:
		return null
	var a := _image_of(flat)
	var b := _image_of(rendered)
	if a == null or b == null:
		return null
	a.resize(b.get_width(), b.get_height(), Image.INTERPOLATE_BILINEAR)
	var mixed := Image.create(b.get_width(), b.get_height(), false, Image.FORMAT_RGBA8)
	for y in b.get_height():
		for x in b.get_width():
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			mixed.set_pixel(x, y, Color(
				(ca.r + cb.r) * 0.5, (ca.g + cb.g) * 0.5, (ca.b + cb.b) * 0.5,
				maxf(ca.a, cb.a) * 0.5 + 0.5))
	mixed.save_png("%s/debug_overlay_%s.png" % [_out, face])
	return ImageTexture.create_from_image(mixed)

func _image_of(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image == null:
		return null
	if image.is_compressed():
		image.decompress()
	return image

# Art match (aligned by the opaque body) plus the border position error (unaligned, same space).
func _report(face: String, flat: Texture2D, rendered: Texture2D) -> void:
	if flat == null or rendered == null:
		return
	var a := _image_of(flat)
	var b := _image_of(rendered)
	if a == null or b == null:
		return
	a.resize(b.get_width(), b.get_height(), Image.INTERPOLATE_BILINEAR)
	# Debug pair at the render resolution, for tuning the camera / light against the flat art.
	a.save_png("%s/debug_flat_%s.png" % [_out, face])
	b.save_png("%s/debug_3d_%s.png" % [_out, face])
	_report_edges(face, a, b)
	var ab := _opaque_bounds(a)
	var bb := _opaque_bounds(b)
	if ab.is_empty() or bb.is_empty():
		return
	var total := 0.0
	var count := 0
	for y in range(bb[2], bb[3], 2):
		for x in range(bb[0], bb[1], 2):
			var u := (float(x) - float(bb[0])) / float(maxi(1, bb[1] - bb[0]))
			var v := (float(y) - float(bb[2])) / float(maxi(1, bb[3] - bb[2]))
			var fx := clampi(ab[0] + int(u * float(ab[1] - ab[0])), 0, a.get_width() - 1)
			var fy := clampi(ab[2] + int(v * float(ab[3] - ab[2])), 0, a.get_height() - 1)
			var ca := a.get_pixel(fx, fy)
			var cb := b.get_pixel(x, y)
			# Both opaque: the error of the painted card itself, not of the transparent margin.
			if ca.a < 0.5 or cb.a < 0.5:
				continue
			total += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			count += 3
	print("DIFF %s flat vs 3d: %.4f" % [face, total / float(maxi(1, count))])

# How far each border of the render sits from the flattened art's border, relative to the card
# width. Both images share the 512 square, so this measures the real framing error.
func _report_edges(face: String, a: Image, b: Image) -> void:
	var ab := _opaque_bounds(a)
	var bb := _opaque_bounds(b)
	if ab.is_empty() or bb.is_empty():
		return
	var card := float(maxi(1, ab[1] - ab[0]))
	var worst := 0.0
	var parts: Array[String] = []
	for edge in ["left", "right", "top", "bottom"]:
		var fa := ab[0] if edge == "left" else ab[1] if edge == "right" else ab[2] if edge == "top" else ab[3]
		var fb := bb[0] if edge == "left" else bb[1] if edge == "right" else bb[2] if edge == "top" else bb[3]
		var error := absf(float(fb - fa)) / card
		worst = maxf(worst, error)
		parts.append("%s %.2f%%" % [edge, error * 100.0])
	print("EDGE %s %s (limit %.0f%%)" % [face, " ".join(parts), EDGE_LIMIT * 100.0])
	if worst > EDGE_LIMIT:
		_failures.append("%s: border position error %.2f%% over the %.0f%% limit" % [face, worst * 100.0, EDGE_LIMIT * 100.0])

# [x0, x1, y0, y1] of the pixels with alpha over half, trimming stray slivers.
func _opaque_bounds(image: Image) -> Array[int]:
	var x0 := image.get_width()
	var x1 := -1
	var y0 := image.get_height()
	var y1 := -1
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			if image.get_pixel(x, y).a > 0.5:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	if x1 < 0:
		return []
	return [x0, x1, y0, y1]
