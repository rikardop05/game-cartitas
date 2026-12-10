extends SceneTree

# W1.4 result-screen input smoke, with real input (Input.parse_input_event):
# - defeat: Enter with nothing focused = Try again, Esc = Quit to the world map, arrows focus the
#   first plate, a double click on Try again changes the scene once;
# - victory: the Hero Card reveal takes Enter (skip, then Continue) before the victory plates; then
#   Esc = Quit to the map;
# - both orientations.

var _failures: Array[String] = []
var _game

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame

func _click(c: Control, double := false) -> void:
	var at := root.get_screen_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.double_click = double and pressed
		e.position = at
		e.global_position = at
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(e)
		await process_frame

func _level(orientation: String, won: bool):
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	root.size = Vector2i(360, 640) if orientation == "portrait" else Vector2i(640, 360)
	# A Level just restarted by the previous step is still running its intro: let it settle first.
	for i in 900:
		var cs := current_scene
		if cs == null or cs.name != "LevelScreen" or bool(cs.get("deal_complete")):
			break
		await process_frame
	await _frames(45)
	_game.progress = ProgressManager.new()
	_game.endless_run = null
	_game.current_level_id = "1"
	change_scene_to_file("res://scenes/level.tscn")
	var scene = null
	for i in 900:
		await process_frame
		var cs = current_scene
		if cs != null and cs.name == "LevelScreen" and cs.get("controller") != null and cs.get("deal_complete"):
			scene = cs
			break
	if scene == null:
		_fail("no LevelScreen")
		return null
	await _frames(5)
	if won:
		scene.controller.stars = 3
		scene.controller.status = GameController.Status.WON
	else:
		scene.controller.status = GameController.Status.LOST
	var overlay_name := "VictoryOverlay" if won else "DefeatOverlay"
	for i in 300:
		await process_frame
		if scene.find_child(overlay_name, true, false) != null:
			break
	await _frames(5)
	return scene

# Waits for the current scene to be another instance than `old_id`; returns its name ("" if none).
func _changed_from(old_id: int, frames := 60) -> String:
	for i in frames:
		var cs := current_scene
		if cs != null and is_instance_valid(cs) and cs.get_instance_id() != old_id and cs.is_node_ready():
			return String(cs.name)
		await process_frame
	return ""

func _run() -> void:
	_game = root.get_node("Game")
	_game.save_path = "user://smoke_end_input_save.json"
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	for orientation in ["portrait", "landscape"]:
		var tag: String = orientation
		# Defeat: Enter = Try again.
		var scene = await _level(orientation, false)
		if scene == null:
			break
		var sid: int = scene.get_instance_id()
		_check(scene.find_child("DefeatRetry", true, false).focus_mode == Control.FOCUS_ALL, "%s: defeat plates are focusable" % tag)
		await _key(KEY_ENTER)
		_check(await _changed_from(sid) == "LevelScreen", "%s: Enter on the defeat screen retries" % tag)
		# Defeat: arrows focus Try again first, Esc = Quit to the map.
		scene = await _level(orientation, false)
		sid = scene.get_instance_id()
		await _key(KEY_DOWN)
		var focused := root.gui_get_focus_owner()
		_check(focused != null and focused.name == "DefeatRetry", "%s: the first arrow focuses Try again (%s)" % [tag, focused.name if focused != null else "<none>"])
		await _key(KEY_DOWN)
		focused = root.gui_get_focus_owner()
		_check(focused != null and focused.name == "DefeatQuit", "%s: the next arrow moves to Quit" % tag)
		await _key(KEY_ESCAPE)
		_check(await _changed_from(sid) == "LevelSelectMap", "%s: Esc on the defeat screen goes to the world map" % tag)
		# Defeat: mouse Quit goes to the map too.
		scene = await _level(orientation, false)
		sid = scene.get_instance_id()
		await _click(scene.find_child("DefeatQuit", true, false))
		_check(await _changed_from(sid) == "LevelSelectMap", "%s: clicking Quit on the defeat screen goes to the world map" % tag)
		# A double press on Try again (two presses before the scene changes) runs the action once.
		scene = await _level(orientation, false)
		sid = scene.get_instance_id()
		var retry := scene.find_child("DefeatRetry", true, false) as Button
		var quit_btn := scene.find_child("DefeatQuit", true, false) as Button
		retry.pressed.emit()
		quit_btn.pressed.emit()   # a second action in the same frame must be ignored
		_check(bool(scene.get("_end_action_taken")), "%s: the first press on Try again is taken" % tag)
		_check(await _changed_from(sid) == "LevelScreen", "%s: Try again wins over the second press (Level restarts, no map)" % tag)
		# Victory: the Hero Card first.
		scene = await _level(orientation, true)
		sid = scene.get_instance_id()
		var reveal = null
		for i in 180:
			await process_frame
			reveal = scene.find_child("HeroCardReveal", true, false)
			if reveal != null:
				break
		_check(reveal != null, "%s: the first 3-star win shows the Hero Card" % tag)
		if reveal != null:
			await _key(KEY_ENTER)
			_check(bool(reveal.get("finished")), "%s: Enter skips the Hero Card animation" % tag)
			await _key(KEY_ENTER)
			await _frames(3)
			_check(scene.find_child("HeroCardReveal", true, false) == null, "%s: the second Enter continues past the Hero Card" % tag)
		_check(scene.find_child("VictoryContinue", true, false).focus_mode == Control.FOCUS_ALL, "%s: victory plates are focusable" % tag)
		await _key(KEY_ESCAPE)
		_check(await _changed_from(sid) == "LevelSelectMap", "%s: Esc on the victory screen goes to the world map" % tag)
	LevelLoader.deterministic = false
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)

func _fail(what: String) -> void:
	_failures.append(what)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
