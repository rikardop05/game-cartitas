extends SceneTree

# W4.4 combo smoke on the real Level screen, both orientations:
# - a single trio shows no popup; from x2 one "COMBO xN" plate shows, inside the screen, at the
#   sizes the spec asks (~120 px landscape, ~110 px portrait), and a new one replaces the old;
# - the label caps at x5 while the tracker keeps the real sequence (8 -> best_level 8);
# - the shake follows the tracker's level; the tracker is the one on the screen (_combo);
# - the combo window is the game clock: with the game paused it does not expire;
# - Endless: points come out multiplied by the combo (x3 trio = 3x a single one);
# - the stars rule is untouched (calculate_stars depends on time only).

var _failures: Array[String] = []
var _game

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _level(orientation: String, endless := false):
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	root.size = Vector2i(360, 640) if orientation == "portrait" else Vector2i(640, 360)
	await _frames(10)
	_game.progress = ProgressManager.new()
	_game.progress.tutorial_done = true
	_game.endless_run = EndlessRun.new() if endless else null
	_game.current_level_id = "1"
	var old := current_scene
	var old_id := old.get_instance_id() if old != null else 0
	change_scene_to_file("res://scenes/level.tscn")
	for i in 900:
		await process_frame
		var cs = current_scene
		if cs != null and cs.get_instance_id() != old_id and cs.name == "LevelScreen" and cs.get("controller") != null and cs.get("deal_complete"):
			await _frames(5)
			return cs
	_fail("no LevelScreen")
	return null

func _popups(scene) -> Array:
	var found: Array = []
	for child in scene.get_children():
		if child.name.begins_with("ComboPopup") and not child.is_queued_for_deletion():
			found.append(child)
	return found

func _group(scene, level: int):
	var group = scene.get_script().MatchGroup.new()
	group.combo_level = level
	group.rects = [Rect2(120, 250, 40, 56), Rect2(170, 250, 40, 56), Rect2(220, 250, 40, 56)]
	return group

func _run() -> void:
	_game = root.get_node("Game")
	_game.save_path = "user://smoke_combo_save.json"
	var saved_settings: Dictionary = _game.settings.duplicate()

	for orientation in ["landscape", "portrait"]:
		var tag := "[%s] " % orientation
		var scene = await _level(orientation)
		if scene == null:
			break
		var view: Vector2 = scene.get_viewport_rect().size
		_check(scene.get("_combo") is ComboTracker, tag + "the screen holds a ComboTracker")

		scene._play_match(_group(scene, 1))
		await _frames(2)
		_check(_popups(scene).is_empty(), tag + "a single trio shows no popup")

		if scene.mascot != null:
			scene.mascot.say_text("probe", 5.0, "probe")
			await _frames(1)
		scene._play_match(_group(scene, 2))
		await _frames(2)
		if scene.mascot != null:
			_check(not scene.mascot.bubble_active(), tag + "the mascot bubble steps aside while the plate is up")
		var popups := _popups(scene)
		_check(popups.size() == 1, tag + "x2 shows one popup (%d)" % popups.size())
		if popups.size() == 1:
			var plate: Control = popups[0]
			var label := plate.get_child(0) as Label
			_check(label != null and label.text == Localizer.t("combo_popup") % 2, tag + "label reads COMBO x2")
			var expected_w := 120.0 if view.x >= view.y else 110.0
			_check(absf(plate.size.x - expected_w) < 0.5, tag + "plate width %.1f" % plate.size.x)
			var rect := plate.get_global_rect()
			_check(rect.position.x >= 0.0 and rect.end.x <= view.x, tag + "plate inside the screen horizontally")
			_check(rect.end.y <= view.y + 20.0 and rect.position.y >= -20.0, tag + "plate inside the screen vertically")
			_check(label.get_minimum_size().x <= label.size.x + 1.0, tag + "label fits its stone centre")

		scene._play_match(_group(scene, 4))
		await _frames(2)
		_check(_popups(scene).size() == 1, tag + "a new popup replaces the old one")
		scene._play_match(_group(scene, 8))
		await _frames(2)
		popups = _popups(scene)
		_check(popups.size() == 1, tag + "still one popup at x8")
		if popups.size() == 1:
			var cap_label := (popups[0] as Control).get_child(0) as Label
			_check(cap_label.text == Localizer.t("combo_popup") % 5, tag + "the label caps at x5 (%s)" % cap_label.text)
		_check(scene._shake.combo_level() == 8, tag + "the shake follows the tracker level")

		# Tracker on the screen: 8 quick trios in game time.
		var tracker: ComboTracker = scene._combo
		tracker.reset()
		var level := 0
		for i in 8:
			level = tracker.register_match(float(i))
		_check(level == 8 and tracker.best_level == 8 and tracker.multiplier() == 5, tag + "8 trios: level 8, x5")

		# Game clock: pausing freezes the window.
		var clock_before: float = scene._play_clock
		scene.controller.pause()
		await _frames(30)
		_check(is_equal_approx(float(scene._play_clock), clock_before), tag + "the play clock is frozen while paused")
		scene.controller.resume()

		# Stars depend on time only.
		var stars_a: int = scene.controller.calculate_stars(10.0)
		tracker.register_match(100.0)
		var stars_b: int = scene.controller.calculate_stars(10.0)
		_check(stars_a == stars_b, tag + "the combo does not touch the stars")

	# Endless: multiplied points, one score number.
	var endless_scene = await _level("portrait", true)
	if endless_scene != null:
		var run: EndlessRun = _game.endless_run
		var before := run.score
		endless_scene._record_endless_match(3, 1)
		var single := run.score - before
		before = run.score
		endless_scene._record_endless_match(3, 3)
		var tripled := run.score - before
		_check(single > 0 and tripled == single * 3, "Endless: a x3 trio is worth 3x a single one (%d vs %d)" % [tripled, single])
		before = run.score
		endless_scene._record_endless_match(3, 9)
		_check(run.score - before == single * 5, "Endless: the multiplier caps at x5")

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

func _fail(what: String) -> void:
	_failures.append(what)
