extends SceneTree

## F7e map fixes: full map and a 1:1 gutter crop at 1080x2220 portrait, 2220x1080 landscape and
## 720x1600, saved in docs/qa/map-f7e/ as <tag>_<suffix>.png. Windowed (GPU) run:
##   godot --path . --script res://tests/capture_map_f7e.gd -- <suffix>
## The gutter crop forces the map to its pan limit, where the old clamp left the dark backdrop
## visible in the scrollbar gutter.

const VIEWS := [
	{"tag": "portrait_1080x2220", "orientation": "portrait", "window": Vector2i(1080, 2220)},
	{"tag": "landscape_2220x1080", "orientation": "landscape", "window": Vector2i(2220, 1080)},
	{"tag": "portrait_720x1600", "orientation": "portrait", "window": Vector2i(720, 1600)},
]
const OUT := "res://docs/qa/map-f7e"
const SAVE := "user://capture_map_f7e_save.json"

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
		printerr("CAPTURE MAP F7E FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	_game.save_path = SAVE
	for view in VIEWS:
		await _set_view(view)
		await _capture_map(str(view["tag"]))
	_game.settings = saved_settings
	_game.progress = saved_progress
	_game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE MAP F7E OK suffix=%s dir=%s" % [_suffix, _out])
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE MAP F7E FAIL: " + failure)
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

func _capture_map(tag: String) -> void:
	_game.progress = ProgressManager.new()
	change_scene_to_file("res://scenes/level_select.tscn")
	if not await _wait_until(func(): return current_scene != null and current_scene.name == "LevelSelectMap"):
		_failures.append("%s: map did not open" % tag)
		return
	await _frames(40)
	await _shot_full("map_" + tag)
	# Gutter evidence: pan to the limit the code allows, then crop the right edge 1:1.
	var map = current_scene
	var pan: Vector2 = map.get("_map_position")
	pan.x = -1000000.0
	map.set("_map_position", pan)
	map.call("_clamp_map_pan")
	map.call("_layout_map_at_current_offset")
	await _frames(4)
	var area: Rect2 = map.call("_map_area")
	var view: Vector2 = (map.get("_map_viewport") as Control).size
	await _crop_rect(Rect2(view.x - 60.0, area.position.y + 60.0, 60.0, 240.0), "gutter_" + tag)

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
		_failures.append("empty crop %s" % tag)
		return
	var path := "%s/%s_%s.png" % [_out, tag, _suffix]
	var err := image.get_region(crop).save_png(path)
	if err != OK:
		_failures.append("could not save %s (err %d)" % [path, err])
	else:
		print("CROP %s %dx%d" % [path, crop.size.x, crop.size.y])

func _shot_full(tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s_%s.png" % [_out, tag, _suffix]
	var err := image.save_png(path)
	if err != OK:
		_failures.append("could not save %s (err %d)" % [path, err])
	else:
		print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])
