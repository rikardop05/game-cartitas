extends SceneTree

## Round 3b captures (docs/qa/card-3d/round3b), every card at 512 px rendered through the real
## game path (CardRender3D), never upscaled afterwards:
##  1) rest: 3D next to the flattened art for cat, rhino and back, plus the 50 percent overlay;
##  2) maximum hover tilt (14 degrees on x and y) in the four quadrants over a checkerboard,
##     showing the recessed paper, the frame's shadow on it and that nothing shows through;
##  3) one board card after the Clearing Zone (no foil) next to one zone card (with foil).
## Prints the bar luminance 3D vs flat and the paper vs flat.
##   godot --path . --script res://tests/capture_card_3d_round3b.gd [out_dir]

const OUT := "res://docs/qa/card-3d/round3b"
const FACES := ["cat", "rhino", "back"]
const SIZE := 512
const TILT_DEG := 14.0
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
		printerr("ROUND3B FAIL: CardRender3D autoload missing")
		quit(1)
		return
	await _renderer.call("prewarm_all")
	await _capture_rest()
	await _capture_tilts()
	await _capture_zone_vs_board()
	print("ROUND3B OK dir=%s" % _out)
	quit(0)

# --- helpers ---------------------------------------------------------------------------------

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

# A live card's own 512 px viewport (acquire/release through the real pool).
func _live(face: String, tilt: Vector2 = Vector2.ZERO, holo: float = 0.0, phase: float = 0.0,
		sway: float = 0.0, shine: float = 0.0, apply_fx: bool = true) -> Dictionary:
	var view = _renderer.call("acquire_live", face, Vector2i(SIZE, SIZE))
	if view == null:
		return {}
	if apply_fx:
		view.set_tilt(tilt.x, tilt.y)
		view.set_holo(holo, phase)
		view.set_sway(sway, phase, 1.4)
		view.set_shine(shine)
	await _frames(4)
	await RenderingServer.frame_post_draw
	var image: Image = view.viewport.get_texture().get_image()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var size: Vector2i = view.viewport.size
	var state: Dictionary = view.fx_state()
	_renderer.call("release_live", view)
	return {"image": image, "size": size, "state": state}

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

func _overlay(a: Image, b: Image) -> Image:
	var mixed := Image.create_empty(b.get_width(), b.get_height(), false, Image.FORMAT_RGBA8)
	for y in b.get_height():
		for x in b.get_width():
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			mixed.set_pixel(x, y, Color((ca.r + cb.r) * 0.5, (ca.g + cb.g) * 0.5, (ca.b + cb.b) * 0.5,
				maxf(ca.a, cb.a) * 0.5 + 0.5))
	return mixed

func _checker(size: Vector2i) -> Image:
	var checker := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var light := ((x / 32) + (y / 32)) % 2 == 0
			checker.set_pixel(x, y, Color(0.86, 0.86, 0.86) if light else Color(0.42, 0.42, 0.46))
	return checker

func _over_checker(image: Image) -> Image:
	var checker := _checker(Vector2i(image.get_width(), image.get_height()))
	checker.blend_rect(image, Rect2i(Vector2i.ZERO, Vector2i(image.get_width(), image.get_height())), Vector2i.ZERO)
	return checker

# --- measurements ----------------------------------------------------------------------------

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
	var flat_bars := [_band(flat, fr, 0.0, 0.06, 0.30, 0.70), _band(flat, fr, 0.10, 0.90, 0.0, 0.04),
		_band(flat, fr, 0.10, 0.90, 0.96, 1.0), _band(flat, fr, 0.94, 1.0, 0.30, 0.70)]
	var bars := [_band(rendered, rr, 0.0, 0.06, 0.30, 0.70), _band(rendered, rr, 0.10, 0.90, 0.0, 0.04),
		_band(rendered, rr, 0.10, 0.90, 0.96, 1.0), _band(rendered, rr, 0.94, 1.0, 0.30, 0.70)]
	var flat_mean: float = (flat_bars[0] + flat_bars[1] + flat_bars[2] + flat_bars[3]) / 4.0
	var bar_mean: float = (bars[0] + bars[1] + bars[2] + bars[3]) / 4.0
	var window := _band(rendered, rr, 0.35, 0.65, 0.35, 0.65)
	var flat_window := _band(flat, fr, 0.35, 0.65, 0.35, 0.65)
	print("NUMBERS bars flat %.3f 3d %.3f (%+.1f%%) | paper flat %.3f 3d %.3f (%+.1f%%)" % [
		flat_mean, bar_mean, (bar_mean / flat_mean - 1.0) * 100.0,
		flat_window, window, (window / flat_window - 1.0) * 100.0])

# --- captures --------------------------------------------------------------------------------

func _capture_rest() -> void:
	for face in FACES:
		var flat := _flat(face)
		var rendered := _static(face)
		_save(_side_by_side(flat, rendered), "rest_%s_flat_vs_3d" % face)
		_save(_overlay(flat, rendered), "rest_%s_overlay50" % face)
		if face == "cat":
			_report_numbers(flat, rendered)

func _capture_tilts() -> void:
	var quadrants := [
		Vector2(TILT_DEG, TILT_DEG), Vector2(TILT_DEG, -TILT_DEG),
		Vector2(-TILT_DEG, TILT_DEG), Vector2(-TILT_DEG, -TILT_DEG),
	]
	for tilt in quadrants:
		var live := await _live("cat", tilt)
		if live.is_empty():
			continue
		var tag := "tilt_x%+d_y%+d" % [int(tilt.x), int(tilt.y)]
		_save(_over_checker(live["image"]), "hover_%s_checker" % tag)
		var holes := _enclosed_holes(live["image"])
		print("LEAK %s: %d enclosed transparent px (state %s)" % [tag, holes, str(live["state"])])
	# 14 degrees plus the hover margin: the window must still be sealed.
	var extra := await _live("cat", Vector2(20.0, 20.0))
	if not extra.is_empty():
		print("LEAK tilt x+20_y+20 (14 + hover margin): %d enclosed transparent px" % _enclosed_holes(extra["image"]))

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

# A zone card (foil on) next to a board card taken from the pool right after it (foil off).
func _capture_zone_vs_board() -> void:
	var zone := await _live("cat", Vector2.ZERO, 0.6, 0.7, 4.0)
	if zone.is_empty():
		printerr("ROUND3B FAIL: no zone live view")
		return
	# No fx applied here: whatever the pool hands back is what a board card would get.
	var board := await _live("cat", Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, false)
	if board.is_empty():
		printerr("ROUND3B FAIL: no board live view")
		return
	var board_holo := float(board["state"].get("holo", -1.0))
	print("HOLO RESET zone holo %.2f -> board holo %.2f (%s)" % [
		float(zone["state"].get("holo", -1.0)), board_holo, "PASS" if board_holo == 0.0 else "FAIL"])
	var zone_on_checker := _over_checker(zone["image"])
	var board_on_checker := _over_checker(board["image"])
	_save(_side_by_side(board_on_checker, zone_on_checker), "zone_foil_vs_board_no_foil")
