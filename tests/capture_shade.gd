extends SceneTree

## Windowed (GPU) captures of the Board shade at several aspects. `before` re-applies the old fixed
## 444 px landscape shade on top of the live scene to show the unshaded strip; `after` is the shipped one.
##   godot --path . --script tests/capture_shade.gd -- <out_dir_absolute> <before|after>

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "design": Vector2i(640, 360), "scale": 2},
	{"tag": "landscape_720x360", "orientation": "landscape", "design": Vector2i(720, 360), "scale": 2},
	{"tag": "landscape_740x360", "orientation": "landscape", "design": Vector2i(740, 360), "scale": 2},
	{"tag": "landscape_840x360", "orientation": "landscape", "design": Vector2i(840, 360), "scale": 2},
	{"tag": "landscape_640x480", "orientation": "landscape", "design": Vector2i(640, 480), "scale": 2},
	{"tag": "portrait_360x640", "orientation": "portrait", "design": Vector2i(360, 640), "scale": 2},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/shade"
	var mode: String = args[1] if args.size() > 1 else "after"
	DirAccess.make_dir_recursive_absolute(out)
	LoadingScreen._test_minimum_seconds = 0.1
	var game = root.get_node("Game")
	var saved_path: String = game.save_path
	game.save_path = "user://capture_shade_save.json"
	LevelLoader.deterministic = true
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		var design: Vector2i = view["design"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(design * int(view["scale"]))
		root.size = design * int(view["scale"])
		await _frames(4)
		game.endless_run = null
		game.start_level("8", false)
		var scene = null
		for i in 600:
			await process_frame
			if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
				scene = current_scene
				break
		if scene == null:
			printerr("CAPTURE FAIL: %s" % view["tag"])
			continue
		await _frames(60)
		var shade := scene.find_child("BoardShade", true, false) as Control
		if mode == "before" and view["orientation"] == "landscape" and shade != null:
			shade.position = Vector2(7.0, 7.0)
			shade.size = Vector2(minf(444.055, shade.size.x), minf(220.68, shade.size.y))
			await _frames(3)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("%s/shade_%s_%s.png" % [out, mode, view["tag"]])
		if shade != null:
			print("SHOT %s shade=%s" % [view["tag"], str(shade.get_global_rect())])
	game.save_path = saved_path
	quit(0)
