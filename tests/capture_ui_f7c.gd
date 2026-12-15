extends SceneTree

## F7 part 3 captures (map + HUD plates): 1080x2220 portrait and 2220x1080 landscape, saved in
## docs/qa/ui-f7c/. Windowed (GPU) run, never --headless:
##   godot --path . --script res://tests/capture_ui_f7c.gd [out_dir]
## Full shots: map_top / map_scrolled (with the scrollbar), endless_hud (score plate on the
## Endless HUD). 1:1 crops: board_top (the two rim strips in place), btn_plate_memory,
## btn_plate_endless, score_plate, info_strip_star, info_strip_progress.

const VIEWS := [
	{"tag": "portrait", "orientation": "portrait", "window": Vector2i(1080, 2220)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(2220, 1080)},
]
const OUT := "res://docs/qa/ui-f7c"
const SAVE := "user://capture_ui_f7c_save.json"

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
		printerr("CAPTURE UI F7C FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	LoadingScreen._test_minimum_seconds = 0.1
	for view in VIEWS:
		await _set_view(view)
		_game.progress = ProgressManager.new()
		await _capture_map()
		_game.progress = ProgressManager.new()
		await _capture_endless()
		_game.progress = ProgressManager.new()
		await _capture_board_top()
	LevelLoader.deterministic = false
	_game.settings = saved_settings
	_game.progress = saved_progress
	_game.save_path = saved_path
	_game.endless_run = null
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE UI F7C OK dir=%s" % _out)
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE UI F7C FAIL: " + failure)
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

func _clean_ui(scene: Node) -> void:
	for node in scene.find_children("*", "Control", true, false):
		(node as Control).tooltip_text = ""
	if scene.get("_pause_open") == true:
		scene.call("_close_pause")
		await _frames(3)
	var mascot: Node = scene.find_child("Mascot", true, false)
	if mascot != null and mascot.has_method("hide_bubble"):
		mascot.call("hide_bubble", true)
	await _frames(4)

func _capture_map() -> void:
	change_scene_to_file("res://scenes/level_select.tscn")
	var opened := await _wait_until(func(): return current_scene != null and current_scene.name == "LevelSelectMap")
	if not opened:
		_failures.append("%s: map did not open" % _view_tag)
		return
	await _frames(40)
	await _shot("map_top")
	var map := current_scene
	var axis := int(map.call("_pan_axis"))
	if axis >= 0:
		var area: Rect2 = map.call("_map_area")
		var pan: Vector2 = map.get("_map_position")
		pan[axis] = area.size[axis] - float(map.MAP_SOURCE_SIZE[axis]) * float(map.get("_map_scale"))
		map.set("_map_position", pan)
		map.call("_layout_map_at_current_offset")
		await _frames(4)
	await _shot("map_scrolled")
	await _crop_control(map.find_child("MemoryButton", true, false) as Control, "btn_plate_memory")
	await _crop_control(map.find_child("EndlessButton", true, false) as Control, "btn_plate_endless")
	var scroll_track := map.get("_scroll_track") as Control
	var scroll_thumb := map.get("_scroll_thumb") as Control
	if scroll_track != null and scroll_thumb != null and scroll_track.visible:
		# A 1:1 window of the bar around the thumb (the bar itself is tall and thin).
		await _crop_rect(Rect2(scroll_track.position.x - 5.0, scroll_thumb.position.y - 24.0,
			float(map.SCROLLBAR_GUTTER) + 10.0, scroll_thumb.size.y + 48.0), "scrollbar")

func _capture_endless() -> void:
	_game.start_endless(false)
	var opened := await _wait_until(func():
		return current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null)
	if not opened:
		_failures.append("%s: endless Level did not open" % _view_tag)
		return
	var scene = current_scene
	await _wait_until(func(): return not scene.is_dealing())
	await _frames(30)
	await _clean_ui(scene)
	await _shot("endless_hud")
	await _crop_control(scene.find_child("ScorePill", true, false) as Control, "score_plate")

func _capture_board_top() -> void:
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
	await _frames(30)
	await _clean_ui(scene)
	var band: Rect2 = scene.call("_rim_band")
	# Grown vertically: the stone strips wrap the text past the band itself.
	await _crop_rect(Rect2(band.position - Vector2(0.0, 10.0), band.size + Vector2(0.0, 20.0)), "board_top")
	await _crop_control(scene.find_child("StarTimeStrip", true, false) as Control, "info_strip_star")
	await _crop_control(scene.find_child("LevelProgressStrip", true, false) as Control, "info_strip_progress")
