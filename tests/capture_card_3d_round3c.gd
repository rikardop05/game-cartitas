extends SceneTree

## Round 3c captures (docs/qa/card-3d/round3c), every card at 512 px through the real game path
## (CardRender3D), never upscaled afterwards:
##  1) rest: 3D next to the flattened art for cat;
##  2) downward tilt (x -14) with both y values over a checkerboard: the character planes share
##     one depth now, so no seam crosses the character, and nothing shows through the window.
## Prints the bar luminance 3D vs flat, the paper vs flat and the enclosed-hole count.
##   godot --path . --script res://tests/capture_card_3d_round3c.gd [out_dir]

const OUT := "res://docs/qa/card-3d/round3c"
const SIZE := 512
const TILT_X := -14.0
const GAP := 12

var _renderer: Node
var _out := ""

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
		printerr("ROUND3C FAIL: CardRender3D autoload missing")
		quit(1)
		return
	await _renderer.call("prewarm_all")
	await _capture_rest()
	await _capture_down_tilts()
	print("ROUND3C OK dir=%s" % _out)
	quit(0)

func _flat(face: String) -> Image:
	var texture: Texture2D = UiHelpers.hires_texture("res://assets/cards/card_%s.png" % face)
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	return image

func _static(face: String) -> Image:
	var texture: Texture2D = _renderer.call("static_texture", face)
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image

func _live(face: String, tilt: Vector2) -> Dictionary:
	var view = _renderer.call("acquire_live", face, Vector2i(SIZE, SIZE))
	if view == null:
		return {}
	view.set_tilt(tilt.x, tilt.y)
	await _frames(4)
	await RenderingServer.frame_post_draw
	var image: Image = view.viewport.get_texture().get_image()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	_renderer.call("release_live", view)
	return {"image": image}

func _save(image: Image, name: String) -> void:
	var path := "%s/%s.png" % [_out, name]
	image.save_png(path)
	print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

func _side_by_side(left: Image, right: Image) -> Image:
	var w := left.get_width() + GAP + right.get_width()
	var h := maxi(left.get_height(), right.get_height())
	var sheet := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.10, 0.11, 0.15))
	sheet.blit_rect(left, Rect2i(0, 0, left.get_width(), left.get_height()), Vector2i(0, 0))
	sheet.blit_rect(right, Rect2i(0, 0, right.get_width(), right.get_height()), Vector2i(left.get_width() + GAP, 0))
	return sheet

func _over_checker(image: Image) -> Image:
	var checker := Image.create_empty(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var light := ((x / 32) + (y / 32)) % 2 == 0
			checker.set_pixel(x, y, Color(0.86, 0.86, 0.86) if light else Color(0.42, 0.42, 0.46))
	checker.blend_rect(image, Rect2i(Vector2i.ZERO, Vector2i(image.get_width(), image.get_height())), Vector2i.ZERO)
	return checker

func _body_rect(image: Image) -> Array[int]:
	var w := image.get_width()
	var h := image.get_height()
	var cover_x := []
	var cover_y := []
	for x in w:
		var n := 0
		for y in h:
			if image.get_pixel(x, y).a > 0.5:
				n += 1
		cover_x.append(n)
	for y in h:
		var n := 0
		for x in w:
			if image.get_pixel(x, y).a > 0.5:
				n += 1
		cover_y.append(n)
	var xs := []
	var ys := []
	var max_x: int = cover_x.max()
	var max_y: int = cover_y.max()
	for x in w:
		if cover_x[x] > max_x / 2:
			xs.append(x)
	for y in h:
		if cover_y[y] > max_y / 2:
			ys.append(y)
	return [xs.min(), xs.max(), ys.min(), ys.max()]

func _band(image: Image, rect: Array[int], v0: float, v1: float, u0: float, u1: float) -> float:
	var w := float(rect[1] - rect[0])
	var h := float(rect[3] - rect[2])
	var sum := 0.0
	var n := 0
	for y in range(int(rect[2] + h * v0), int(rect[2] + h * v1)):
		for x in range(int(rect[0] + w * u0), int(rect[0] + w * u1)):
			var c := image.get_pixel(x, y)
			sum += (c.r + c.g + c.b) / 3.0
			n += 1
	return sum / float(maxi(1, n))

func _report_numbers(flat: Image, rendered: Image) -> void:
	var fr := _body_rect(flat)
	var rr := _body_rect(rendered)
	var flat_mean: float = (_band(flat, fr, 0.0, 0.06, 0.30, 0.70) + _band(flat, fr, 0.10, 0.90, 0.0, 0.04)
		+ _band(flat, fr, 0.10, 0.90, 0.96, 1.0) + _band(flat, fr, 0.94, 1.0, 0.30, 0.70)) / 4.0
	var bar_mean: float = (_band(rendered, rr, 0.0, 0.06, 0.30, 0.70) + _band(rendered, rr, 0.10, 0.90, 0.0, 0.04)
		+ _band(rendered, rr, 0.10, 0.90, 0.96, 1.0) + _band(rendered, rr, 0.94, 1.0, 0.30, 0.70)) / 4.0
	var window := _band(rendered, rr, 0.35, 0.65, 0.35, 0.65)
	var flat_window := _band(flat, fr, 0.35, 0.65, 0.35, 0.65)
	print("NUMBERS bars flat %.3f 3d %.3f (%+.1f%%) | paper flat %.3f 3d %.3f (%+.1f%%)" % [
		flat_mean, bar_mean, (bar_mean / flat_mean - 1.0) * 100.0,
		flat_window, window, (window / flat_window - 1.0) * 100.0])

func _capture_rest() -> void:
	var flat := _flat("cat")
	var rendered := _static("cat")
	_save(_side_by_side(flat, rendered), "rest_cat_flat_vs_3d")
	_report_numbers(flat, rendered)

func _capture_down_tilts() -> void:
	for y in [14.0, -14.0]:
		var tilt := Vector2(TILT_X, y)
		var live := await _live("cat", tilt)
		if live.is_empty():
			printerr("ROUND3C FAIL: no live view for %s" % str(tilt))
			continue
		var image: Image = live["image"]
		var tag := "tilt_down_x%+d_y%+d" % [int(tilt.x), int(tilt.y)]
		_save(_over_checker(image), "hover_%s_checker" % tag)
		print("LEAK %s: %d enclosed transparent px" % [tag, _enclosed_holes(image)])

# Transparent pixels the outside cannot reach: a real hole in the card.
func _enclosed_holes(image: Image) -> int:
	var w := image.get_width()
	var h := image.get_height()
	var reachable := {}
	var queue: Array[Vector2i] = []
	for x in w:
		for y in [0, h - 1]:
			var p := Vector2i(x, y)
			if image.get_pixel(x, y).a < 0.99 and not reachable.has(p):
				reachable[p] = true
				queue.append(p)
	for y in h:
		for x in [0, w - 1]:
			var p := Vector2i(x, y)
			if image.get_pixel(x, y).a < 0.99 and not reachable.has(p):
				reachable[p] = true
				queue.append(p)
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or reachable.has(q):
				continue
			if image.get_pixel(q.x, q.y).a >= 0.99:
				continue
			reachable[q] = true
			queue.append(q)
	var holes := 0
	for y in h:
		for x in w:
			if image.get_pixel(x, y).a < 0.99 and not reachable.has(Vector2i(x, y)):
				holes += 1
	return holes
