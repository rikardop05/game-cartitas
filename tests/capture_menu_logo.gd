extends SceneTree

## Windowed capture of the main menu (logo + sign + top icons) in portrait 360x640 / 360x740 /
## 360x800 and landscape 640x360, all at 2x. Usage (short timeout!):
##   godot --path . --script tests/capture_menu_logo.gd -- <out_dir_absolute> <prefix> [pt|en]

const VIEWS := [
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(720, 1280)},
	{"tag": "portrait_360x740", "orientation": "portrait", "window": Vector2i(720, 1480)},
	{"tag": "portrait_360x800", "orientation": "portrait", "window": Vector2i(720, 1600)},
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
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/menu_logo"
	var prefix: String = args[1] if args.size() > 1 else "menu"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	game.progress = ProgressManager.new()
	game.save_path = "user://capture_menu_logo_save.json"
	if args.size() > 2:
		game.set_locale(args[2])
	# Optional 4th arg "save": a won Level 1, so the menu shows four plates (Continue first).
	if args.size() > 3 and args[3] == "save":
		game.progress.levels["1"] = {"completed": true, "stars": 3}
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(menu)
		await _frames(30)
		var logo := menu.find_child("Logo", true, false) as Control
		var board := menu.get("_board") as Control
		if logo != null and board != null:
			print("LOGO %s logo=%s board=%s" % [view["tag"], str(logo.get_global_rect()), str(board.get_global_rect())])
		await _shot("%s/%s_%s.png" % [out, prefix, view["tag"]])
		menu.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_menu_logo_save.json"))
	game.progress = saved_progress
	quit(0)
