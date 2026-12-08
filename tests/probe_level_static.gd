extends SceneTree

## Native-heap proxy probe (windowed/GPU, NOT part of the battery). Menu -> Level <id> -> menu, printing
## the engine's static memory, texture memory and object counts after each step, so two source states
## can be compared (docs/qa/memory-baseline-2026-12.md, "subida de Native Heap no Level").
## Works on trees without the newest Game API: it only uses start_level / change_scene_to_file.
## Usage: godot --path . --script res://tests/probe_level_static.gd -- [level_id] [WxH]

var _game: Node

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _mb(bytes: float) -> String:
	return "%.1f" % (bytes / 1048576.0)

func _report(label: String) -> void:
	await _frames(45)
	await RenderingServer.frame_post_draw
	print("PROBE %s static=%s MB texture=%s MB video=%s MB objects=%d nodes=%d resources=%d" % [
		label,
		_mb(OS.get_static_memory_usage()),
		_mb(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)),
		_mb(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))])

func _wait_scene(scene_name: String, frames: int = 1200) -> Node:
	for i in frames:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var level_id := args[0] if args.size() > 0 else "9"
	var size_arg := args[1] if args.size() > 1 else "720x1480"
	var parts := size_arg.split("x")
	var win := Vector2i(int(parts[0]), int(parts[1]))
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	_game.save_path = "user://probe_level_static_save.json"
	_game.settings["menu_bg_index"] = 0
	_game.settings["orientation"] = "portrait"
	_game.apply_orientation()
	DisplayServer.window_set_size(win)
	root.size = win
	seed(7)
	if _game.get("progress") != null and "tutorial_done" in _game.progress:
		_game.progress.tutorial_done = true
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_scene("MainMenu")
	await _report("menu_cold")
	_game.start_level(level_id, false)
	await _wait_scene("LevelScreen")
	await _report("level_" + level_id)
	await _frames(300)
	await _report("level_" + level_id + "_5s")
	_game.go_to_menu()
	await _wait_scene("MainMenu")
	await _report("menu_after")
	_game.save_path = saved_path
	for suffix in ["", ".bak", ".corrupt"]:
		if FileAccess.file_exists("user://probe_level_static_save.json" + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://probe_level_static_save.json" + suffix))
	quit(0)
