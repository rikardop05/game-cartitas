extends SceneTree

## PC captures for pc-g2: the tall map (top and end of the scroll, portrait and landscape)
## and the Memory HUD back/pause buttons. Real window, no fixed oversample override.
##   godot --path . --script res://tests/capture_pc_g2.gd [out_dir]

const VIEWS := [
	{"tag": "landscape_1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "portrait_1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
]
const OUT := "res://docs/qa/pc-g2"
const SAVE := "user://capture_pc_g2_save.json"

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
		printerr("CAPTURE PC-G2 FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	_game.save_path = SAVE
	LoadingScreen._test_minimum_seconds = 0.1
	for view in VIEWS:
		await _set_view(view)
		_game.progress = ProgressManager.new()
		# Every campaign Level done: the pin marks Level 30, the top of the map.
		for i in range(1, 30):
			_game.progress.levels[str(i)] = {"completed": true, "stars": 1}
		await _capture_map()
		_game.progress = ProgressManager.new()
		await _capture_memory()
	_game.settings = saved_settings
	_game.progress = saved_progress
	_game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE PC-G2 OK dir=%s" % _out)
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE PC-G2 FAIL: " + failure)
	quit(1)

func _set_view(view: Dictionary) -> void:
	_view_tag = str(view["tag"])
	_game.settings["orientation"] = str(view["orientation"])
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(view["window"])
	root.size = view["window"]
	_game.sync_content_scale()
	await _frames(8)
	print("VIEW %s requested=%s real=%s oversample=%.1f" % [_view_tag, str(view["window"]), str(root.size), UiHelpers.ui_oversample()])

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

func _crop_rect(rect: Rect2, tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var transform := root.get_final_transform()
	var origin := transform * rect.position
	var k := transform.get_scale()
	var crop := Rect2i(Vector2i(roundi(origin.x), roundi(origin.y)),
		Vector2i(roundi(rect.size.x * k.x), roundi(rect.size.y * k.y)))
	crop = crop.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if crop.size.x <= 0 or crop.size.y <= 0:
		_failures.append("%s: empty crop %s" % [_view_tag, tag])
		return
	var path := "%s/%s_%s.png" % [_out, tag, _view_tag]
	var err := image.get_region(crop).save_png(path)
	if err != OK:
		_failures.append("%s: could not save crop %s (err %d)" % [_view_tag, path, err])
	else:
		print("CROP %s %dx%d" % [path, crop.size.x, crop.size.y])

func _crop_control(control: Control, tag: String) -> void:
	if control == null or not is_instance_valid(control):
		_failures.append("%s: no control for %s" % [_view_tag, tag])
		return
	await _crop_rect(control.get_global_rect(), tag)

func _capture_map() -> void:
	var old := current_scene
	var old_id := old.get_instance_id() if old != null else 0
	change_scene_to_file("res://scenes/level_select.tscn")
	var opened := await _wait_until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.name == "LevelSelectMap")
	if not opened:
		_failures.append("%s: map did not open" % _view_tag)
		return
	await _frames(25)
	var map = current_scene
	var axis := int(map.call("_pan_axis"))
	var min_p: float = float(map.call("_pan_min", axis)) if axis >= 0 else 0.0
	for entry in [["top", 0.0], ["end", min_p]]:
		var pan: Vector2 = map.get("_map_position")
		if axis >= 0:
			pan[axis] = float(entry[1])
		map.set("_map_position", pan)
		map.call("_clamp_map_pan")
		map.call("_layout_map_at_current_offset")
		await _frames(4)
		await _shot("map_%s" % str(entry[0]))
		var pin := map.get("_pin") as Control
		var header := map.get("_header") as Control
		if pin != null and header != null and pin.visible and str(entry[0]) == "top":
			var bar_bottom := header.get_global_rect().end.y - (map.get("_map_viewport") as Control).get_global_rect().position.y
			if pin.get_global_rect().position.y < bar_bottom - 0.5:
				_failures.append("%s: the pin is under the top bar at the map top (pin %s, bar bottom %.1f)" % [
					_view_tag, str(pin.get_global_rect()), bar_bottom])
		await _crop_control(map.find_child("EndlessButton", true, false) as Control, "map_endless_%s" % str(entry[0]))

func _capture_memory() -> void:
	var old := current_scene
	var old_id := old.get_instance_id() if old != null else 0
	_game.open_memory()
	var opened := await _wait_until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.name == "MemoryScreen" and current_scene.is_node_ready())
	if not opened:
		_failures.append("%s: MemoryScreen did not open" % _view_tag)
		return
	await _frames(12)
	var scene = current_scene
	scene.call("start_table", 1)
	await _frames(12)
	await _shot("memory_hud")
	var back := scene.find_child("BackButton", true, false) as Control
	var pause := scene.find_child("PauseButton", true, false) as Control
	await _crop_control(back, "memory_hud_back")
	await _crop_control(pause, "memory_hud_pause")
	if back != null and pause != null:
		if absf(back.size.x - pause.size.x) > 0.5 or absf(back.size.y - pause.size.y) > 0.5:
			_failures.append("%s: back %s and pause %s differ in size" % [_view_tag, str(back.size), str(pause.size)])
		if absf(back.get_global_rect().get_center().y - pause.get_global_rect().get_center().y) > 0.5:
			_failures.append("%s: back and pause are not on the same line" % _view_tag)
	scene.call("back_to_select")
	await _frames(4)
