extends SceneTree

## W2.1 windowed capture of the Sound page (volume per category) of the Settings panels: main menu
## Options and the in-Level gear panel. Music is set to 40% and Effects to 70% so the sliders differ.
## Usage (short timeout!):
##   godot --path . --script tests/capture_sound_page.gd -- <out_dir_absolute> <prefix> [pt|en]

const VIEWS := [
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(450, 800)},
	{"tag": "portrait_360x800", "orientation": "portrait", "window": Vector2i(450, 1000)},
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "landscape_740x360", "orientation": "landscape", "window": Vector2i(1480, 720)},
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
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/sound_page"
	var prefix: String = args[1] if args.size() > 1 else "sound"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate(true)
	game.progress = ProgressManager.new()
	game.save_path = "user://capture_sound_page_save.json"
	if args.size() > 2:
		game.set_locale(args[2])
	game.set_bus_volume("music", 0.4, false)
	game.set_bus_volume("sfx", 0.7, false)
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
		await _frames(8)
		await _shot("%s/%s_menu_main_%s.png" % [out, prefix, view["tag"]])
		menu.call("_on_open_sound_page")
		await _frames(20)
		await _shot("%s/%s_menu_sound_%s.png" % [out, prefix, view["tag"]])
		# Muted state: the badge shows the greyed note (music_off).
		var mute := menu.find_child("MuteButton", true, false) as Button
		if mute != null:
			mute.pressed.emit()
			await _frames(6)
			await _shot("%s/%s_menu_sound_muted_%s.png" % [out, prefix, view["tag"]])
			mute.pressed.emit()
			await _frames(2)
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
		level.call("_on_settings_sound_page")
		await _frames(20)
		await _shot("%s/%s_level_sound_%s.png" % [out, prefix, view["tag"]])
		level.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_sound_page_save.json"))
	game.progress = saved_progress
	game.settings = saved_settings
	quit(0)
