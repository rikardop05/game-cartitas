extends SceneTree

# Level flow smoke (portrait-board slice 2): the Board Envelope reaches the generator at Level start
# and at every Endless Round; the in-Level orientation button warns, then restarts the Level on the
# new orientation's geometry; resizing the window mid-Level never regenerates the Board; a snapshot
# carries the generated geometry; the handheld orientation lock picks the fixed screen modes.

const THROWAWAY_SAVE := "user://smoke_level_flow_save.json"
const STEP_TIMEOUT_MS := 20000

var _failures: Array[String] = []
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE FAIL: Game autoload not available")
		quit(1)
		return
	_game.save_path = THROWAWAY_SAVE
	_remove_throwaway_save()
	await _scenario()
	_game.save_path = SaveManager.DEFAULT_PATH
	_remove_throwaway_save()
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)

func _scenario() -> void:
	LevelLoader.deterministic = true
	_game.endless_run = null
	_check_orientation_modes()

	# --- 1. Landscape Level: the envelope is the real board area; snapshot keeps the geometry ----
	_set_window(true)
	var land = await _open_level("8", null)
	if land == null:
		return
	var land_env: Vector2 = land.last_envelope
	_check(land_env.x > land_env.y, "landscape Level measures a landscape envelope (%s)" % land_env)
	_check(land_env.is_equal_approx(land.board_container.size),
		"the envelope is the live board area (%s vs %s)" % [land_env, land.board_container.size])
	var land_size: Vector2 = land.generated_board_size()
	var land_orientation = land.controller.generation_metrics.get("envelope_orientation")
	_check(land_size.x > 0.0 and land_size.y > 0.0, "the Level carries its generated board size (%s)" % land_size)
	var snap = land.controller.snapshot()
	_check(is_equal_approx(snap.board_width, land.controller.board_width)
		and is_equal_approx(snap.board_height, land.controller.board_height)
		and is_equal_approx(snap.card_size, land.controller.card_size),
		"snapshot carries the generated geometry")
	_check(not snap.generation_metrics.is_empty() and snap.card_size > 0.0, "snapshot carries the generation metrics")

	# --- 2. Resizing the window mid-Level rescales, never regenerates ----------------------------
	var before := _positions(land.controller)
	root.size = Vector2i(800, 450)
	await _settle(land)
	_check(current_scene == land, "a window resize keeps the same Level screen")
	_check(_positions(land.controller) == before, "a window resize keeps every card where it was generated")
	_check(land.generated_board_size() == land_size, "a window resize keeps the generated board size")
	root.size = Vector2i(640, 360)
	await _settle(land)

	# --- 3. The orientation button warns, then restarts on the portrait geometry -----------------
	land.call("_on_settings")
	var button := land.find_child("OrientationButton", true, false) as Button
	if button == null:
		_fail("the settings overlay has no OrientationButton")
		return
	button.pressed.emit()
	_check(current_scene == land and not land.get("_orientation_restarting"),
		"the first orientation tap only warns")
	_check(button.text == Localizer.t("orientation_restart_warning"),
		"the button shows the localized warning (%s)" % button.text)
	var warnings := Localizer.STRINGS["orientation_restart_warning"] as Dictionary
	_check(warnings.has("pt") and warnings.has("en"), "the warning exists in pt and en")
	button.pressed.emit()
	root.size = Vector2i(360, 640)
	var portrait = await _open_next(land)
	if portrait == null:
		return
	_check(_game.settings.get("orientation") == "portrait", "the orientation setting switched to portrait")
	var port_env: Vector2 = portrait.last_envelope
	# The portrait board window is not necessarily taller than wide (it depends on the layout), so the
	# check is that the envelope is the NEW layout's live board area, not the landscape one.
	_check(portrait.get_viewport_rect().size.y > portrait.get_viewport_rect().size.x, "the restarted Level runs in a portrait viewport")
	_check(not port_env.is_equal_approx(land_env), "the restarted Level measures the new envelope (%s, was %s)" % [port_env, land_env])
	_check(port_env.is_equal_approx(portrait.board_container.size), "the portrait envelope is the live board area")
	_check(portrait.controller.board_width > 0.0, "the restarted Level has generated geometry (%s x %s)" % [
		portrait.controller.board_width, portrait.controller.board_height])
	_check(portrait.controller.level_id == "8", "the same Level restarted")
	var port_orientation = portrait.controller.generation_metrics.get("envelope_orientation")
	_check(land_orientation != port_orientation,
		"the generator received the orientation hint (%s vs %s)" % [land_orientation, port_orientation])

	# --- 4. Endless: every Round measures the current envelope -----------------------------------
	_game.start_endless()
	var round_one = await _open_next(portrait)
	if round_one == null:
		return
	_check(round_one.last_envelope.is_equal_approx(port_env),
		"Endless round 1 uses the portrait envelope (%s)" % round_one.last_envelope)
	_check(round_one.last_envelope.is_equal_approx(round_one.board_container.size),
		"Endless round 1 envelope is the live board area")
	round_one.controller.status = GameController.Status.WON
	if not await _wait_until(func(): return round_one.find_child("VictoryContinue", true, false) != null):
		_fail("Endless round 1 has no continue button")
		return
	_set_window(true)
	(round_one.find_child("VictoryContinue", true, false) as Button).pressed.emit()
	var round_two = await _open_next(round_one)
	if round_two == null:
		return
	_check(round_two.last_envelope.is_equal_approx(land_env),
		"Endless round 2 re-measures the envelope after the window changed (%s)" % round_two.last_envelope)
	# Restarting an Endless Round by the orientation button drops that Round's points only.
	var run: EndlessRun = round_two.get("_endless")
	run.score = 250
	run.round_start_score = 100
	round_two.call("_on_settings")
	var round_button := round_two.find_child("OrientationButton", true, false) as Button
	if round_button == null:
		_fail("Endless settings has no OrientationButton")
		return
	round_button.pressed.emit()
	round_button.pressed.emit()
	root.size = Vector2i(360, 640)
	var round_again = await _open_next(round_two)
	if round_again == null:
		return
	_check(run.score == 100, "an orientation restart returns the Endless score to the Round start (%d)" % run.score)
	_check(round_again.get("_endless") == run and run.current_round == 2 and run.rounds_cleared == 1,
		"the run and earlier Rounds stay after the restart")
	_game.endless_run = null

func _check_orientation_modes() -> void:
	_check(_game.screen_orientation_mode(false, true) == DisplayServer.SCREEN_PORTRAIT, "locked portrait is a fixed portrait")
	_check(_game.screen_orientation_mode(true, true) == DisplayServer.SCREEN_LANDSCAPE, "locked landscape is a fixed landscape")
	_check(_game.screen_orientation_mode(false, false) == DisplayServer.SCREEN_SENSOR_PORTRAIT, "unlocked portrait follows the sensor")
	_check(_game.screen_orientation_mode(true, false) == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "unlocked landscape follows the sensor")

# --- helpers ----------------------------------------------------------------------------------

func _set_window(landscape: bool) -> void:
	_game.settings["orientation"] = "landscape" if landscape else "portrait"
	_game.apply_orientation()
	root.size = Vector2i(640, 360) if landscape else Vector2i(360, 640)

func _positions(controller) -> Dictionary:
	var out := {}
	for card in controller.board.cards:
		out[card.id] = [card.position, card.layer]
	return out

func _settle(scene) -> void:
	for i in 6:
		await process_frame
	await _wait_until(func(): return not scene.is_dealing())

func _open_level(level_id: String, previous):
	_game.start_level(level_id)
	var scene = await _open_next(previous)
	if scene != null:
		await _wait_until(func(): return not scene.is_dealing())
	return scene

func _open_next(previous):
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var scene = current_scene
		if scene == null or scene == previous or scene.name != "LevelScreen":
			continue
		if scene.get("controller") == null:
			continue
		return scene
	_fail("the level scene did not load")
	return null

func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS " + message)
		return
	_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
	print("FAIL " + message)

func _wait_until(condition: Callable) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		if condition.call():
			return true
		await process_frame
	return false

func _remove_throwaway_save() -> void:
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
