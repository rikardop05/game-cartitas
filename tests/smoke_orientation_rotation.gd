extends SceneTree

# Handheld orientation change with an ASYNCHRONOUS rotation (the Android behaviour: the window changes
# size a few frames AFTER DisplayServer.screen_set_orientation). Regression for two reports:
#  - menu: tapping the orientation button stretched the four menu buttons sideways, because the design
#    size flipped to landscape while the window was still portrait (expand stretch -> viewport 640x1400)
#    and the menu was rebuilt against that viewport;
#  - Level: the orientation switch reloaded the scene at once, so the Level was generated and laid out
#    for the OLD viewport (wrong envelope/layout for the final orientation).
# The rotation is simulated by resizing the root window ROTATE_DELAY_FRAMES frames after the request.

const THROWAWAY_SAVE := "user://smoke_orientation_rotation_save.json"
const PORTRAIT_WINDOW := Vector2i(1080, 2400)
const LANDSCAPE_WINDOW := Vector2i(2400, 1080)
const ROTATE_DELAY_FRAMES := 6

var _failures: Array[String] = []
var _game

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE FAIL: Game autoload not available")
		quit(1)
		return
	_game.save_path = THROWAWAY_SAVE
	_game.handheld_override = 1
	_game.progress = ProgressManager.new()
	await _menu_scenario()
	await _level_scenario()
	_game.handheld_override = -1
	DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)

func _rotate_to(window: Vector2i, after_frames: int) -> void:
	for i in after_frames:
		await process_frame
	root.size = window

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _scene_named(scene_name: String):
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			return current_scene
	_fail("scene %s did not load" % scene_name)
	return null

func _menu_button_width(menu) -> float:
	var buttons: Array = menu.get("_menu_buttons")
	for button in buttons:
		if is_instance_valid(button):
			return (button as Button).size.x
	return -1.0

func _menu_scenario() -> void:
	_game.settings["orientation"] = "portrait"
	root.size = PORTRAIT_WINDOW
	_game.sync_content_scale()
	change_scene_to_file("res://scenes/main.tscn")
	var menu = await _scene_named("MainMenu")
	if menu == null:
		return
	await _frames(8)
	var width_portrait := _menu_button_width(menu)
	_check(width_portrait > 0.0, "menu buttons are laid out in portrait (%s)" % width_portrait)

	# Tap the orientation button: the rotation only happens ROTATE_DELAY_FRAMES frames later.
	menu.call("_on_toggle_orientation")
	await _frames(2)
	_check(root.content_scale_size == Vector2i(360, 640),
		"the design size stays portrait while the window has not rotated yet (%s)" % root.content_scale_size)
	var view_mid: Vector2 = menu.get_viewport_rect().size
	_check(view_mid.x < view_mid.y and view_mid.x <= 400.0,
		"the viewport is not stretched sideways before the rotation lands (%s)" % view_mid)
	await _rotate_to(LANDSCAPE_WINDOW, ROTATE_DELAY_FRAMES)
	await _frames(12)
	_check(root.content_scale_size == Vector2i(640, 360),
		"the design size follows the rotated window (%s)" % root.content_scale_size)
	var view_land: Vector2 = menu.get_viewport_rect().size
	_check(view_land.x > view_land.y, "the menu viewport is landscape after the rotation (%s)" % view_land)
	_check(bool(menu.call("_landscape")), "the menu laid itself out for landscape")
	var width_landscape := _menu_button_width(menu)
	_check(width_landscape > 0.0 and width_landscape <= view_land.x * 0.6,
		"menu buttons are not stretched in landscape (%s of %s)" % [width_landscape, view_land.x])

	# And back to portrait.
	menu.call("_on_toggle_orientation")
	await _rotate_to(PORTRAIT_WINDOW, ROTATE_DELAY_FRAMES)
	await _frames(12)
	var width_back := _menu_button_width(menu)
	_check(absf(width_back - width_portrait) < 1.0,
		"menu button width is the same after switching and coming back (%s vs %s)" % [width_portrait, width_back])

func _level_scenario() -> void:
	_game.settings["orientation"] = "portrait"
	root.size = PORTRAIT_WINDOW
	_game.sync_content_scale()
	_game.current_level_id = "1"
	_game.endless_run = null
	change_scene_to_file("res://scenes/level.tscn")
	var level = await _scene_named("LevelScreen")
	if level == null:
		return
	await _frames(30)
	var portrait_envelope: Vector2 = level.get("last_envelope")
	_check(portrait_envelope.y >= portrait_envelope.x * 0.8 and portrait_envelope.x > 0.0,
		"the portrait Level envelope is portrait-ish (%s)" % portrait_envelope)

	# Switch from inside the Level: the two-tap warning, then the confirmation. The window rotates late.
	level.call("_on_settings_orientation")
	level.call("_on_settings_orientation")
	await _frames(2)
	_check(current_scene == level, "the Level is not reloaded before the window has rotated")
	await _rotate_to(LANDSCAPE_WINDOW, ROTATE_DELAY_FRAMES)
	var landscape_level = null
	for i in 600:
		await process_frame
		if current_scene != null and current_scene != level and current_scene.name == "LevelScreen" \
				and current_scene.get("controller") != null:
			landscape_level = current_scene
			break
	if landscape_level == null:
		_fail("the Level did not restart after the rotation (scene=%s settled=%s window=%s)" % [
			current_scene, _game.orientation_settled(), root.size])
		return
	await _frames(30)
	var view: Vector2 = landscape_level.get_viewport_rect().size
	_check(view.x > view.y, "the restarted Level sees a landscape viewport (%s)" % view)
	var envelope: Vector2 = landscape_level.get("last_envelope")
	_check(envelope.x > envelope.y,
		"the envelope handed to the generator matches the final orientation (%s)" % envelope)
	_check(bool(landscape_level.get("_is_landscape")), "the Level layout is the landscape one")

func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS " + message)
		return
	_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
	print("FAIL " + message)
