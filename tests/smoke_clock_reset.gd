extends SceneTree

# Regression: the level clock must open at 00:00 on every fresh level — next level, retry after a
# defeat, back to the menu and into a level again — in BOTH orientations, and through the real
# loading flow. A clock that is merely re-read after a while (a long-played level, then the next)
# must not carry its time over, and the HUD text must show 00:00. A mid-level rebuild (window
# resize / rotation settling) must NOT zero it.

const THROWAWAY_SAVE := "user://smoke_clock_reset_save.json"
const STEP_TIMEOUT_MS := 20000
const PLAYED_SECONDS := 125.0
const START_EPSILON := 0.25

var _failures: Array[String] = []
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE CLOCK FAIL: Game autoload not available")
		quit(1)
		return
	_game.save_path = THROWAWAY_SAVE
	LevelLoader.deterministic = true
	for orientation in ["portrait", "landscape"]:
		await _scenario(orientation)
	_game.save_path = SaveManager.DEFAULT_PATH
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _failures.is_empty():
		print("SMOKE CLOCK OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE CLOCK FAIL: " + failure)
	quit(1)

func _scenario(orientation: String) -> void:
	var tag := orientation
	_game.endless_run = null
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	root.size = Vector2i(360, 640) if orientation == "portrait" else Vector2i(640, 360)
	_game.sync_content_scale()

	# 1. A level played for a while, then the next one from the victory panel.
	_game.start_level("1")
	var level_one = await _next_scene(null)
	if level_one == null:
		return
	await _playable(level_one)
	_play_for_a_while(level_one)
	_check(level_one.controller.timer.elapsed_seconds() >= PLAYED_SECONDS, "%s: the played clock advanced" % tag)

	# A rebuild in the middle of the level (resize / rotation settling) keeps the time.
	var before: float = level_one.controller.timer.elapsed_seconds()
	level_one.call("_rebuild_for_settings")
	for i in 4:
		await process_frame
	_check(level_one.controller.timer.elapsed_seconds() >= before,
		"%s: a mid-level rebuild does not zero the clock (%.2f -> %.2f)" % [tag, before, level_one.controller.timer.elapsed_seconds()])

	level_one.controller.status = GameController.Status.WON
	var continue_button: Button = null
	for i in 600:
		await process_frame
		continue_button = level_one.find_child("VictoryContinue", true, false) as Button
		if continue_button != null:
			break
	if continue_button == null:
		_fail("%s: no VictoryContinue button" % tag)
		return
	continue_button.pressed.emit()
	var level_two = await _next_scene(level_one)
	if level_two == null:
		return
	await _check_fresh(level_two, "%s: the next level" % tag)

	# 2. Retry after a defeat.
	_play_for_a_while(level_two)
	_game.restart_level()
	var retried = await _next_scene(level_two)
	if retried == null:
		return
	await _check_fresh(retried, "%s: a retry" % tag)

	# 3. Back to the menu, then into a level again (the loading screen pre-warms it).
	_play_for_a_while(retried)
	_game.go_to_menu()
	for i in 20:
		await process_frame
	_game.start_level("1")
	var again = await _next_scene(retried)
	if again == null:
		return
	await _check_fresh(again, "%s: menu and back into a level" % tag)

func _play_for_a_while(scene) -> void:
	scene.controller.timer.set_elapsed_seconds(PLAYED_SECONDS)
	scene.controller.timer.resume()

func _check_fresh(scene, context: String) -> void:
	var over := false
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		if not scene.is_dealing() and scene.deal_complete:
			over = true
			break
		await process_frame
	if not over:
		_fail("%s: the deal never finished" % context)
		return
	for i in 3:
		await process_frame
	var clock: float = scene.controller.timer.elapsed_seconds()
	_check(clock <= START_EPSILON, "%s opens at zero (%.2f s)" % [context, clock])
	var label: Label = scene.get("timer_label")
	var shown := label.text if label != null else "<no label>"
	var expected: String = scene.call("_format_time", scene.controller.time_limit if scene.controller.time_limit > 0.0 else 0.0)
	_check(shown == expected, "%s shows %s on the HUD (got %s)" % [context, expected, shown])

func _playable(scene) -> void:
	for i in 1200:
		if not scene.is_dealing() and scene.deal_complete:
			break
		await process_frame
	for i in 3:
		await process_frame

func _next_scene(previous):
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
	print("FAIL " + message)
	_failures.append(message)
