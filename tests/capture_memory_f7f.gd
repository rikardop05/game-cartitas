extends SceneTree

## F7f Memory bubble captures: 1080x2220 portrait, 2220x1080 landscape and 720x1600, saved in
## docs/qa/memory-f7f/ as hud_<tag>_<suffix>.png. Windowed (GPU) run:
##   godot --path . --script res://tests/capture_memory_f7f.gd -- <suffix>

const VIEWS := [
	{"tag": "portrait_1080x2220", "orientation": "portrait", "window": Vector2i(1080, 2220)},
	{"tag": "landscape_2220x1080", "orientation": "landscape", "window": Vector2i(2220, 1080)},
	{"tag": "portrait_720x1600", "orientation": "portrait", "window": Vector2i(720, 1600)},
]
const OUT := "res://docs/qa/memory-f7f"
const SAVE := "user://capture_memory_f7f_save.json"
const MEMORY_SEED := 20261214

var _game: Node
var _out := ""
var _suffix := "after"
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
	_suffix = str(args[0]) if args.size() > 0 else "after"
	_out = str(args[1]) if args.size() > 1 else ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("CAPTURE MEMORY F7F FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	_game.save_path = SAVE
	_game.progress = ProgressManager.new()
	_game.progress.record_memory_result(1, 1200, 5, 42.0)
	_game.progress.record_memory_result(2, 1500, 6, 55.0)
	for view in VIEWS:
		await _set_view(view)
		await _capture(str(view["tag"]))
	_game.settings = saved_settings
	_game.progress = saved_progress
	_game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE MEMORY F7F OK suffix=%s dir=%s" % [_suffix, _out])
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE MEMORY F7F FAIL: " + failure)
	quit(1)

func _set_view(view: Dictionary) -> void:
	_game.settings["orientation"] = str(view["orientation"])
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(view["window"])
	root.size = view["window"]
	_game.sync_content_scale()
	await _frames(6)
	print("VIEW %s requested=%s" % [str(view["tag"]), str(view["window"])])

func _capture(tag: String) -> void:
	change_scene_to_file("res://scenes/memory.tscn")
	if not await _wait_until(func(): return current_scene != null and current_scene.name == "MemoryScreen"):
		_failures.append("%s: Memory did not open" % tag)
		return
	await _frames(20)
	current_scene.call("start_table", 1, MEMORY_SEED)
	# The intro bubble is on screen for the shot (it fades after a few seconds).
	await _frames(24)
	await _shot("hud_" + tag)

func _shot(tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s_%s.png" % [_out, tag, _suffix]
	var err := image.save_png(path)
	if err != OK:
		_failures.append("could not save %s (err %d)" % [path, err])
	else:
		print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])
