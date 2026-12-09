extends SceneTree

# W1.1-W1.3 pause smoke, with real input (Input.parse_input_event) and real notifications:
# - the HUD Pause button (in the gear's slot) opens the pause; the clock stops; the music ducks;
#   Continue / a tap on the shade / Esc close it and the clock runs again;
# - Esc opens it with the focus on Continue, arrows move between rows;
# - Restart and Quit ask for a second tap (the row text changes, then reverts after 3 s);
#   Quit confirmed goes to the world map, Restart confirmed reloads the Level;
# - Options open the settings on top; closing them returns to the pause (clock still stopped);
# - Android back (WM_GO_BACK_REQUEST) opens / closes the pause and never quits;
# - focus out opens the pause, focus in keeps it; focus out during the deal opens it after the deal;
# - tutorial hook: Restart becomes "Skip tutorial", Skip/Quit call skip_action(false/true) once;
# - Endless: Quit confirmed records the run; a result screen answers back with its Quit plate;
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

func _click(c: Control) -> void:
	var at := root.get_screen_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))
	await _click_at(at)

func _click_at(at: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(e)
		await process_frame

func _settle_current() -> void:
	for i in 900:
		var cs := current_scene
		if cs == null or cs.name != "LevelScreen" or bool(cs.get("deal_complete")):
			break
		await process_frame
	await _frames(20)

# Opens a fresh Level (or an Endless run); waits for the deal unless `wait_deal` is false.
func _level(orientation: String, endless := false, wait_deal := true):
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	root.size = Vector2i(360, 640) if orientation == "portrait" else Vector2i(640, 360)
	await _settle_current()
	_game.progress = ProgressManager.new()
	_game.endless_run = EndlessRun.new() if endless else null
	_game.current_level_id = "1"
	var old := current_scene
	var old_id := old.get_instance_id() if old != null else 0
	change_scene_to_file("res://scenes/level.tscn")
	for i in 900:
		await process_frame
		var cs = current_scene
		if cs != null and cs.get_instance_id() != old_id and cs.name == "LevelScreen" and cs.get("controller") != null:
			if not wait_deal or cs.get("deal_complete"):
				if wait_deal:
					await _frames(5)
				return cs
	_fail("no LevelScreen")
	return null

func _overlay(scene) -> Control:
	return scene.get_node_or_null("PauseOverlay") as Control

func _row(scene, row_name: String) -> Button:
	var o := _overlay(scene)
	return o.find_child(row_name, true, false) as Button if o != null else null

func _paused(scene) -> bool:
	return scene.controller.status == GameController.Status.PAUSED

func _changed_from(old_id: int, frames := 90) -> String:
	for i in frames:
		var cs := current_scene
		if cs != null and is_instance_valid(cs) and cs.get_instance_id() != old_id and cs.is_node_ready():
			return String(cs.name)
		await process_frame
	return ""

func _run() -> void:
	_game = root.get_node("Game")
	_game.save_path = "user://smoke_pause_save.json"
	var saved_settings: Dictionary = _game.settings.duplicate()
	Input.emulate_mouse_from_touch = true
	var audio = root.get_node_or_null("Audio")

	for orientation in ["landscape", "portrait"]:
		var tag := "[%s] " % orientation
		var scene = await _level(orientation)
		if scene == null:
			break
		var pause_button := scene.find_child("PauseButton", true, false) as Button
		_check(pause_button != null, tag + "the HUD has the Pause button")
		_check(scene.find_child("SettingsButton", true, false) == null, tag + "the gear is gone from the HUD (Options live in the pause)")
		_check(scene.find_child("BackButton", true, false) != null, tag + "the back arrow is still there")
		var icon := pause_button.get_node_or_null("Icon") as TextureRect if pause_button != null else null
		_check(icon != null and icon.texture != null, tag + "the Pause button shows its art")
		# --- Pause button: clock stops, music ducks; Continue resumes.
		await _click(pause_button)
		await _frames(2)
		_check(_overlay(scene) != null and _overlay(scene).visible, tag + "the Pause button opens the pause")
		_check(_paused(scene), tag + "the pause stops the clock")
		var pause_art := _overlay(scene).find_child("TitleArt", true, false)
		_check(pause_art != null and str(pause_art.get_meta("source_path", "")).ends_with("pause_header.png"),
			tag + "the pause title uses the gearless pause_header plate")
		if audio != null:
			_check(is_equal_approx(float(audio.call("music_duck_db")), -8.0), tag + "the music ducks -8 dB under the pause")
		var t0: float = scene.controller.timer.elapsed_seconds()
		await create_timer(0.4).timeout
		_check(absf(scene.controller.timer.elapsed_seconds() - t0) < 0.02, tag + "the clock does not run while paused")
		await _click(_row(scene, "PauseResumeButton"))
		await _frames(2)
		_check(_overlay(scene) == null, tag + "Continue closes the pause")
		_check(scene.controller.status == GameController.Status.PLAYING, tag + "Continue resumes the clock")
		if audio != null:
			_check(is_equal_approx(float(audio.call("music_duck_db")), 0.0), tag + "Continue lifts the duck")
		# --- Back arrow opens the pause too (it no longer leaves the Level).
		var level_id: int = scene.get_instance_id()
		await _click(scene.find_child("BackButton", true, false) as Control)
		await _frames(3)
		_check(current_scene.get_instance_id() == level_id and _overlay(scene) != null, tag + "the back arrow opens the pause instead of leaving")
		# Tap on the shade = Continue (a corner, away from the panel).
		await _click_at(root.get_screen_transform() * Vector2(6, 6))
		await _frames(2)
		_check(_overlay(scene) == null and not _paused(scene), tag + "a tap on the shade continues")
		# --- Esc: opens with the focus on Continue; Down moves; Esc closes.
		await _key(KEY_ESCAPE)
		await _frames(2)
		_check(_overlay(scene) != null, tag + "Esc opens the pause")
		_check(root.gui_get_focus_owner() == _row(scene, "PauseResumeButton"), tag + "Esc opens with the focus on Continue")
		await _key(KEY_DOWN)
		_check(root.gui_get_focus_owner() == _row(scene, "PauseRestartButton"), tag + "Down moves to Restart")
		await _key(KEY_ESCAPE)
		await _frames(2)
		_check(_overlay(scene) == null and not _paused(scene), tag + "Esc closes the pause (Continue)")
		# --- Restart asks for a second tap; the text reverts after 3 s.
		await _key(KEY_ESCAPE)
		await _frames(2)
		var restart := _row(scene, "PauseRestartButton")
		await _click(restart)
		await _frames(2)
		_check(restart.text == Localizer.t("restart_confirm"), tag + "the first tap on Restart asks to tap again (%s)" % restart.text)
		_check(current_scene.get_instance_id() == level_id, tag + "one tap on Restart does not restart")
		await create_timer(3.3).timeout
		_check(restart.text == Localizer.t("restart"), tag + "the confirmation reverts after 3 s")
		# Arm Quit, then move to another row: the confirmation drops.
		var leave := _row(scene, "PauseLeaveButton")
		await _click(leave)
		_check(leave.text == Localizer.t("leave_confirm"), tag + "the first tap on Quit asks to tap again")
		_row(scene, "PauseOptionsButton").grab_focus()
		await _frames(1)
		_check(leave.text == Localizer.t("leave_level"), tag + "focusing another row drops the confirmation")
		# --- Options on top; closing them goes back to the pause, clock still stopped.
		await _click(_row(scene, "PauseOptionsButton"))
		await _frames(3)
		_check(scene.get_node_or_null("SettingsOverlay") != null, tag + "Options open the settings")
		_check(not _overlay(scene).visible, tag + "the pause hides under the settings")
		await _key(KEY_ESCAPE)
		await _frames(3)
		_check(scene.get_node_or_null("SettingsOverlay") == null, tag + "Esc closes the settings")
		_check(_overlay(scene) != null and _overlay(scene).visible, tag + "closing Options comes back to the pause")
		_check(_paused(scene), tag + "the clock stays stopped after Options")
		# --- Android back: closes, opens, never quits.
		scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(2)
		_check(_overlay(scene) == null and not _paused(scene), tag + "back with the pause open = Continue")
		scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(2)
		_check(_overlay(scene) != null and _paused(scene), tag + "back while playing opens the pause")
		scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(2)
		# --- Auto-pause: focus out opens, focus in keeps it.
		# propagate_notification is the OS path: the node is "busy" then, and add_child() fails inside
		# the handler (Note9 crash) unless the overlay is built deferred.
		scene.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		await _frames(2)
		_check(_overlay(scene) != null and _paused(scene), tag + "losing the focus opens the pause")
		scene.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await _frames(2)
		_check(_overlay(scene) != null and _paused(scene), tag + "regaining the focus keeps the pause")
		# Note9: the overlay that was not on screen after Home -> back is rebuilt on the way back.
		scene.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		var gone := _overlay(scene)
		gone.name = "PauseOverlayGone"
		gone.queue_free()
		scene.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		await _frames(3)
		_check(_overlay(scene) != null and _paused(scene), tag + "coming back from the background shows the pause again")
		# --- Rebuild (language) keeps the pause.
		scene.call("_rebuild_for_settings")
		await _frames(4)
		_check(_overlay(scene) != null and _overlay(scene).visible and _paused(scene), tag + "a screen rebuild keeps the pause")
		# --- Quit, confirmed: the world map.
		leave = _row(scene, "PauseLeaveButton")
		await _click(leave)
		await _click(leave)
		var after := await _changed_from(level_id)
		_check(after == "LevelSelectMap", tag + "Quit confirmed goes to the world map (%s)" % after)
		if audio != null:
			_check(is_equal_approx(float(audio.call("music_duck_db")), 0.0), tag + "leaving lifts the duck")

	# --- Restart confirmed reloads the Level.
	var scene2 = await _level("landscape")
	if scene2 != null:
		var id2: int = scene2.get_instance_id()
		scene2.call("_on_back")
		await _frames(2)
		var restart2 := _row(scene2, "PauseRestartButton")
		await _click(restart2)
		await _click(restart2)
		var after2 := await _changed_from(id2)
		_check(after2 == "LevelScreen", "Restart confirmed reloads the Level (%s)" % after2)

	# --- Focus lost during the deal: the pause opens when the deal ends, with the clock at zero.
	var scene3 = await _level("landscape", false, false)
	if scene3 != null:
		_check(not bool(scene3.get("deal_complete")), "the deal is still running")
		scene3.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		await _frames(2)
		_check(_overlay(scene3) == null, "no pause on top of the deal")
		for i in 900:
			if bool(scene3.get("deal_complete")):
				break
			await process_frame
		await _frames(3)
		_check(_overlay(scene3) != null and _paused(scene3), "the pause asked for during the deal opens after it")
		_check(scene3.controller.timer.elapsed_seconds() < 0.05, "the deal time is not charged")

	# --- Tutorial hook.
	for exit_row in ["PauseRestartButton", "PauseLeaveButton"]:
		var scene4 = await _level("landscape")
		if scene4 == null:
			break
		var calls: Array = []
		scene4.call("set_pause_skip_action", func(exit_to_menu: bool): calls.append(exit_to_menu))
		scene4.call("_on_back")
		await _frames(2)
		var row := _row(scene4, exit_row)
		if exit_row == "PauseRestartButton":
			_check(row.text == Localizer.t("tut_skip"), "tutorial: Restart reads Skip tutorial (%s)" % row.text)
		await _click(row)
		await _click(row)
		_check(calls == [exit_row == "PauseLeaveButton"], "tutorial: %s calls skip_action once, no confirmation (%s)" % [exit_row, str(calls)])

	# --- Endless: Quit confirmed records the run.
	var scene5 = await _level("portrait", true)
	if scene5 != null:
		var run = scene5.get("_endless")
		run.score = 1234
		scene5.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		await _frames(2)
		_check(_game.progress.endless_best == 1234 and not run.is_over, "Endless: going to the background records the best, the run goes on")
		_check(_overlay(scene5) != null, "Endless: going to the background opens the pause")
		var id5: int = scene5.get_instance_id()
		var leave5 := _row(scene5, "PauseLeaveButton")
		await _click(leave5)
		await _click(leave5)
		await _changed_from(id5)
		_check(run.is_over, "Endless: Quit confirmed ends and records the run")

	# --- Result screen: back = its Quit plate (to the map).
	var scene6 = await _level("landscape")
	if scene6 != null:
		scene6.controller.status = GameController.Status.LOST
		for i in 300:
			await process_frame
			if scene6.find_child("DefeatOverlay", true, false) != null:
				break
		await _frames(5)
		var id6: int = scene6.get_instance_id()
		scene6.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		var after6 := await _changed_from(id6)
		_check(after6 == "LevelSelectMap", "result screen: back quits to the map (%s)" % after6)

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
