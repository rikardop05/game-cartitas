extends SceneTree

## Round 3d captures (docs/qa/card-3d/round3d): the 3D card at 512 px through the real game path
## (CardRender3D), 14 degrees on x and y in the four quadrants over a checkerboard, plus a 2x
## crop of the bottom bar region of each (the character must run into the bar: no paper strip,
## no seam). The rest pose gets the same pair. Prints the enclosed-hole count per pose.
##   godot --path . --script res://tests/capture_card_3d_round3d.gd [out_dir]

const OUT := "res://docs/qa/card-3d/round3d"
const SIZE := 512
const TILT_DEG := 14.0
const CROP_SCALE := 2.0
const CROP_TOP := 0.62   # bottom 38 percent of the card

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
		printerr("ROUND3D FAIL: CardRender3D autoload missing")
		quit(1)
		return
	await _renderer.call("prewarm_all")
	await _capture(Vector2.ZERO, "rest")
	for tilt in [Vector2(TILT_DEG, TILT_DEG), Vector2(TILT_DEG, -TILT_DEG),
			Vector2(-TILT_DEG, TILT_DEG), Vector2(-TILT_DEG, -TILT_DEG)]:
		await _capture(tilt, "tilt_x%+d_y%+d" % [int(tilt.x), int(tilt.y)])
	print("ROUND3D OK dir=%s" % _out)
	quit(0)

func _live(tilt: Vector2) -> Image:
	var view = _renderer.call("acquire_live", "cat", Vector2i(SIZE, SIZE))
	if view == null:
		return null
	view.set_tilt(tilt.x, tilt.y)
	await _frames(4)
	await RenderingServer.frame_post_draw
	var image: Image = view.viewport.get_texture().get_image()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	_renderer.call("release_live", view)
	return image

func _over_checker(image: Image) -> Image:
	var checker := Image.create_empty(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var light := ((x / 32) + (y / 32)) % 2 == 0
			checker.set_pixel(x, y, Color(0.86, 0.86, 0.86) if light else Color(0.42, 0.42, 0.46))
	checker.blend_rect(image, Rect2i(Vector2i.ZERO, Vector2i(image.get_width(), image.get_height())), Vector2i.ZERO)
	return checker

func _save(image: Image, name: String) -> void:
	var path := "%s/%s.png" % [_out, name]
	image.save_png(path)
	print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

func _capture(tilt: Vector2, tag: String) -> void:
	var image := await _live(tilt)
	if image == null:
		printerr("ROUND3D FAIL: no live view for %s" % tag)
		return
	_save(_over_checker(image), "hover_%s_checker" % tag)
	var top := int(SIZE * CROP_TOP)
	var crop := image.get_region(Rect2i(0, top, SIZE, SIZE - top))
	crop.resize(int(SIZE * CROP_SCALE), int((SIZE - top) * CROP_SCALE), Image.INTERPOLATE_NEAREST)
	_save(crop, "bottom_bar_2x_%s" % tag)
	print("HOLES %s: %d enclosed transparent px" % [tag, _enclosed_holes(image)])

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
