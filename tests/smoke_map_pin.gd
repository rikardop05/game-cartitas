extends SceneTree

# Level map art smoke: locked nodes use the painted lock rings (variant by the level's SCENE), the pin
# sits on the current Level with the hero's face inside its core, never covers that node's own
# number/button, ignores the pointer, and follows the map when it pans.

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)

func _run() -> void:
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate()
	game.progress = ProgressManager.new()
	game.progress.unlocked_level = 10
	game.settings["orientation"] = "portrait"
	game.apply_orientation()
	root.size = Vector2i(360, 640)
	game.sync_content_scale()
	var map: Control = load("res://scripts/ui/level_select_map.gd").new()
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(map)
	for i in 6:
		await process_frame
	# Painted locks, variant by scene: every theme resolves to a real file; the table is scene-keyed.
	for theme in ["stone", "vine", "ice", "arcane"]:
		_check(ResourceLoader.exists(MapArt.lock_path(theme)), "lock art missing for theme %s" % theme)
	for level_id in range(1, 16):
		_check(MapArt.THEME_BY_SCENE.has(AmbientProfiles.for_path(UiHelpers.background_path(true, level_id)).id) or MapArt.theme_for_level(level_id) == MapArt.DEFAULT_THEME,
			"level %d has no ring theme" % level_id)
	var lock := map.find_child("LockedLevel11", true, false) as Control
	_check(lock != null and lock.get_node_or_null("LockArt") is TextureRect, "locked level 11 uses the painted lock")
	var endless_lock := map.find_child("EndlessLock", true, false) if game.progress.is_endless_unlocked() == false else null
	_check(endless_lock == null or endless_lock.get_node_or_null("LockArt") is TextureRect, "endless lock uses the painted lock")
	# Pin on the current Level.
	var pin := map.find_child("LevelPin", true, false) as Control
	_check(pin != null, "pin exists")
	if pin != null:
		_check(pin.mouse_filter == Control.MOUSE_FILTER_IGNORE, "pin ignores the pointer")
		var face := pin.find_child("PinFace", true, false) as TextureRect
		_check(face != null and face.texture != null and face.material is ShaderMaterial, "pin face is a clipped hero portrait")
		var button := map.find_child("LevelNode10", true, false) as Button
		# Anchored: the tip (bottom centre) is on the node's vertical axis, just above its centre, so
		# the number (centre +- ~8 design px) stays clear.
		var node_center := button.position + button.size * 0.5
		var tip := pin.position + Vector2(pin.size.x * 0.5, pin.size.y)
		_check(absf(tip.x - node_center.x) < 1.0, "pin tip is on node 10's axis (%s vs %s)" % [tip.x, node_center.x])
		_check(tip.y < node_center.y - 4.0 and tip.y > node_center.y - button.size.y, "pin tip touches the top of node 10 (%s vs %s)" % [tip.y, node_center.y])
		var before := pin.position
		map.set("_map_position", (map.get("_map_position") as Vector2) + Vector2(-30.0, 0.0))
		map.call("_layout_map_at_current_offset")
		_check(absf((pin.position - before).x + 30.0) < 0.5, "pin follows the pan")
	game.progress = saved_progress
	game.settings = saved_settings
	if _failures.is_empty():
		print("SMOKE MAP PIN OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)
