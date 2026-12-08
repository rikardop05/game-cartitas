extends SceneTree

## Windowed capture of the Level intro (the level-name plaque). Usage (short timeout!):
##   godot --path . --script tests/capture_intro.gd -- <out_dir_absolute> <prefix> [pt|en] [level_id]

const VIEWS := [
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(450, 800)},
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
]

func _init() -> void:
	call_deferred("_run")

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/intro"
	var prefix: String = args[1] if args.size() > 1 else "intro"
	var level_id: String = args[3] if args.size() > 3 else "1"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	game.progress = ProgressManager.new()
	game.save_path = "user://capture_intro_save.json"
	if args.size() > 2:
		game.set_locale(args[2])
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		for i in 4:
			await process_frame
		game.current_level_id = level_id
		game.endless_run = null
		var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
		root.add_child(level)
		# Wait for the plaque to be fully faded in (the intro lasts about a second).
		var plaque: Control = null
		for i in 240:
			await process_frame
			plaque = level.find_child("IntroPlaque", true, false) as Control
			if plaque != null and plaque.modulate.a >= 0.99 and plaque.scale.x >= 0.99:
				break
		if plaque == null:
			printerr("CAPTURE INTRO: no IntroPlaque for ", view["tag"])
		await _shot("%s/%s_%s.png" % [out, prefix, view["tag"]])
		level.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_intro_save.json"))
	game.progress = saved_progress
	quit(0)
