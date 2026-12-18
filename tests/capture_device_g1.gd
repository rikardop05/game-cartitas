extends SceneTree

## G1 device-quality evidence: 1:1 crops of the Memory plates (title, table, HUD, badge), the
## Endless button, the scrollbar and the map at its pan limits, at real PC window sizes.
## Windowed (GPU) run, never --headless:
##   godot --path . --script res://tests/capture_device_g1.gd -- <before|after> [out_dir]
## "before" reproduces the old look by baking at the design resolution (oversample 1) and by
## clamping the map to the interactive area; "after" runs the shipped code with the window's
## measured oversample factor (no override).

const VIEWS := [
	{"tag": "landscape_1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "portrait_1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
	{"tag": "portrait_720x1600", "orientation": "portrait", "window": Vector2i(720, 1600)},
]
const OUT := "res://docs/qa/device-g1"
const SAVE := "user://capture_device_g1_save.json"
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
		printerr("CAPTURE G1 FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	_game.save_path = SAVE
	# "before": the old design-resolution bake; "after": the window's measured factor.
	UiHelpers.oversample_override = 1.0 if _suffix == "before" else 0.0
	for view in VIEWS:
		await _set_view(view)
		_game.progress = ProgressManager.new()
		_game.progress.record_memory_result(1, 1200, 5, 42.0)
		_game.progress.record_memory_result(2, 1500, 6, 55.0)
		await _capture_memory(str(view["tag"]))
		_game.progress = ProgressManager.new()
		await _capture_map(str(view["tag"]))
	UiHelpers.oversample_override = 0.0
	_game.settings = saved_settings
	_game.progress = saved_progress
	_game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE G1 OK suffix=%s dir=%s" % [_suffix, _out])
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE G1 FAIL: " + failure)
	quit(1)

func _set_view(view: Dictionary) -> void:
	_game.settings["orientation"] = str(view["orientation"])
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(view["window"])
	root.size = view["window"]
	_game.sync_content_scale()
	await _frames(6)
	print("VIEW %s requested=%s oversample=%.2f" % [str(view["tag"]), str(view["window"]), UiHelpers.ui_oversample()])

func _capture_memory(tag: String) -> void:
	change_scene_to_file("res://scenes/memory.tscn")
	if not await _wait_until(func(): return current_scene != null and current_scene.name == "MemoryScreen"):
		_failures.append("%s: Memory did not open" % tag)
		return
	await _frames(30)
	var scene = current_scene
	await _crop_control(scene.find_child("title_plate", true, false) as Control, tag, "memory_title")
	await _crop_control(scene.find_child("TableButton1", true, false) as Control, tag, "memory_table")
	await _crop_control(scene.find_child("TableButton4", true, false) as Control, tag, "memory_table_locked")
	scene.call("start_table", 1, MEMORY_SEED)
	await _frames(30)
	await _crop_control(scene.find_child("ScoreCell", true, false) as Control, tag, "memory_stat_points")
	await _crop_control(scene.find_child("TimeCell", true, false) as Control, tag, "memory_stat_time")
	await _crop_control(scene.find_child("TableBadge", true, false) as Control, tag, "memory_badge")

func _capture_map(tag: String) -> void:
	change_scene_to_file("res://scenes/level_select.tscn")
	if not await _wait_until(func(): return current_scene != null and current_scene.name == "LevelSelectMap"):
		_failures.append("%s: map did not open" % tag)
		return
	await _frames(30)
	var map = current_scene
	await _crop_control(map.find_child("EndlessButton", true, false) as Control, tag, "endless_button")
	await _crop_control(map.find_child("MapScrollTrack", true, false) as Control, tag, "scrollbar")
	# The map at its two reachable pan limits: never any background outside the picture.
	var axis := int(map.call("_pan_axis"))
	if axis < 0:
		return
	for end in ["max", "min"]:
		var pan: Vector2 = map.get("_map_position")
		pan[axis] = 0.0 if end == "max" else -1000000.0
		map.set("_map_position", pan)
		if _suffix == "before":
			# Old clamp: the interactive area, not the full viewport.
			map.call("_clamp_map_pan")
			var area: Rect2 = map.call("_map_area")
			pan = map.get("_map_position")
			pan[axis] = 0.0 if end == "max" else area.size[axis] - float(map.MAP_SOURCE_SIZE[axis]) * float(map.get("_map_scale"))
			map.set("_map_position", pan)
		else:
			map.call("_clamp_map_pan")
		map.call("_layout_map_at_current_offset")
		await _frames(4)
		await _shot_full(tag, "map_limit_%s" % end)

func _crop_control(control: Control, tag: String, name_tag: String) -> void:
	if control == null or not is_instance_valid(control):
		_failures.append("%s: no control for %s" % [tag, name_tag])
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var transform := root.get_final_transform()
	var rect := control.get_global_rect()
	var origin := transform * rect.position
	var k := transform.get_scale()
	var crop := Rect2i(Vector2i(roundi(origin.x), roundi(origin.y)),
		Vector2i(roundi(rect.size.x * k.x), roundi(rect.size.y * k.y)))
	crop = crop.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if crop.size.x <= 0 or crop.size.y <= 0:
		_failures.append("%s: empty crop %s" % [tag, name_tag])
		return
	var path := "%s/%s_%s_%s.png" % [_out, name_tag, tag, _suffix]
	var err := image.get_region(crop).save_png(path)
	if err != OK:
		_failures.append("could not save %s (err %d)" % [path, err])
	else:
		print("CROP %s %dx%d" % [path, crop.size.x, crop.size.y])

func _shot_full(tag: String, name_tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s_%s_%s.png" % [_out, name_tag, tag, _suffix]
	var err := image.save_png(path)
	if err != OK:
		_failures.append("could not save %s (err %d)" % [path, err])
	else:
		print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])
