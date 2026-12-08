extends SceneTree

## Windowed capture of the Help overlay: from the main menu ("?") and inside a Level. Works on any
## revision (only calls _on_help). Usage (short timeout!):
##   godot --path . --script tests/capture_help.gd -- <out_dir_absolute> <prefix> [pt|en]

const VIEWS := [
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(450, 800)},
	{"tag": "portrait_360x800", "orientation": "portrait", "window": Vector2i(450, 1000)},
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/help"
	var prefix: String = args[1] if args.size() > 1 else "help"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	game.progress = ProgressManager.new()
	game.save_path = "user://capture_help_save.json"
	if args.size() > 2:
		game.set_locale(args[2])
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(menu)
		await _frames(12)
		menu.call("_on_help")
		await _frames(20)
		await _shot("%s/%s_menu_%s.png" % [out, prefix, view["tag"]])
		menu.queue_free()
		await process_frame
		game.current_level_id = "1"
		game.endless_run = null
		var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
		root.add_child(level)
		await _frames(40)
		level.call("_on_help")
		await _frames(20)
		await _shot("%s/%s_level_%s.png" % [out, prefix, view["tag"]])
		level.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_help_save.json"))
	game.progress = saved_progress
	quit(0)
