extends SceneTree

## F7d captures (Memory UI): 1080x2220 portrait and 2220x1080 landscape, saved in
## docs/qa/memory-f7d/. Windowed (GPU) run, never --headless:
##   godot --path . --script res://tests/capture_memory_f7d.gd [out_dir]
## Shots: table_select (tables 1-3 open, 4-5 locked), hud (a match of table 1), pause (Memory)
## and level_pause (the Level's pause, for the side-by-side comparison).

const VIEWS := [
	{"tag": "portrait", "orientation": "portrait", "window": Vector2i(1080, 2220)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(2220, 1080)},
]
const OUT := "res://docs/qa/memory-f7d"
const SAVE := "user://capture_memory_f7d_save.json"
const MEMORY_SEED := 20261214

var _game: Node
var _out := ""
var _view_tag := ""
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_until(predicate: Callable, limit: int = 1800) -> bool:
	for i in limit:
		if predicate.call():
			return true
		await process_frame
	return false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("CAPTURE MEMORY F7D FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	_game.save_path = SAVE
	LoadingScreen._test_minimum_seconds = 0.1
	for view in VIEWS:
		await _set_view(view)
		await _capture_memory()
		await _capture_level_pause()
	_game.settings = saved_settings
	_game.progress = saved_progress
	_game.save_path = saved_path
	_game.endless_run = null
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE MEMORY F7D OK dir=%s" % _out)
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE MEMORY F7D FAIL: " + failure)
	quit(1)

func _set_view(view: Dictionary) -> void:
	_view_tag = str(view["tag"])
	_game.settings["orientation"] = str(view["orientation"])
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(view["window"])
	root.size = view["window"]
	_game.sync_content_scale()
	await _frames(6)
	print("VIEW %s requested=%s" % [_view_tag, str(view["window"])])

func _shot(tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s_%s.png" % [_out, tag, _view_tag]
	var err := image.save_png(path)
	if err != OK:
		_failures.append("%s: could not save %s (err %d)" % [_view_tag, path, err])
	else:
		print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

func _capture_memory() -> void:
	# Tables 1 and 2 done: 1-3 open, 4-5 locked (the locked panel is visible in the shot).
	_game.progress = ProgressManager.new()
	_game.progress.record_memory_result(1, 1200, 5, 42.0)
	_game.progress.record_memory_result(2, 1500, 6, 55.0)
	change_scene_to_file("res://scenes/memory.tscn")
	var opened := await _wait_until(func(): return current_scene != null and current_scene.name == "MemoryScreen")
	if not opened:
		_failures.append("%s: Memory did not open" % _view_tag)
		return
	await _frames(30)
	await _shot("table_select")
	var scene = current_scene
	scene.call("start_table", 1, MEMORY_SEED)
	await _frames(40)
	await _shot("hud")
	scene.call("_on_hud_pause")
	await _frames(8)
	await _shot("pause")
	scene.call("_close_pause")
	await _frames(4)

func _capture_level_pause() -> void:
	_game.endless_run = null
	_game.tutorial_active = false
	_game.current_level_id = "8"
	change_scene_to_file("res://scenes/level.tscn")
	var opened := await _wait_until(func():
		return current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null)
	if not opened:
		_failures.append("%s: Level did not open" % _view_tag)
		return
	var scene = current_scene
	await _wait_until(func(): return not scene.is_dealing() and scene.find_child("IntroOverlay", true, false) == null)
	await _frames(20)
	var pause_button := scene.find_child("PauseButton", true, false) as Button
	if pause_button == null:
		_failures.append("%s: Level pause button missing" % _view_tag)
		return
	pause_button.pressed.emit()
	await _frames(8)
	await _shot("level_pause")
	scene.call("_close_pause")
	await _frames(4)
