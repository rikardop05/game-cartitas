extends SceneTree

## Before/after captures for typography Stage 1. Windowed GPU only.
## Usage: godot --path . --script res://tests/capture_typo_stage1.gd -- <out_dir> <prefix>

const SAVE := "user://capture_typo_stage1_save.json"
const VIEWS := [
	{"tag": "portrait_360x640", "orientation": "portrait", "design": Vector2i(360, 640), "window": Vector2i(450, 800)},
	{"tag": "landscape_640x360", "orientation": "landscape", "design": Vector2i(640, 360), "window": Vector2i(1280, 720)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _shot(out: String, prefix: String, locale: String, tag: String, page: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s_%s_%s_%s.png" % [out, prefix, locale, tag, page]
	image.save_png(path)
	print("SHOT ", path)

func _capture_menu(game: Node, out: String, prefix: String, locale: String, view: Dictionary) -> void:
	var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(12)
	menu.call("_on_options")
	await _frames(12)
	await _shot(out, prefix, locale, str(view["tag"]), "menu_main")
	menu.call("_on_open_sound_page")
	await _frames(12)
	await _shot(out, prefix, locale, str(view["tag"]), "menu_sound")
	menu.call("_on_options_close")
	await _frames(8)
	menu.call("_on_open_display_page")
	await _frames(12)
	await _shot(out, prefix, locale, str(view["tag"]), "menu_display")
	menu.queue_free()
	await process_frame

func _capture_level(game: Node, out: String, prefix: String, locale: String, view: Dictionary) -> void:
	game.current_level_id = "1"
	game.endless_run = null
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
	root.add_child(level)
	await _frames(50)
	if level.get("controller") == null:
		printerr("CAPTURE FAIL: level controller missing for ", locale, " ", view["tag"])
		level.queue_free()
		await process_frame
		return
	level.call("_on_settings")
	await _frames(12)
	await _shot(out, prefix, locale, str(view["tag"]), "level_main")
	level.call("_on_settings_sound_page")
	await _frames(12)
	await _shot(out, prefix, locale, str(view["tag"]), "level_sound")
	level.call("_on_settings_display_page")
	await _frames(12)
	await _shot(out, prefix, locale, str(view["tag"]), "level_display")
	level.queue_free()
	await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/typography/fix/01-settings-font/before"
	var prefix: String = args[1] if args.size() > 1 else "before"
	DirAccess.make_dir_recursive_absolute(out)
	LoadingScreen._test_minimum_seconds = 0.1
	var game := root.get_node("Game")
	var saved_path: String = game.save_path
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate(true)
	var saved_locale := Localizer.current
	game.save_path = SAVE
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		root.content_scale_size = view["design"]
		await _frames(4)
		for locale in ["pt", "en"]:
			game.set_locale(locale)
			# Reproduce the user's portrait case: portrait viewport, with Landscape selected in the row.
			game.settings["orientation"] = "landscape"
			await _capture_menu(game, out, prefix, locale, view)
			await _capture_level(game, out, prefix, locale, view)
	game.settings = saved_settings
	game.progress = saved_progress
	game.save_path = saved_path
	game.set_locale(saved_locale)
	for suffix in ["", ".bak", ".corrupt", ".tmp"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	print("CAPTURE TYPO STAGE 1 DONE")
	quit(0)
