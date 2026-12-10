extends SceneTree

## Windowed capture of the main menu in PT and EN (landscape and portrait), with and without a Continue
## plate (a save with progress). Usage (short timeout!):
##   godot --path . --script tests/capture_menu_lang.gd -- <out_dir_absolute> <prefix>

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"tag": "landscape_1280x720", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(360, 640)},
	{"tag": "portrait_720x1280", "orientation": "portrait", "window": Vector2i(720, 1280)},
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
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/menu_lang"
	var prefix: String = args[1] if args.size() > 1 else "menu"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.save_path = "user://capture_menu_lang_save.json"
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		get_root().min_size = Vector2i.ZERO
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		for locale in ["pt", "en"]:
			game.set_locale(locale)
			for with_progress in [false, true]:
				game.progress = ProgressManager.new()
				if with_progress:
					game.progress.record_victory("1", 2, [])
				var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
				root.add_child(menu)
				await _frames(30)
				await _shot("%s/%s_%s_%s_%s.png" % [out, prefix, locale, view["tag"], "continue" if with_progress else "fresh"])
				menu.queue_free()
				await _frames(3)
	quit(0)
