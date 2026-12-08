extends SceneTree

## Windowed capture of the Settings (Configuracao) screen: main menu options, plus the in-Level settings
## panel. Usage (short timeout!):
##   godot --path . --script tests/capture_settings.gd -- <out_dir_absolute> <prefix>

const VIEWS := [
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(450, 800)},
	{"tag": "portrait_360x800", "orientation": "portrait", "window": Vector2i(450, 1000)},
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "landscape_1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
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
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/settings"
	var prefix: String = args[1] if args.size() > 1 else "settings"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	game.progress = ProgressManager.new()
	game.save_path = "user://capture_settings_save.json"
	if args.size() > 2:
		game.set_locale(args[2])  # optional locale (pt / en)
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
		menu.call("_on_options")
		await _frames(20)
		await _shot("%s/%s_menu_%s.png" % [out, prefix, view["tag"]])
		menu.queue_free()
		await process_frame
		# In-Level settings panel.
		game.current_level_id = "1"
		game.endless_run = null
		var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
		root.add_child(level)
		await _frames(40)
		if level.has_method("_on_settings"):
			level.call("_on_settings")
		await _frames(20)
		await _shot("%s/%s_level_%s.png" % [out, prefix, view["tag"]])
		level.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_settings_save.json"))
	game.progress = saved_progress
	quit(0)
