extends SceneTree

## W2.10 windowed capture of the Video page's lists: rows, the Resolution list, the FPS list (scrolls), the
## "Keep these settings?" prompt naming the new value, and the rows locked as when run from the editor.
## Menu Options and Level gear panel. Usage (short timeout!):
##   godot --path . --script tests/capture_display_picker.gd -- <out_dir_absolute> <prefix> [pt|en]

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"tag": "landscape_1280x720", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(360, 640)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _open(host: Node, kind: String) -> void:
	DisplaySettings.close_picker()
	if kind == "level":
		host.call("_on_settings")
		await _frames(8)
		host.call("_on_settings_display_page")
	else:
		host.call("_on_options")
		await _frames(8)
		host.call("_on_open_display_page")
	await _frames(12)

func _rebuild(host: Node, kind: String) -> void:
	if kind == "level":
		host.call("_show_settings_page", false, true)
	else:
		host.call("_build")
	await _frames(10)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/display_picker"
	var prefix: String = args[1] if args.size() > 1 else "pick"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.progress = ProgressManager.new()
	game.save_path = "user://capture_display_picker_save.json"
	if args.size() > 2:
		game.set_locale(args[2])
	DisplaySettings.lock_override = 0
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.settings.erase("window_size")
		game.settings.erase("display_mode")
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		get_root().min_size = Vector2i.ZERO
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		for kind in ["menu", "level"]:
			var host: Node
			if kind == "level":
				game.current_level_id = "1"
				game.endless_run = null
				host = (load("res://scenes/level.tscn") as PackedScene).instantiate()
			else:
				host = (load("res://scenes/main.tscn") as PackedScene).instantiate()
			root.add_child(host)
			await _frames(40)
			var base := "%s/%s_%s_%s" % [out, prefix, kind, view["tag"]]
			await _open(host, kind)
			await _shot(base + "_1_rows.png")
			DisplaySettings.open_picker("window_size")
			await _rebuild(host, kind)
			await _shot(base + "_2_resolution_list.png")
			DisplaySettings.open_picker("fps_limit")
			await _rebuild(host, kind)
			await _shot(base + "_3_fps_list.png")
			DisplaySettings.close_picker()
			# The countdown after picking a resolution (state set directly: the capture window keeps its size).
			game.settings["window_size"] = [1280, 720]
			DisplaySettings._pending_has = true
			DisplaySettings._pending_key = "window_size"
			DisplaySettings._pending_shot = {}
			DisplaySettings._pending_deadline_ms = Time.get_ticks_msec() + 9000
			await _rebuild(host, kind)
			await _shot(base + "_4_keep.png")
			DisplaySettings._pending_has = false
			DisplaySettings._pending_key = ""
			game.settings.erase("window_size")
			# Rows as run from the editor (embedded): locked with the notice.
			DisplaySettings.lock_override = 1
			await _rebuild(host, kind)
			await _shot(base + "_5_locked_editor.png")
			DisplaySettings.lock_override = 0
			host.queue_free()
			await _frames(3)
	quit(0)
