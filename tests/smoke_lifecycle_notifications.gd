extends SceneTree

# Regression for the Android logcat error "Can't use get_node() with absolute paths from outside
# the active scene tree" (get_node_or_null("/root/Audio") on a node that is not in the tree).
# Drives menu -> Continue/Level (through the loading screen and its pre-warmed scenes) while the
# app focus/pause notifications and a rotation arrive on every frame, and fails when the engine
# logs that error. Output is scanned by the harness, so every scene transition here is real.

const THROWAWAY_SAVE := "user://smoke_lifecycle_save.json"
const NOTIFICATIONS := [
	Node.NOTIFICATION_APPLICATION_FOCUS_OUT,
	Node.NOTIFICATION_APPLICATION_PAUSED,
	Node.NOTIFICATION_APPLICATION_RESUMED,
	Node.NOTIFICATION_APPLICATION_FOCUS_IN,
]

var _failures: Array[String] = []
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_check_no_absolute_lookups_in_scenes()
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE LIFECYCLE FAIL: Game autoload not available")
		quit(1)
		return
	_game.save_path = THROWAWAY_SAVE
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.handheld_override = 1
	_game.settings["orientation"] = "portrait"
	root.size = Vector2i(1080, 2400)
	_game.apply_orientation()

	# Menu first, then into a level through the loading screen with notifications every frame.
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(20)
	_game.start_level("1")
	var level = await _wait_level(null, true)
	if level == null:
		_fail("the level did not load")
	else:
		await _frames(30)
		# Rotation in the middle of the level (window flips, size_changed fires).
		root.size = Vector2i(2400, 1080)
		await _frames(10, true)
		root.size = Vector2i(1080, 2400)
		await _frames(10, true)
		# Back to the menu and into another level, notifications still arriving.
		_game.go_to_menu()
		await _frames(20, true)
		_game.start_level("2")
		level = await _wait_level(level, true)
		if level == null:
			_fail("the second level did not load")
		await _frames(20, true)
	_game.handheld_override = -1
	_game.save_path = SaveManager.DEFAULT_PATH
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _failures.is_empty():
		print("SMOKE LIFECYCLE OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE LIFECYCLE FAIL: " + failure)
	quit(1)

# Scene scripts can run while detached (pre-warmed scene, code resuming after an await, a node
# between remove_child and add_child), where an absolute get_node("/root/...") logs the Android
# error. They must use the autoload globals (Audio, Game, DeviceTiltService) instead. This
# deterministic scan is the guard; the run below exercises the real flow.
func _check_no_absolute_lookups_in_scenes() -> void:
	var dir := DirAccess.open("res://scripts/ui")
	if dir == null:
		_fail("cannot open res://scripts/ui")
		return
	for file_name in dir.get_files():
		# loading_screen.gd cannot name the autoload (tests load it before the autoloads exist); its
		# one lookup is guarded by is_inside_tree().
		if not file_name.ends_with(".gd") or file_name == "loading_screen.gd":
			continue
		var text := FileAccess.get_file_as_string("res://scripts/ui/" + file_name)
		if text.contains("get_node_or_null(\"/root/") or text.contains("get_node(\"/root/"):
			_fail("%s looks up an autoload by absolute path; use its global name" % file_name)

# Sends the app lifecycle notifications to every node in the tree, like the engine does.
func _lifecycle_tick(index: int) -> void:
	root.propagate_notification(NOTIFICATIONS[index % NOTIFICATIONS.size()])

func _frames(count: int, notify := false) -> void:
	for i in count:
		if notify:
			_lifecycle_tick(i)
		await process_frame

func _wait_level(previous, notify: bool):
	for i in 1500:
		if notify:
			_lifecycle_tick(i)
		await process_frame
		var scene = current_scene
		if scene != null and scene != previous and scene.name == "LevelScreen" and scene.get("controller") != null \
				and not bool(scene.get("prewarm_only")) and bool(scene.get("deal_complete")):
			return scene
	return null

func _fail(message: String) -> void:
	_failures.append(message)
