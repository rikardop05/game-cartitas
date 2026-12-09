extends SceneTree

# W1.2 Android back (NOTIFICATION_WM_GO_BACK_REQUEST, quit_on_go_back off) outside the Level:
# - project setting: the back never quits by itself;
# - root menu: the first back only warns (QuitToast, "press back again"), the game stays;
# - menu Options: back returns to the menu; menu Help: back returns to the menu;
# - world map: back goes to the menu; Esc too;
# - Collection: back closes an open card detail first, then returns to whoever opened it.
# (The second back on the root menu calls get_tree().quit(), which this smoke cannot exercise.)

var _failures: Array[String] = []
var _game

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _scene(scene_name: String, previous_id := 0, frames := 300):
	for i in frames:
		await process_frame
		var cs := current_scene
		if cs != null and cs.get_instance_id() != previous_id and cs.name == scene_name and cs.is_node_ready():
			await _frames(3)
			return cs
	_check(false, "scene %s did not load" % scene_name)
	return null

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame

func _run() -> void:
	_game = root.get_node("Game")
	_game.save_path = "user://smoke_back_nav_save.json"
	_check(ProjectSettings.get_setting("application/config/quit_on_go_back", true) == false, "quit_on_go_back is off")
	_check(InputMap.has_action("pause"), "the pause action exists")

	change_scene_to_file("res://scenes/main.tscn")
	var menu = await _scene("MainMenu")
	if menu == null:
		return _finish()
	var menu_id: int = menu.get_instance_id()
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	var toast := menu.get_node_or_null("QuitToast") as Control
	_check(toast != null, "root menu: the first back shows the exit warning")
	if toast != null:
		var label := toast.get_node("Text") as Label
		_check(label.text == Localizer.t("quit_app_confirm"), "the warning text comes from the Localizer")
		_check(Rect2(Vector2.ZERO, menu.get_viewport_rect().size).encloses(toast.get_global_rect()), "the warning is on screen")
	_check(current_scene.get_instance_id() == menu_id, "root menu: one back does not leave")

	# W3.7: Quit only on desktop.
	_check(menu.find_child("QuitButton", true, false) != null, "desktop: the menu has Quit")
	var MainMenuScript = menu.get_script()
	MainMenuScript.set("mobile_override", 1)
	menu.call("_build")
	await _frames(2)
	_check(menu.find_child("QuitButton", true, false) == null, "mobile: the menu has no Quit")
	_check(menu.find_child("PlayButton", true, false) != null and menu.find_child("OptionsButton", true, false) != null, "mobile: Play and Options stay")
	MainMenuScript.set("mobile_override", -1)
	menu.call("_build")
	await _frames(2)

	menu.call("_on_options")
	await _frames(2)
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	_check(int(menu.get("_screen")) == 0, "menu Options: back returns to the menu")
	menu.call("_on_help")
	await _frames(2)
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	_check(int(menu.get("_screen")) == 0, "menu Help: back returns to the menu")

	# A resize right before a scene change must not touch the freed menu (main_menu.gd relayout).
	menu.call("_on_viewport_resized")
	# World map: back -> menu, Esc -> menu.
	_game.go_to_map()
	var map = await _scene("LevelSelectMap", menu_id)
	if map == null:
		return _finish()
	# Scene ids are read BEFORE the action that frees the scene: calling a method (even get_instance_id)
	# on a variable that already points to a freed scene is undefined behaviour in Godot 4.7 and
	# SIGSEGVs the engine natively (O-41, tests/smoke_back_nav.gd crash on Esc).
	var map_id: int = map.get_instance_id()
	map.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var menu2 = await _scene("MainMenu", map_id)
	_check(menu2 != null, "map: back goes to the menu")
	var menu2_id: int = menu2.get_instance_id() if menu2 != null else 0
	_game.go_to_map()
	var map2 = await _scene("LevelSelectMap", menu2_id)
	if map2 != null:
		var map2_id: int = map2.get_instance_id()
		await _key(KEY_ESCAPE)
		_check(await _scene("MainMenu", map2_id) != null, "map: Esc goes to the menu")

	# Collection opened from the map: the detail closes first, then back returns to the map.
	_game.progress = ProgressManager.new()
	var by_level := LevelLoader.hero_cards_by_level()
	for level_id in by_level.keys():
		_game.progress.record_victory(str(level_id), 3, [])
		_game.progress.grant_hero_card(level_id, 3, by_level[level_id])
		break
	_game.open_collection("", "levels")
	var coll = await _scene("CollectionScreen")
	if coll != null:
		await _frames(5)
		var slot: Button = null
		for b in coll.find_children("Slot_*", "Button", true, false):
			b.pressed.emit()
			await _frames(2)
			if coll.get("_detail") != null:
				slot = b
				break
		_check(slot != null, "collection: a card detail opens")
		if slot != null:
			coll.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			await _frames(3)
			_check(coll.get("_detail") == null and current_scene == coll, "collection: back closes the detail first")
		var coll_id: int = coll.get_instance_id()
		coll.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		_check(await _scene("LevelSelectMap", coll_id) != null, "collection: back returns to the map that opened it")
	_finish()

func _finish() -> void:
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
