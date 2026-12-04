extends SceneTree

## Windowed capture of the level select map (portrait + landscape), with Levels 1-9 unlocked so the
## nodes, stars, locks, Endless and the stray-icon cover are all visible. Usage:
##   godot --path . --script tests/capture_map.gd -- <out_dir_absolute> <prefix>

const VIEWS := [
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/map"
	var prefix: String = args[1] if args.size() > 1 else "map"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	game.progress = ProgressManager.new()
	for level_id in range(1, 9):
		game.progress.levels[str(level_id)] = {"completed": true, "stars": 1 + level_id % 3}
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		var scene := (load("res://scenes/level_select.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		await _frames(20)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, prefix, view["tag"]])
		scene.queue_free()
		await process_frame
	game.progress = saved_progress
	quit(0)
