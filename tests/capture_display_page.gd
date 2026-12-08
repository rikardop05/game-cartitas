extends SceneTree

## W2.10 windowed capture of the Display page (PC only) in the main menu Options and the Level gear
## panel: the main rows (with the Display row), the Display page and its "Keep these settings?" state.
## The keep state is set directly (no real mode change, so the capture window keeps its size).
## Usage (short timeout!):
##   godot --path . --script tests/capture_display_page.gd -- <out_dir_absolute> <prefix> [pt|en]

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"tag": "landscape_1280x720", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "landscape_1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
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

func _set_keep_state(game, on: bool) -> void:
	DisplaySettings._pending_has = on
	DisplaySettings._pending_shot = DisplaySettings.snapshot(game.settings) if on else {}
	DisplaySettings._pending_deadline_ms = Time.get_ticks_msec() + DisplaySettings.KEEP_SECONDS * 1000 if on else 0

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/display_page"
	var prefix: String = args[1] if args.size() > 1 else "display"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate(true)
	game.progress = ProgressManager.new()
	game.save_path = "user://capture_display_page_save.json"
	if args.size() > 2:
		game.set_locale(args[2])
	# 4th arg "phone": the Device page of a phone with a gyroscope (the fullest Options on a Note9).
	var phone: bool = args.size() > 3 and args[3] == "phone"
	var tilt = root.get_node_or_null("DeviceTiltService")
	if phone:
		DisplaySettings.simulate_phone = true
		if tilt != null:
			tilt.set_availability_for_testing(true)
	game.settings["window_size"] = [1280, 720]
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		get_root().min_size = Vector2i.ZERO
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(menu)
		await _frames(12)
		menu.call("_on_options")
		await _frames(8)
		await _shot("%s/%s_menu_main_%s.png" % [out, prefix, view["tag"]])
		menu.call("_on_open_display_page")
		await _frames(12)
		await _shot("%s/%s_menu_display_%s.png" % [out, prefix, view["tag"]])
		if phone:
			menu.queue_free()
			await process_frame
			game.current_level_id = "1"
			game.endless_run = null
			var phone_level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
			root.add_child(phone_level)
			await _frames(40)
			phone_level.call("_on_settings")
			await _frames(8)
			await _shot("%s/%s_level_main_%s.png" % [out, prefix, view["tag"]])
			phone_level.call("_on_settings_display_page")
			await _frames(12)
			await _shot("%s/%s_level_display_%s.png" % [out, prefix, view["tag"]])
			phone_level.queue_free()
			await process_frame
			continue
		# Longest mode label, set in the settings only (not applied, the window stays as it is).
		game.settings["display_mode"] = "borderless"
		menu.call("_build")
		await _frames(8)
		await _shot("%s/%s_menu_display_borderless_%s.png" % [out, prefix, view["tag"]])
		game.settings["display_mode"] = "windowed"
		_set_keep_state(game, true)
		menu.call("_build")
		await _frames(12)
		await _shot("%s/%s_menu_keep_%s.png" % [out, prefix, view["tag"]])
		_set_keep_state(game, false)
		menu.queue_free()
		await process_frame
		game.current_level_id = "1"
		game.endless_run = null
		var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
		root.add_child(level)
		await _frames(40)
		level.call("_on_settings")
		await _frames(8)
		await _shot("%s/%s_level_main_%s.png" % [out, prefix, view["tag"]])
		level.call("_on_settings_display_page")
		await _frames(12)
		await _shot("%s/%s_level_display_%s.png" % [out, prefix, view["tag"]])
		_set_keep_state(game, true)
		level.call("_show_settings_page", false, true)
		await _frames(12)
		await _shot("%s/%s_level_keep_%s.png" % [out, prefix, view["tag"]])
		_set_keep_state(game, false)
		level.queue_free()
		await process_frame
	DisplaySettings.simulate_phone = false
	if phone and tilt != null:
		tilt.clear_availability_override_for_testing()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_display_page_save.json"))
	game.progress = saved_progress
	game.settings = saved_settings
	quit(0)
