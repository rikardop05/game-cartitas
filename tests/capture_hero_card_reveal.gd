extends SceneTree

## Windowed visual evidence for the Hero Card reveal (final state, landscape + portrait).
## Requires a GPU renderer: run without --headless. Output: docs/visual-reference/hero_cards/.

const OUT_DIR := "res://docs/visual-reference/hero_cards"
const THROWAWAY_SAVE := "user://capture_hero_card_save.json"
const VIEWS := [
	{"tag": "landscape", "window": Vector2i(1280, 720), "design": Vector2i(640, 360)},
	{"tag": "portrait", "window": Vector2i(720, 1280), "design": Vector2i(360, 640)},
]

var _game: Node
var _failures: Array[String] = []
var _prefix := ""
var _locale_tag := ""

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("CAPTURE FAIL: Game autoload missing")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = THROWAWAY_SAVE
	LevelLoader.deterministic = true
	# Optional: -- <file prefix> <locales "pt,en">  (default: no prefix, current locale)
	var args := OS.get_cmdline_user_args()
	_prefix = args[0] if args.size() > 0 else ""
	var locales: Array = Array(args[1].split(",")) if args.size() > 1 and args[1] != "" else [""]
	for locale in locales:
		if locale != "":
			_game.set_locale(locale)
			_locale_tag = "_" + locale
		for view in VIEWS:
			await _capture(view)
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _failures.is_empty():
		print("HERO CARD CAPTURES OK dir=%s" % ProjectSettings.globalize_path(OUT_DIR))
		quit(0)
		return
	for f in _failures:
		printerr("CAPTURE FAIL: " + f)
	quit(1)

func _capture(view: Dictionary) -> void:
	_game.progress = ProgressManager.new()
	_game.endless_run = null
	_game.current_level_id = "1"
	_game.settings["orientation"] = str(view["tag"])
	_game.apply_orientation()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
	root.size = view["window"]
	await _frames(3)
	change_scene_to_file("res://scenes/level.tscn")
	var scene = null
	for i in 240:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			scene = current_scene
			break
	if scene == null:
		_failures.append("%s: level did not load" % view["tag"])
		return
	scene.controller.stars = 3
	scene.call("_show_end", true)
	var started := Time.get_ticks_msec()
	var reveal = null
	while Time.get_ticks_msec() - started < 4000 and reveal == null:
		await process_frame
		reveal = scene.find_child("HeroCardReveal", true, false)
	if reveal == null:
		_failures.append("%s: reveal did not open" % view["tag"])
		return
	# Mid-flip frame, then the final state.
	await create_timer(1.15).timeout
	await _shot("reveal_%s%s_midflip" % [view["tag"], _locale_tag])
	reveal.skip()
	await _frames(4)
	await _shot("reveal_%s%s_final" % [view["tag"], _locale_tag])

func _shot(shot_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s%s.png" % [OUT_DIR, _prefix, shot_name]
	if image.save_png(path) != OK:
		_failures.append("could not save %s" % path)
	else:
		print("HERO CARD SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])
