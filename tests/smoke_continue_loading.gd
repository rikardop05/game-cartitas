extends SceneTree

# C1: "Continue" on the victory panel of a normal Level goes through the loading screen
# (Game.start_level without with_loading=false), which pre-warms and mounts the next Level with
# the initial deal already running. The next Level's clock still opens at zero.

const THROWAWAY_SAVE := "user://smoke_continue_loading_save.json"
const STEP_TIMEOUT_MS := 30000
const TEST_MINIMUM_SECONDS := 0.35
const LOADING_SCENE := "LoadingScreen"

var _failures: Array[String] = []
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	LoadingScreen._test_minimum_seconds = TEST_MINIMUM_SECONDS
	_game = root.get_node_or_null("Game")
	if _game == null:
		_fail("Game autoload not available")
		_finish()
		return
	_game.save_path = THROWAWAY_SAVE
	_remove_throwaway_save()
	_game.progress = ProgressManager.new()
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	root.size = Vector2i(640, 360)
	_game.sync_content_scale()
	await _continue_flow()
	_game.save_path = SaveManager.DEFAULT_PATH
	_remove_throwaway_save()
	_finish()

func _continue_flow() -> void:
	_game.start_level("1", false)
	var level_one = await _wait_level(null)
	if level_one == null:
		_fail("Level 1 did not load")
		return
	level_one.controller.status = GameController.Status.WON
	if not await _wait_until(func(): return level_one.find_child("VictoryContinue", true, false) != null):
		_fail("Level 1 victory panel has no Continue button")
		return
	var cont := level_one.find_child("VictoryContinue", true, false) as Button
	cont.pressed.emit()
	_check(_game.pending_loading_scene == "res://scenes/level.tscn",
		"Continue queues scenes/level.tscn as the loading target (%s)" % str(_game.pending_loading_scene))
	_check(bool(_game.pending_loading_is_level),
		"Continue marks the loading target as a Level")
	var loading = await _wait_scene(LOADING_SCENE, level_one)
	if loading == null:
		_fail("Continue did not show the loading screen")
		return
	_check(current_scene == loading, "the loading screen is the current scene after Continue")
	var level_two = await _wait_level(loading)
	if level_two == null:
		_fail("the loading screen did not open Level 2")
		return
	_check(_game.last_loading_total_seconds >= TEST_MINIMUM_SECONDS - 0.05,
		"the Continue loading stays visible for at least the test minimum")
	_check(level_two.controller.level_id == "2",
		"Continue opened the next Level (%s)" % str(level_two.controller.level_id))
	var built := await _wait_until(func():
		return level_two.controller != null and (level_two.deal_started or level_two.deal_complete))
	_check(built, "the next Level is built with the deal started under the loading screen")
	if not built:
		return
	_check(level_two.deal_started, "the next Level deal started")
	_check(level_two.is_dealing(), "the initial card deal is running on the first visible frame")
	_check(level_two.find_child("Hud", true, false) != null, "the next Level HUD exists on its first visible frame")
	_check(not level_two.controller.timer.is_running(), "the next Level clock stays stopped during the deal")
	_check(level_two.controller.timer.elapsed_seconds() == 0.0, "the next Level clock is zero during the deal")

func _wait_scene(scene_name: String, previous: Node):
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var scene := current_scene
		if scene != null and scene != previous and scene.name == scene_name:
			return scene
	return null

func _wait_level(previous: Node):
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var scene := current_scene
		if scene == null or scene == previous or scene.name != "LevelScreen":
			continue
		if scene.get("controller") == null:
			continue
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
