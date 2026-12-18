extends SceneTree

## Round 4 captures (docs/qa/card-3d/round4), every card at 512 px through the real game path
## (CardRender3D), never upscaled afterwards:
##  1) rest: 3D next to the flattened art and the 50 percent overlay for cat, rhino and back;
##  2) the four 14 degree tilts over a checkerboard;
##  3) the real game screen at 1920x1080 and 1080x1920 with the board at rest and the Clearing
##     Zone filled.
## Prints the bar and corner luminance 3D vs flat per face and the enclosed-hole count.
##   godot --path . --script res://tests/capture_card_3d_round4.gd [out_dir] [level]

const OUT := "res://docs/qa/card-3d/round4"
const SIZE := 512
const TILT_DEG := 14.0
const GAP := 12
const FACES := ["cat", "rhino", "back"]
const VIEWS := [
	{"tag": "1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
]
const SAVE := "user://capture_card_3d_round4_save.json"
const ZONE_PICKS := 3

var _renderer: Node
var _game: Node
var _out := ""

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(OUT)
	var level := args[1] if args.size() > 1 else "8"
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	if _renderer == null:
		printerr("ROUND4 FAIL: CardRender3D autoload missing")
		quit(1)
		return
	await _renderer.call("prewarm_all")
	await _capture_rest()
	await _capture_tilts()
	await _capture_game(level)
	print("ROUND4 OK dir=%s" % _out)
	quit(0)

# --- 512 px renders --------------------------------------------------------------------------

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

func _over_checker(image: Image) -> Image:
	var checker := Image.create_empty(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var light := ((x / 32) + (y / 32)) % 2 == 0
			checker.set_pixel(x, y, Color(0.86, 0.86, 0.86) if light else Color(0.42, 0.42, 0.46))
	checker.blend_rect(image, Rect2i(Vector2i.ZERO, Vector2i(image.get_width(), image.get_height())), Vector2i.ZERO)
	return checker

func _capture_rest() -> void:
	for face in FACES:
		var flat := _flat(face)
		var rendered := _static(face)
		_save(_side_by_side(flat, rendered), "rest_%s_flat_vs_3d" % face)
		_save(_overlay(flat, rendered), "rest_%s_overlay50" % face)
		_report_numbers(face, flat, rendered)

func _capture_tilts() -> void:
	for tilt in [Vector2(TILT_DEG, TILT_DEG), Vector2(TILT_DEG, -TILT_DEG),
			Vector2(-TILT_DEG, TILT_DEG), Vector2(-TILT_DEG, -TILT_DEG)]:
		var view = _renderer.call("acquire_live", "cat", Vector2i(SIZE, SIZE))
		if view == null:
			continue
		view.set_tilt(tilt.x, tilt.y)
		await _frames(4)
		await RenderingServer.frame_post_draw
		var image: Image = view.viewport.get_texture().get_image()
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		_renderer.call("release_live", view)
		var tag := "tilt_x%+d_y%+d" % [int(tilt.x), int(tilt.y)]
		_save(_over_checker(image), "hover_%s_checker" % tag)
		print("HOLES %s: %d enclosed transparent px" % [tag, _enclosed_holes(image)])

# --- numbers ---------------------------------------------------------------------------------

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
			if c.a < 0.9:
				continue
			sum += (c.r + c.g + c.b) / 3.0
			n += 1
	return sum / float(maxi(1, n))

func _report_numbers(face: String, flat: Image, rendered: Image) -> void:
	var fr := _body_rect(flat)
	var rr := _body_rect(rendered)
	var flat_bars: float = (_band(flat, fr, 0.0, 0.06, 0.30, 0.70) + _band(flat, fr, 0.10, 0.90, 0.0, 0.04)
		+ _band(flat, fr, 0.10, 0.90, 0.96, 1.0) + _band(flat, fr, 0.94, 1.0, 0.30, 0.70)) / 4.0
	var bars: float = (_band(rendered, rr, 0.0, 0.06, 0.30, 0.70) + _band(rendered, rr, 0.10, 0.90, 0.0, 0.04)
		+ _band(rendered, rr, 0.10, 0.90, 0.96, 1.0) + _band(rendered, rr, 0.94, 1.0, 0.30, 0.70)) / 4.0
	var flat_corners: float = (_band(flat, fr, 0.0, 0.07, 0.0, 0.07) + _band(flat, fr, 0.0, 0.07, 0.93, 1.0)
		+ _band(flat, fr, 0.93, 1.0, 0.0, 0.07) + _band(flat, fr, 0.93, 1.0, 0.93, 1.0)) / 4.0
	var corners: float = (_band(rendered, rr, 0.0, 0.07, 0.0, 0.07) + _band(rendered, rr, 0.0, 0.07, 0.93, 1.0)
		+ _band(rendered, rr, 0.93, 1.0, 0.0, 0.07) + _band(rendered, rr, 0.93, 1.0, 0.93, 1.0)) / 4.0
	var window := _band(rendered, rr, 0.35, 0.65, 0.35, 0.65)
	var flat_window := _band(flat, fr, 0.35, 0.65, 0.35, 0.65)
	print("NUMBERS %s bars %.3f vs %.3f (%+.1f%%) | corners %.3f vs %.3f (%+.1f%%) | window %.3f vs %.3f (%+.1f%%)" % [
		face, bars, flat_bars, (bars / flat_bars - 1.0) * 100.0,
		corners, flat_corners, (corners / flat_corners - 1.0) * 100.0,
		window, flat_window, (window / flat_window - 1.0) * 100.0])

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

# --- real game captures ----------------------------------------------------------------------

func _capture_game(level: String) -> void:
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_orientation = _game.settings.get("orientation", "portrait")
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	_game.progress = ProgressManager.new()
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
		_game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		_game.sync_content_scale()
		await _frames(4)
		_game.endless_run = null
		_game.current_level_id = level
		change_scene_to_file("res://scenes/level.tscn")
		var scene = await _wait_level()
		if scene == null:
			printerr("ROUND4 FAIL: level did not load at %s" % view["tag"])
			continue
		await _wait(1.0)
		await _game_shot("game_board_%s" % view["tag"])
		var controller = scene.controller
		var picked := 0
		var seen: Dictionary = {}
		for guard in 60:
			if picked >= ZONE_PICKS:
				break
			for action in controller.get_legal_actions():
				if action["action"] != "select_card":
					continue
				var card = controller.board.get_card(str(action["card_id"]))
				if card == null or seen.has(card.type):
					continue
				seen[card.type] = true
				controller.select_card(str(action["card_id"]))
				picked += 1
				break
		await _wait(1.2)
		await _game_shot("game_zone_%s" % view["tag"])
		scene.queue_free()
		await _frames(2)
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings["orientation"] = saved_orientation
	_game.apply_orientation()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func _game_shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_out, name]
	image.save_png(path)
	print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			for j in 600:
				await process_frame
				if current_scene.find_child("IntroOverlay", true, false) == null \
						and not current_scene.call("is_dealing") and j > 30:
					break
			return current_scene
	return null
