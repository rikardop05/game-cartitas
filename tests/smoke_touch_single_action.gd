extends SceneTree

# One touch contact = at most one action. Touch is driven the way Android delivers it
# (Input.parse_input_event with emulate_mouse_from_touch on: ScreenTouch plus the emulated mouse
# press), including a duplicated press inside the same contact and a stray second finger. The
# Clearing Zone may grow by at most one card per contact, on the Board and on a Support Deck.

const THROWAWAY_SAVE := "user://smoke_touch_single_action_save.json"
const STEP_TIMEOUT_MS := 20000

var _failures: Array[String] = []
var _game: Node
var _scene: Node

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
	Input.emulate_mouse_from_touch = true
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.settings["orientation"] = "portrait"
	_game.apply_orientation()
	root.size = Vector2i(360, 640)
	await _scenario()
	_game.save_path = SaveManager.DEFAULT_PATH
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)

func _scenario() -> void:
	_game.start_level("8", false)
	_scene = await _wait_level()
	if _scene == null:
		return
	var zone_size := func() -> int: return _scene.controller.zone.size()

	# --- Board card: plain touch, then touch with a duplicated press inside the contact ----------
	for variant in ["touch", "duplicate press", "second finger"]:
		await _wait_idle()
		var before: int = zone_size.call()
		var card_button := _free_board_button()
		if card_button == null:
			_fail("no free Board card to tap (%s)" % variant)
			return
		var at := _screen_point(card_button)
		await _touch(0, true, at)
		if variant == "duplicate press":
			await _mouse(true, at)
		elif variant == "second finger":
			var other := _free_board_button()
			if other != null:
				await _touch(1, true, _screen_point(other))
				await _touch(1, false, _screen_point(other))
		await _touch(0, false, at)
		await _mouse(false, at)
		await _wait_idle()
		var grown: int = int(zone_size.call()) - before
		_check(grown <= 1, "Board, %s: one contact adds at most one card to the zone (%d)" % [variant, grown])
		_check(grown == 1, "Board, %s: the tap still plays its card (%d)" % [variant, grown])

	# --- Support Deck ----------------------------------------------------------------------------
	for variant in ["touch", "duplicate press"]:
		await _wait_idle()
		var before_deck: int = zone_size.call()
		var deck_button: Button = _scene.deck_a_btn
		var deck_at := _screen_point(deck_button)
		await _touch(0, true, deck_at)
		if variant == "duplicate press":
			await _mouse(true, deck_at)
		await _touch(0, false, deck_at)
		await _mouse(false, deck_at)
		await _wait_idle()
		var drawn: int = int(zone_size.call()) - before_deck
		_check(drawn <= 1, "Deck, %s: one contact draws at most one card (%d)" % [variant, drawn])

	# --- Two separate taps still make two moves (no over-blocking) --------------------------------
	await _wait_idle()
	var before_two: int = zone_size.call()
	for i in 2:
		await _wait_idle()
		var button := _free_board_button()
		if button == null:
			break
		var p := _screen_point(button)
		await _touch(0, true, p)
		await _touch(0, false, p)
		await _mouse(false, p)
	await _wait_idle()
	_check(int(zone_size.call()) - before_two >= 1, "two separate taps are two separate actions")

func _free_board_button() -> Button:
	var nodes: Dictionary = _scene.get("_board_nodes")
	var best: Button = null
	for id in nodes:
		var raw = nodes[id]
		if raw == null or not is_instance_valid(raw):
			continue
		var button := raw as Button
		if button == null or button.disabled or not button.is_visible_in_tree():
			continue
		if best == null or button.get_global_rect().get_center().y > best.get_global_rect().get_center().y:
			best = button
	return best

func _screen_point(control: Control) -> Vector2:
	return root.get_final_transform() * control.get_global_rect().get_center()

func _touch(index: int, pressed: bool, position: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = position
	Input.parse_input_event(event)
	await process_frame

func _mouse(pressed: bool, position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position
	event.global_position = position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
	await process_frame

func _wait_level():
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var scene = current_scene
		if scene != null and scene.name == "LevelScreen" and scene.get("controller") != null:
			await _wait_until(func(): return not scene.is_dealing())
			return scene
	_fail("the level scene did not load")
	return null

func _wait_idle() -> void:
	for i in 4:
		await process_frame
	await _wait_until(func(): return not _scene.is_dealing() and not bool(_scene.get("_power_animation_active")))
	for i in 30:
		await process_frame

func _wait_until(condition: Callable) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		if condition.call():
			return true
		await process_frame
	return false

func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS " + message)
		return
	_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
	print("FAIL " + message)
