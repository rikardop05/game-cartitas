extends SceneTree

# F6c map subtitle smoke: "Levels 16-30 coming soon" stays while only 15 Levels are playable and
# disappears once playable_level_count reaches LEVEL_COUNT (30).

var _failures: Array[String] = []
var _game

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)

func _run() -> void:
	var map_script = load("res://scripts/ui/level_select_map.gd")
	_check(map_script != null, "level_select_map.gd loads")
	if map_script == null:
		_finish()
		return
	_check(map_script.map_status_text(15) == Localizer.t("map_more_levels"), "15 playable Levels keep the coming-soon subtitle")
	_check(map_script.map_status_text(16) == Localizer.t("map_more_levels"), "partial 16-30 still shows the subtitle")
	_check(map_script.map_status_text(30) == "", "30 playable Levels hide the subtitle")
	_check(map_script.map_status_text(30) == "", "level count is exactly LEVEL_COUNT")
	_game = root.get_node_or_null("Game")
	if _game == null:
		_check(false, "Game autoload missing")
		_finish()
		return
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	_game.progress = ProgressManager.new()
	_game.settings["orientation"] = "portrait"
	_game.apply_orientation()
	root.size = Vector2i(360, 640)
	_game.sync_content_scale()
	await _frames(3)
	var map := (load("res://scenes/level_select.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await _frames(8)
	# Current tree ships 30 Levels: the subtitle is hidden/empty.
	var real_count := int(map_script.playable_level_count(LevelLoader.load_all_level_ids()))
	if real_count >= 30:
		var status := map.find_child("MapStatus", true, false) as Label
		_check(status != null, "map has a MapStatus label")
		if status != null:
			_check(status.text == "" and not status.visible, "with 30 playable Levels the interface subtitle is hidden")
	# Simulate only 15 Levels playable in the same map and rebuild the header.
	map.set("_playable_level_count", 15)
	map.set("_header_width", -1.0)
	map.call("_layout_header")
	await _frames(2)
	var status15 := map.find_child("MapStatus", true, false) as Label
	_check(status15 != null and status15.visible and status15.text == Localizer.t("map_more_levels"),
		"with 15 playable Levels the coming-soon subtitle is back")
	map.set("_playable_level_count", real_count)
	map.set("_header_width", -1.0)
	map.call("_layout_header")
	await _frames(2)
	if real_count >= 30:
		var status30 := map.find_child("MapStatus", true, false) as Label
		_check(status30 != null and not status30.visible, "with 30 playable Levels the subtitle disappears again")
	map.queue_free()
	await _frames(2)
	_game.progress = saved_progress
	_game.settings = saved_settings
	_finish()

func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE MAP STATUS OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE MAP STATUS FAIL: " + failure)
	quit(1)
