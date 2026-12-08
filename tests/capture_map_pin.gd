extends SceneTree

## Level map captures (windowed, <= 30 s). Usage:
##   godot --path . --script tests/capture_map_pin.gd -- <out_dir> <tag> [unlocked_level]
## Writes <tag>_landscape_640x360, <tag>_landscape_1280x720 and <tag>_portrait_360x640 (.png).
## unlocked_level defaults to 10 (several scenes locked beyond it, one pin on the current node).

func _init() -> void:
	call_deferred("_run")

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame

func _shot(game, out: String, shot_name: String, orientation: String, window: Vector2i, level: int) -> void:
	game.settings["orientation"] = orientation
	game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(window)
	root.size = window
	game.sync_content_scale()
	game.progress = ProgressManager.new()
	game.progress.unlocked_level = level
	for id in range(1, level):
		game.progress.levels[str(id)] = {"completed": true, "stars": 1 + id % 3}
	var map: Control = load("res://scripts/ui/level_select_map.gd").new()
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(map)
	await _wait(1.2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, shot_name])
	map.queue_free()
	await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/map"
	var tag: String = args[1] if args.size() > 1 else "map"
	var level: int = int(args[2]) if args.size() > 2 else 10
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate()
	await _wait(0.3)
	await _shot(game, out, "%s_landscape_640x360" % tag, "landscape", Vector2i(640, 360), level)
	await _shot(game, out, "%s_landscape_1280x720" % tag, "landscape", Vector2i(1280, 720), level)
	await _shot(game, out, "%s_portrait_360x640" % tag, "portrait", Vector2i(360, 640), level)
	game.progress = saved_progress
	game.settings = saved_settings
	quit(0)
