extends SceneTree

## PC captures for the F7 polish round (docs/qa/pc-g1): 1920x1080 landscape and
## 1080x1920 portrait, real window (never --headless), no fixed oversample override.
##   godot --path . --script res://tests/capture_pc_g1.gd [out_dir]
## Items: Memory gallery plates (title, table panel, locked table), Memory HUD plates
## (badge, score, time), Endless plaque (with a best score), map scrollbar, and the map
## dragged to its four pan limits.

const VIEWS := [
	{"tag": "landscape_1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "portrait_1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
]
const OUT := "res://docs/qa/pc-g1"
const SAVE := "user://capture_pc_g1_save.json"
const BEST_SCORE := 4140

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
		printerr("CAPTURE PC-G1 FAIL: Game autoload missing")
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
		await _capture_memory()
		_game.progress = ProgressManager.new()
		var unlock := ProgressManager.endless_unlock_level()
		_game.progress.levels[str(unlock)] = {"completed": true, "stars": 1}
		_game.progress.endless_best = BEST_SCORE
		await _capture_map()
	_game.settings = saved_settings
	_game.progress = saved_progress
	_game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE PC-G1 OK dir=%s" % _out)
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE PC-G1 FAIL: " + failure)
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

# 1:1 crop (no downscale) of a control or of a logical rect.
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

func _capture_memory() -> void:
	var old := current_scene
	var old_id := old.get_instance_id() if old != null else 0
	_game.open_memory()
	var opened := await _wait_until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.name == "MemoryScreen" and current_scene.is_node_ready())
	if not opened:
		_failures.append("%s: MemoryScreen did not open" % _view_tag)
		return
	await _frames(12)
	await _shot("memory_select")
	var scene = current_scene
	await _crop_control(scene.find_child("title_plate", true, false) as Control, "memory_title_plate")
	await _crop_control(scene.find_child("TableButton1", true, false) as Control, "memory_table_panel")
	await _crop_control(scene.find_child("TableButton2", true, false) as Control, "memory_table_panel_locked")
	scene.call("start_table", 1)
	await _frames(12)
	await _shot("memory_hud")
	await _crop_control(scene.find_child("TableBadge", true, false) as Control, "memory_level_badge")
	await _crop_control(scene.find_child("ScoreCell", true, false) as Control, "memory_score_cell")
	await _crop_control(scene.find_child("TimeCell", true, false) as Control, "memory_time_cell")
	scene.call("back_to_select")
	await _frames(4)

func _capture_map() -> void:
	var old := current_scene
	var old_id := old.get_instance_id() if old != null else 0
	change_scene_to_file("res://scenes/level_select.tscn")
	var opened := await _wait_until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.name == "LevelSelectMap")
	if not opened:
		_failures.append("%s: map did not open" % _view_tag)
		return
	await _frames(25)
	await _shot("map_top")
	var map = current_scene
	await _crop_control(map.find_child("EndlessButton", true, false) as Control, "map_endless_button")
	await _crop_control(map.find_child("MemoryButton", true, false) as Control, "map_memory_button")
	var axis := int(map.call("_pan_axis"))
	if axis >= 0:
		var pan: Vector2 = map.get("_map_position")
		pan[axis] = float(map.call("_pan_min", axis))
		map.set("_map_position", pan)
		map.call("_layout_map_at_current_offset")
		await _frames(4)
		await _shot("map_scrolled")
		var track := map.get("_scroll_track") as Control
		var thumb := map.get("_scroll_thumb") as Control
		if track != null and thumb != null and track.visible:
			await _crop_rect(Rect2(track.position.x - 5.0, thumb.position.y - 24.0,
				float(map.SCROLLBAR_GUTTER) + 10.0, thumb.size.y + 48.0), "map_scrollbar")
	var min_x: float = float(map.call("_pan_min", Vector2.AXIS_X))
	var min_y: float = float(map.call("_pan_min", Vector2.AXIS_Y))
	for corner in [["top_left", Vector2(0.0, 0.0)], ["top_right", Vector2(min_x, 0.0)],
			["bottom_left", Vector2(0.0, min_y)], ["bottom_right", Vector2(min_x, min_y)]]:
		map.set("_map_position", corner[1])
		map.call("_clamp_map_pan")
		map.call("_layout_map_at_current_offset")
		await _frames(3)
		var art := map.get("_map_art") as Control
		var view := (map.get("_map_viewport") as Control).size
		var drawn := Rect2(art.position, art.size)
		if drawn.position.x > 0.01 or drawn.position.y > 0.01 or drawn.end.x < view.x - 0.01 or drawn.end.y < view.y - 0.01:
			_failures.append("%s: map does not cover the viewport at %s (%s vs %s)" % [_view_tag, str(corner[0]), str(drawn), str(view)])
		await _shot("map_limit_%s" % str(corner[0]))
