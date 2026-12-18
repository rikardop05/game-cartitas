extends SceneTree

# F6b UI smoke: first-time mechanic tutorials spoken by the hero after the initial deal, one per
# unseen mechanic in a per-Level queue, stored in progress.hints_seen so they never repeat.
# Uses in-memory Levels (tests/mechanic_tutorial_level.gd) and no files under levels/.

const THROWAWAY_SAVE := "user://smoke_mechanic_tutorials_save.json"
const STEP_TIMEOUT_MS := 30000
const MechanicTutorialLevel := preload("res://tests/mechanic_tutorial_level.gd")

var _failures: Array[String] = []
var _game: Node
var _level_script: GDScript

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		_fail("Game autoload not available")
		_finish()
		return
	_game.save_path = THROWAWAY_SAVE
	_remove_throwaway_save()
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.tutorial_active = false
	_game.settings["orientation"] = "landscape"
	_game.settings["mascot"] = true
	_game.apply_orientation()
	root.size = Vector2i(640, 360)
	_game.sync_content_scale()
	_game.set_locale("pt")
	_level_script = load("res://scripts/ui/level_screen.gd")
	if _level_script == null:
		_fail("could not load the Level screen script")
		_finish()
		return
	await _check_each_mechanic_once()
	await _check_queue_two_debuts()
	await _check_levels_1_to_15_have_none()
	_level_script.test_level_override = {}
	LevelLoader.deterministic = false
	_game.save_path = SaveManager.DEFAULT_PATH
	_remove_throwaway_save()
	_finish()

func _cases() -> Array:
	return [
		{"key": "tut_veil_buried", "mechanics": {"veil": {"buried": 0.4}}, "capacity": 7},
		{"key": "tut_veil_blind", "mechanics": {"veil": {"blind": 1}}, "capacity": 7},
		{"key": "tut_joker", "mechanics": {"joker": {"board": 1}}, "capacity": 7},
		{"key": "tut_lock_vine", "mechanics": {"locks": {"vine": 1}}, "capacity": 7},
		{"key": "tut_lock_stone", "mechanics": {"locks": {"stone": [{"count": 1, "trios": 2}]}}, "capacity": 7},
		{"key": "tut_order", "mechanics": {"orders": [{"type": "owl", "trios": 1, "within": 0}]}, "capacity": 7},
		{"key": "tut_gust", "mechanics": {"gust": {"every": 4, "veil": 2}}, "capacity": 7},
		{"key": "tut_invasion", "mechanics": {"invasion": {"every": 2}}, "capacity": 7},
		{"key": "tut_small_zone", "mechanics": {}, "capacity": 6},
	]

func _check_each_mechanic_once() -> void:
	for case in _cases():
		var key := str(case["key"])
		_game.progress = ProgressManager.new()
		var level := MechanicTutorialLevel.build(case["mechanics"], int(case["capacity"]))
		var scene = await _open_override(level, "27", key)
		if scene == null:
			continue
		var controller_before = scene.get("controller")
		if controller_before != null and not bool(scene.call("is_dealing")):
			pass
		# While the initial deal is still running the tutorial must not have started yet.
		if not bool(scene.call("is_dealing")):
			_check((scene.get("mechanic_tutorials_spoken") as Array).is_empty(),
				"%s: no tutorial before the initial deal ends" % key)
		var started := await _wait_until(func(): return (scene.get("mechanic_tutorials_spoken") as Array).size() >= 1)
		_check(started, "%s: first-time tutorial is spoken" % key)
		if not started:
			_clear_override(scene)
			continue
		_check(bool(scene.get("deal_complete")), "%s: tutorial starts after the initial deal" % key)
		_check(scene.get("mechanic_tutorials_spoken") == [key],
			"%s: only its own tutorial is spoken (%s)" % [key, str(scene.get("mechanic_tutorials_spoken"))])
		_check(str(scene.get("last_mechanic_tutorial")) == key, "%s: last tutorial key matches" % key)
		_check(_game.progress.hint_count(key) == 1, "%s: hints_seen records the tutorial once" % key)
		var bubble_shown := await _wait_until(func():
			var mascot = scene.get("mascot")
			return mascot != null and mascot.call("bubble_active") and _bubble_text(scene) == Localizer.t(key))
		_check(bubble_shown, "%s: the hero bubble shows the Localizer text" % key)
		if key == "tut_order":
			_check((scene.get("order_announcements") as Array).is_empty(),
				"tut_order: the order request does not overlap the tutorial")
		# A touch skips the current speech bubble and lets the queue finish.
		_tap_skip(scene)
		await _wait_until(func(): return not bool(scene.get("mechanic_tutorials_active")))
		_frames(2)
		if key == "tut_order":
			_check((scene.get("order_announcements") as Array).size() == 1,
				"tut_order: the order request is spoken after the order tutorial")
			_check(str(scene.get("last_order_speech")) == "1 trio de coruja",
				"tut_order: the order request text follows the tutorial (%s)" % str(scene.get("last_order_speech")))
		# Second entry into the same Level: hints_seen prevents any repeat.
		_clear_override(scene)
		scene = await _open_override(level, "27", key + " again")
		if scene != null:
			await _wait_until(func(): return not bool(scene.call("is_dealing")) and scene.find_child("IntroOverlay", true, false) == null)
			_frames(6)
			_check((scene.get("mechanic_tutorials_spoken") as Array).is_empty(),
				"%s: second entry does not repeat the tutorial" % key)
			_check((scene.get("mechanic_tutorials_pending") as Array).is_empty(),
				"%s: second entry has no pending tutorials" % key)
			_check(_game.progress.hint_count(key) == 1, "%s: hint count stays at 1" % key)
			_clear_override(scene)

func _check_queue_two_debuts() -> void:
	_game.progress = ProgressManager.new()
	var level := MechanicTutorialLevel.build({"veil": {"buried": 0.4}, "joker": {"board": 1}}, 7)
	var scene = await _open_override(level, "27", "two debuts")
	if scene == null:
		return
	var started := await _wait_until(func(): return (scene.get("mechanic_tutorials_spoken") as Array).size() >= 1)
	_check(started, "two debuts: first tutorial starts")
	if not started:
		_clear_override(scene)
		return
	_check(scene.get("mechanic_tutorials_spoken") == ["tut_veil_buried"],
		"two debuts: the first tutorial is veil buried (%s)" % str(scene.get("mechanic_tutorials_spoken")))
	_check(scene.get("mechanic_tutorials_pending") == ["tut_joker"],
		"two debuts: the second tutorial waits in the queue (%s)" % str(scene.get("mechanic_tutorials_pending")))
	await _wait_until(func(): return _bubble_text(scene) == Localizer.t("tut_veil_buried"))
	_check(_bubble_text(scene) == Localizer.t("tut_veil_buried"), "two debuts: first bubble shows its text")
	_tap_skip(scene)
	var second := await _wait_until(func(): return (scene.get("mechanic_tutorials_spoken") as Array).size() >= 2)
	_check(second, "two debuts: the queued second tutorial is spoken after the first")
	if second:
		_check(scene.get("mechanic_tutorials_spoken") == ["tut_veil_buried", "tut_joker"],
			"two debuts: both tutorials are spoken in order")
		await _wait_until(func(): return _bubble_text(scene) == Localizer.t("tut_joker"))
		_check(_bubble_text(scene) == Localizer.t("tut_joker"), "two debuts: second bubble shows its text")
		_check(_game.progress.hint_count("tut_veil_buried") == 1 and _game.progress.hint_count("tut_joker") == 1,
			"two debuts: both first-time hints are recorded")
		_tap_skip(scene)
		await _wait_until(func(): return not bool(scene.get("mechanic_tutorials_active")))
		_frames(2)
		_check((scene.get("mechanic_tutorials_pending") as Array).is_empty(), "two debuts: queue is empty at the end")
	_clear_override(scene)

func _check_levels_1_to_15_have_none() -> void:
	for level_number in range(1, 16):
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://levels/level_%d.json" % level_number))
		var mechanics: Dictionary = data.get("mechanics", {}) if data is Dictionary else {}
		var obj := LevelMechanics.from_dict(mechanics)
		_check(obj.is_empty() and int(data.get("clearing_capacity", 7)) >= 7,
			"Level %d has no new mechanic tutorial trigger" % level_number)
	_game.progress = ProgressManager.new()
	_level_script.test_level_override = {}
	_game.current_level_id = "1"
	var previous = current_scene
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level(previous)
	if scene == null:
		_fail("Level 1 did not load")
		return
	await _wait_until(func(): return not bool(scene.call("is_dealing")) and scene.find_child("IntroOverlay", true, false) == null)
	_frames(10)
	_check((scene.get("mechanic_tutorials_spoken") as Array).is_empty(),
		"Level 1 shows no new mechanic tutorial")
	_check(str(scene.get("last_mechanic_tutorial")) == "", "Level 1 has no last mechanic tutorial")
	_check(_game.progress.hints_seen.is_empty(), "Level 1 records no mechanic tutorial hint")

func _open_override(level: Dictionary, level_id: String, tag: String):
	_level_script.test_level_override = level
	_game.current_level_id = level_id
	var previous = current_scene
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level(previous)
	if scene == null:
		_fail("%s: LevelScreen did not load" % tag)
		return null
	return scene

func _clear_override(_scene) -> void:
	_level_script.test_level_override = {}

func _bubble_text(scene) -> String:
	var mascot = scene.get("mascot")
	if mascot == null or not is_instance_valid(mascot):
		return ""
	var bubble = mascot.get("_bubble")
	if bubble == null or not is_instance_valid(bubble):
		return ""
	return str(bubble.call("text"))

func _tap_skip(scene) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	scene.call("_input", press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	scene.call("_input", release)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_level(previous: Node):
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var scene := current_scene
		if scene != null and scene != previous and scene.name == "LevelScreen" and scene.get("controller") != null:
			return scene
	return null

func _wait_until(predicate: Callable) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		if predicate.call():
			return true
		await process_frame
	return false

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS " + message)
	else:
		_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
	printerr("SMOKE FAIL: " + message)

func _remove_throwaway_save() -> void:
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	quit(1)
