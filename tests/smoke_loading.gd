extends SceneTree

const THROWAWAY_SAVE := "user://smoke_loading_save.json"
const STEP_TIMEOUT_MS := 30000
const LOADING_SCENE := "LoadingScreen"
const TEST_MINIMUM_SECONDS := 0.35
const LOADING_BACKGROUNDS := [
	"res://assets/ui/loading/loading_bg_tavern.png",
	"res://assets/ui/loading/loading_bg_council.png",
]

var _failures: Array[String] = []
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	LoadingScreen._test_minimum_seconds = TEST_MINIMUM_SECONDS
	_check(LoadingScreen.MINIMUM_SECONDS == 4.0,
		"the release loading minimum is four seconds")
	_game = root.get_node_or_null("Game")
	if _game == null:
		_fail("Game autoload not available")
		_finish()
		return
	_game.save_path = THROWAWAY_SAVE
	_remove_throwaway_save()
	_game.progress = ProgressManager.new()
	_game.endless_run = null
	_game.pending_loading_scene = "res://scenes/main.tscn"
	_game.pending_loading_is_level = false
	await _startup_to_menu()
	if _failures.is_empty():
		await _menu_to_level()
	_game.save_path = SaveManager.DEFAULT_PATH
	_remove_throwaway_save()
	_finish()

func _startup_to_menu() -> void:
	change_scene_to_file("res://scenes/loading.tscn")
	var loading = await _wait_scene(LOADING_SCENE, null)
	if loading == null:
		_fail("startup did not show the loading screen")
		return
	_check_loading_visuals(loading, "startup")
	var initial_frame := int(loading.frog_frame_index)
	await create_timer(0.24).timeout
	_check(current_scene == loading and int(loading.frog_frame_index) != initial_frame,
		"frog animation advances while the startup screen is visible")
	var menu = await _wait_scene("MainMenu", loading)
	_check(menu != null, "startup loading opens the main menu")
	_check(_game.last_loading_total_seconds >= TEST_MINIMUM_SECONDS - 0.05,
		"startup loading stays visible for at least the test minimum")
	_check_no_loader_nodes("after startup")

func _menu_to_level() -> void:
	_game.start_level("1")
	var loading = await _wait_scene(LOADING_SCENE, null)
	if loading == null:
		_fail("starting a level did not show the loading screen")
		return
	_check_loading_visuals(loading, "level entry")
	var initial_frame := int(loading.frog_frame_index)
	await create_timer(0.24).timeout
	_check(current_scene == loading and int(loading.frog_frame_index) != initial_frame,
		"frog animation advances while level assets are prepared")
	var level = await _wait_scene("LevelScreen", loading)
	if level == null:
		_fail("loading did not open the level")
		return
	_check(_game.last_loading_total_seconds >= TEST_MINIMUM_SECONDS - 0.05,
		"level-entry loading stays visible for at least the test minimum")
	var built := await _wait_until(func():
		return level.controller != null and (level.deal_started or level.deal_complete))
	_check(built, "level construction and deal start finish under the loading screen")
	if not built:
		return
	_check(level.find_child("Hud", true, false) != null, "level HUD exists on its first visible frame")
	_check(level.is_dealing(), "the initial card deal is running on the first visible frame")
	_check(not level.controller.timer.is_running(), "level clock stays stopped during the deal")
	_check(level.controller.timer.elapsed_seconds() == 0.0, "level clock is zero during the deal")
	_check_no_loader_nodes("after level entry")
	var ended := await _wait_until(func(): return not level.is_dealing())
	_check(ended, "initial deal finishes")
	if ended:
		_check(level.controller.timer.elapsed_seconds() <= 0.05,
			"level clock starts at 00:00 on the first playable frame")

func _check_loading_visuals(loading: Node, context: String) -> void:
	_check(LOADING_BACKGROUNDS.has(str(loading.chosen_background_path)),
		"%s selects one of the two loading paintings" % context)
	var background := loading.find_child("LoadingBackground", true, false) as TextureRect
	_check(background != null and background.texture != null,
		"%s background texture is loaded" % context)
	_check(int(loading._frame_textures.size()) == 8,
		"%s detects and aligns all eight alpha-bounded frog frames" % context)
	_check(loading.frog_frame_size.x > 0 and loading.frog_frame_size.y > 0,
		"%s creates a shared frog frame canvas" % context)
	var frog := loading.find_child("LoadingFrog", true, false) as TextureRect
	var shadow := loading.find_child("LoadingFrogShadow", true, false) as TextureRect
	_check(frog != null and shadow != null and shadow.material is ShaderMaterial,
		"%s draws a softened frog drop shadow" % context)
	_check(frog != null and shadow != null and frog.texture == shadow.texture,
		"%s shadow follows the current frog frame" % context)

func _check_no_loader_nodes(context: String) -> void:
	var leftovers := root.find_children("LoadingScreen", "Node", true, false)
	_check(leftovers.is_empty(), "no loading-screen nodes remain %s" % context)

func _wait_scene(scene_name: String, previous: Node):
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var scene := current_scene
		if scene != null and scene != previous and scene.name == scene_name:
			return scene
	_fail("timed out waiting for %s" % scene_name)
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
	var absolute := ProjectSettings.globalize_path(THROWAWAY_SAVE)
	if FileAccess.file_exists(absolute):
		DirAccess.remove_absolute(absolute)

func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	quit(1)
