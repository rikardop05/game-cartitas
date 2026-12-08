extends SceneTree

# W2.5 safe area / notch, with a simulated camera cutout (SafeArea.simulated_insets), since the test
# devices have none: portrait cutout on top, landscape cutout on the left and on the right side.
# On the Level, the world map, the main menu and the Collection, no visible button (BaseButton) may
# overlap the cutout band, while the background still covers the whole screen. Then, with no cutout,
# every layout is exactly the old one (no shift).

const SafeArea := preload("res://scripts/ui/safe_area.gd")
const CUT := 40.0

const CASES := [
	{"tag": "portrait-top", "orientation": "portrait", "size": Vector2i(360, 640), "insets": Rect2(0, CUT, 0, 0), "band": Rect2(0, 0, 360, CUT)},
	{"tag": "portrait-top-tall", "orientation": "portrait", "size": Vector2i(360, 800), "insets": Rect2(0, CUT, 0, 0), "band": Rect2(0, 0, 360, CUT)},
	{"tag": "landscape-left", "orientation": "landscape", "size": Vector2i(740, 360), "insets": Rect2(CUT, 0, 0, 0), "band": Rect2(0, 0, CUT, 360)},
	{"tag": "landscape-right", "orientation": "landscape", "size": Vector2i(640, 360), "insets": Rect2(0, 0, CUT, 0), "band": Rect2(640 - CUT, 0, CUT, 360)},
]

var _failures: Array[String] = []
var _game

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _scene(scene_name: String, old_id: int, need_deal := false):
	for i in 900:
		await process_frame
		var cs := current_scene
		if cs != null and cs.get_instance_id() != old_id and cs.name == scene_name and cs.is_node_ready():
			if need_deal and not bool(cs.get("deal_complete")):
				continue
			await _frames(12)
			return cs
	_check(false, "scene %s did not load" % scene_name)
	return null

func _buttons_clear(scene: Node, band: Rect2, tag: String) -> void:
	var checked := 0
	for node in scene.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if not b.is_visible_in_tree() or b.mouse_filter == Control.MOUSE_FILTER_IGNORE and not _map_node(b):
			continue
		var r := b.get_global_rect()
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		# Map nodes scrolled off screen are not on screen at all.
		if not Rect2(Vector2.ZERO, Vector2(root.size)).intersects(r):
			continue
		checked += 1
		_check(not r.intersects(band), "%s: %s %s is under the cutout %s" % [tag, b.name, str(r), str(band)])
	_check(checked > 0, "%s: some buttons were checked" % tag)

func _map_node(b: BaseButton) -> bool:
	return String(b.name).begins_with("LevelNode") or b.name == "EndlessButton"

func _background_full(scene: Node, tag: String) -> void:
	var view := Rect2(Vector2.ZERO, Vector2(root.size))
	var covered := false
	for node in scene.get_children():
		var c := node as Control
		if c != null and c.visible and c.get_global_rect().grow(1.0).encloses(view) and (c is TextureRect or c.get_child_count() > 0):
			covered = true
			break
	_check(covered, "%s: a background still covers the whole screen" % tag)

func _run() -> void:
	_game = root.get_node("Game")
	_game.save_path = "user://smoke_safe_area_save.json"
	var saved_settings: Dictionary = _game.settings.duplicate()
	var old_id := 0
	for case in CASES:
		var tag: String = case["tag"]
		_game.settings["orientation"] = case["orientation"]
		_game.apply_orientation()
		root.size = case["size"]
		_game.sync_content_scale()
		SafeArea.simulated_insets = case["insets"]
		await _frames(3)
		_check(SafeArea.rect(root).size.is_equal_approx(Vector2(root.size) - Vector2(CUT, 0) if case["orientation"] == "landscape" else Vector2(root.size) - Vector2(0, CUT)),
			"%s: the safe rect is the screen minus the cutout (%s)" % [tag, str(SafeArea.rect(root))])
		var band: Rect2 = case["band"]
		# Level.
		_game.progress = ProgressManager.new()
		_game.endless_run = null
		_game.current_level_id = "1"
		change_scene_to_file("res://scenes/level.tscn")
		var level = await _scene("LevelScreen", old_id, true)
		if level != null:
			old_id = level.get_instance_id()
			_buttons_clear(level, band, tag + " Level")
			var layout := level.get_node("Layout") as Control
			_check(not layout.get_global_rect().intersects(band), "%s Level: the layout starts outside the cutout" % tag)
			_background_full(level, tag + " Level")
			# The pause menu (Pause button, rows) too.
			level.call("_on_back")
			await _frames(3)
			_buttons_clear(level, band, tag + " Level pause")
		# World map.
		_game.progress = ProgressManager.new()
		_game.go_to_map()
		var map = await _scene("LevelSelectMap", old_id)
		if map != null:
			old_id = map.get_instance_id()
			_buttons_clear(map, band, tag + " map")
		# Main menu.
		change_scene_to_file("res://scenes/main.tscn")
		var menu = await _scene("MainMenu", old_id)
		if menu != null:
			old_id = menu.get_instance_id()
			await _frames(6)
			_buttons_clear(menu, band, tag + " menu")
		# Collection.
		_game.open_collection("", "menu")
		var coll = await _scene("CollectionScreen", old_id)
		if coll != null:
			old_id = coll.get_instance_id()
			_buttons_clear(coll, band, tag + " collection")
	# No cutout: no shift at all.
	SafeArea.simulated_insets = Rect2()
	_check(SafeArea.insets(root) == Rect2(), "desktop without a cutout has no insets")
	_game.settings = saved_settings
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
