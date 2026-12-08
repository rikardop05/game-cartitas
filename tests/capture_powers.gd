extends SceneTree

## Windowed (GPU) captures of the power panel (Hold/Undo/Refresh): full screen + a 3x crop of the
## panel, L8, in portrait 360x640, portrait 360x800 and landscape 640x360. One power is emptied so
## the disabled (x0) state shows. Usage:
##   godot --path . --script tests/capture_powers.gd -- <out_dir_absolute> <prefix>

const SAVE := "user://capture_powers_save.json"
const VIEWS := [
	{"tag": "portrait640", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "portrait800", "orientation": "portrait", "window": Vector2i(540, 1200)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(1280, 720)},
]

var _game: Node

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(60)
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/powers"
	var prefix: String = args[1] if args.size() > 1 else "powers"
	DirAccess.make_dir_recursive_absolute(out)
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	_game.progress = ProgressManager.new()
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
		_game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		_game.endless_run = null
		_game.progress.inventory["undo"] = 0
		_game.start_level("8", false)
		var scene = await _wait_level()
		if scene == null:
			printerr("CAPTURE FAIL: level did not load (%s)" % view["tag"])
			continue
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("%s/%s_%s.png" % [out, prefix, view["tag"]])
		var panel := scene.find_child("Powers", true, false) as Control
		if panel != null:
			var k := float(image.get_width()) / root.get_visible_rect().size.x
			var rect := panel.get_global_rect().grow(6.0)
			var crop := image.get_region(Rect2i(Vector2i(rect.position * k), Vector2i(rect.size * k)))
			crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_LANCZOS)
			crop.save_png("%s/%s_%s_crop.png" % [out, prefix, view["tag"]])
			print("SHOT %s panel %s" % [view["tag"], str(panel.get_global_rect())])
	_game.save_path = saved_path
	_game.progress = saved_progress
	quit(0)
