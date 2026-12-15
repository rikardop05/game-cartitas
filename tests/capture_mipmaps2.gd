extends SceneTree

## F7 second mipmap batch: 1:1 evidence at 1080x2220 of a map node with its lock and pin, the
## Selecionar nivel bar and a Collection page with silhouettes, before and after the .import fix.
## Windowed (GPU) run, never --headless:
##   godot --path . --script res://tests/capture_mipmaps2.gd -- <suffix> [out_dir]
## The "before" run must happen before the reimport (the .ctex still holds the old textures).

const OUT := "res://docs/qa/mipmaps2"
const SAVE := "user://capture_mipmaps2_save.json"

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
		printerr("CAPTURE MIPMAPS2 FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	_game.save_path = SAVE
	_game.settings["orientation"] = "portrait"
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1080, 2220))
	root.size = Vector2i(1080, 2220)
	_game.sync_content_scale()
	await _frames(6)
	# 1. Map: node 10 carries the pin, node 11 the lock.
	_game.progress = ProgressManager.new()
	_game.progress.unlocked_level = 10
	change_scene_to_file("res://scenes/level_select.tscn")
	if await _wait_until(func(): return current_scene != null and current_scene.name == "LevelSelectMap"):
		await _frames(40)
		var map = current_scene
		var node10 := map.find_child("LevelNode10", true, false) as Control
		var pin := map.find_child("LevelPin", true, false) as Control
		var lock := map.find_child("LockedLevel11", true, false) as Control
		if node10 == null or pin == null or lock == null:
			_failures.append("map node, pin or lock missing")
		else:
			var region := Rect2(node10.get_global_rect())
			region = region.merge(pin.get_global_rect()).merge(lock.get_global_rect()).grow(8.0)
			await _crop_rect(region, "map_node_lock_pin")
		var header := map.find_child("MapHeader", true, false) as Control
		if header == null:
			_failures.append("map header missing")
		else:
			await _crop_rect(header.get_global_rect(), "select_level_bar")
	# 2. Collection page with every Hero Card still locked (silhouettes).
	_game.progress = ProgressManager.new()
	_game.collection_highlight = ""
	_game.collection_return = "menu"
	change_scene_to_file("res://scenes/collection.tscn")
	if await _wait_until(func():
			return current_scene != null and (current_scene.name == "Collection"
				or current_scene.find_child("CollectionGrid", true, false) != null)):
		await _frames(30)
		await _shot_full("collection_silhouettes")
	_game.settings = saved_settings
	_game.progress = saved_progress
	_game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE MIPMAPS2 OK suffix=%s dir=%s" % [_suffix, _out])
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE MIPMAPS2 FAIL: " + failure)
	quit(1)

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
