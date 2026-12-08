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
	# Consecutive loading screens rotate through the compositions of the current orientation,
	# never repeating the previous one; every composition keeps both pieces inside the screen.
	for shape in [Vector2i(640, 360), Vector2i(360, 640)]:
		root.size = shape
		await process_frame
		LoadingScreen._next_landscape = 0
		LoadingScreen._next_portrait = 0
		var count: int = LoadingScreen.LANDSCAPE_COMPOSITIONS.size() if shape.x > shape.y else LoadingScreen.PORTRAIT_COMPOSITIONS.size()
		var seen: Array[int] = []
		for i in count * 2:
			var probe := (load("res://scenes/loading.tscn") as PackedScene).instantiate() as LoadingScreen
			probe.preview_only = true
			root.add_child(probe)
			await process_frame
			await process_frame
			seen.append(probe.composition_index)
			_check_composition_layout(probe, "composition %d at %s" % [probe.composition_index, str(shape)])
			probe.queue_free()
			await process_frame
		var expected: Array[int] = []
		for i in count * 2:
			expected.append(i % count)
		_check(seen == expected, "loading screens rotate through the %d compositions at %s (%s)" % [count, str(shape), str(seen)])
	root.size = Vector2i(640, 360)
	LoadingScreen._next_landscape = 0
	LoadingScreen._next_portrait = 0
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
	var initial_frame := int(loading.frame_index)
	await create_timer(0.24).timeout
	_check(current_scene == loading and int(loading.frame_index) != initial_frame,
		"character animation advances while the startup screen is visible")
	var menu = await _wait_scene("MainMenu", loading)
	_check(menu != null, "startup loading opens the main menu")
	_check(_game.last_loading_total_seconds >= TEST_MINIMUM_SECONDS - 0.05,
		"startup loading stays visible for at least the test minimum")
	_check_no_loader_nodes("after startup")
	if menu != null:
		await _check_first_menu_parallax(menu)

# The menu the loading screen pre-warmed and re-parented (the FIRST menu of a session) must run
# with control pixel snapping off and its layers must move a little on every frame.
func _check_first_menu_parallax(menu) -> void:
	_check(not root.gui_snap_controls_to_pixels, "first menu after loading has control pixel snapping off")
	menu.set("_manual_pointer", true)  # _process keeps the goal we set instead of reading the mouse
	menu.set("_pointer", Vector2.ZERO)
	menu.set("_pointer_goal", Vector2(0.9, 0.5))
	var bg = menu.get("_bg_layer")
	var content = menu.get("_content")
	await process_frame  # the first frame places the layers on their base offsets
	var still := 0
	var biggest := 0.0
	var prev_bg: Vector2 = bg.position
	var prev_content: Vector2 = content.position
	for i in 30:
		await process_frame
		biggest = maxf(biggest, content.position.distance_to(prev_content))
		if i < 12 and bg.position.distance_to(prev_bg) < 0.0001:
			still += 1
		prev_bg = bg.position
		prev_content = content.position
	_check(still == 0, "first menu: the background layer moves on every frame while the pointer eases (%d still frames)" % still)
	# Headless frames can be long (the ease is delta based); a whole-pixel step would show as 1 px
	# jumps with still frames in between, which the check above already rules out.
	_check(biggest < 3.0, "first menu: no layer jump bigger than 3 design px per frame (%.2f)" % biggest)

func _menu_to_level() -> void:
	_game.start_level("1")
	var loading = await _wait_scene(LOADING_SCENE, null)
	if loading == null:
		_fail("starting a level did not show the loading screen")
		return
	_check_loading_visuals(loading, "level entry")
	var initial_frame := int(loading.frame_index)
	await create_timer(0.24).timeout
	_check(current_scene == loading and int(loading.frame_index) != initial_frame,
		"character animation advances while level assets are prepared")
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
	var background := loading.find_child("LoadingBackground", true, false) as Control
	if LoadingScreen.USE_PAINTED_BACKGROUND:
		_check(LOADING_BACKGROUNDS.has(str(loading.chosen_background_path)),
			"%s selects one of the two loading paintings" % context)
		_check(background is TextureRect and (background as TextureRect).texture != null,
			"%s background texture is loaded" % context)
	else:
		_check(background is ColorRect and (background as ColorRect).color == LoadingScreen.SOLID_BACKGROUND,
			"%s uses the flat dark background of the reference" % context)
	_check(int(loading._frame_textures.size()) == 6,
		"%s slices the six frames of the Loading.gif sheet" % context)
	_check(loading.frame_size.x > 0 and loading.frame_size.y > 0,
		"%s creates a shared frame canvas" % context)
	var character := loading.find_child("LoadingCharacter", true, false) as TextureRect
	var shadow := loading.find_child("LoadingCharacterShadow", true, false) as TextureRect
	_check(character != null and shadow != null and shadow.material is ShaderMaterial,
		"%s draws a softened character drop shadow" % context)
	_check(character != null and shadow != null and character.texture == shadow.texture,
		"%s shadow follows the current frame" % context)
	_check_composition_layout(loading, context)

# Corner compositions: lettering on the character's left sharing its bottom line. Centred ones:
# both centred, lettering right below. Both pieces always inside the screen.
func _check_composition_layout(loading: Node, context: String) -> void:
	var character := loading.find_child("LoadingCharacter", true, false) as TextureRect
	var text := loading.find_child("LoadingText", true, false) as Label
	var view: Rect2 = loading.get_viewport_rect()
	if text == null or text.text.is_empty() or character == null:
		_fail("%s has no character or lettering" % context)
		return
	_check(text.text == Localizer.t("loading_text") and text.label_settings != null and text.label_settings.font_size > 0,
		"%s letters 'Loading...' in the current language (%s)" % [context, Localizer.current])
	var screen := Rect2(Vector2.ZERO, view.size)
	_check(screen.encloses(Rect2(text.position, text.size)) and screen.encloses(Rect2(character.position, character.size)),
		"%s keeps the character and 'Loading...' inside the screen" % context)
	if bool(loading.composition["corner"]):
		_check(text.position.x + text.size.x <= character.position.x + 0.5
			and absf((text.position.y + text.size.y) - (character.position.y + character.size.y)) <= 3.0  # the character bobs by <= 0.6% of the short side
			and character.position.x + character.size.x > view.size.x * 0.85,
			"%s: character bottom-right, 'Loading...' on its left, same base line" % context)
	else:
		_check(absf(character.get_rect().get_center().x - view.size.x * 0.5) <= 1.0
			and absf(text.get_rect().get_center().x - view.size.x * 0.5) <= 1.0
			and text.position.y >= character.position.y + character.size.y - 0.5,
			"%s: character centred with 'Loading...' centred right below" % context)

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
