extends SceneTree

# W2.6: a press on a covered (dimmed) board card always gives feedback - the card face wiggles and
# comes back to rest, a dry sound plays - with no penalty (nothing moves to the Clearing Zone, the
# clock and the Board are untouched). The "covered card" hint shows only the first 3 times, saved.

const THROWAWAY_SAVE := "user://smoke_blocked_card_save.json"

var _errors: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_level():
	for i in 300:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(5)
			return current_scene
	return null

func _press() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev

func _covered_node(scene) -> Button:
	var nodes: Dictionary = scene.get("_board_nodes")
	for id in nodes:
		var btn := nodes[id] as Button
		if is_instance_valid(btn) and btn.disabled:
			return btn
	return null

func _run() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE BLOCKED CARD FAIL: Game autoload missing")
		quit(1)
		return
	game.save_path = THROWAWAY_SAVE
	game.progress.reset()
	LevelLoader.deterministic = true
	for orientation in ["portrait", "landscape"]:
		await _run_case(game, orientation)
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _errors.is_empty():
		print("SMOKE BLOCKED CARD OK")
		quit(0)
		return
	for error in _errors:
		printerr("SMOKE BLOCKED CARD FAIL: " + error)
	quit(1)

func _run_case(game, orientation: String) -> void:
	game.progress.reset()
	game.endless_run = null
	game.current_level_id = "1"
	game.settings["orientation"] = orientation
	game.apply_orientation()
	root.size = Vector2i(360, 640) if orientation == "portrait" else Vector2i(640, 360)
	await _frames(3)
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level()
	if scene == null:
		_errors.append("%s: no LevelScreen" % orientation)
		return
	for i in 600:
		if scene.find_child("IntroOverlay", true, false) == null and not scene.call("is_dealing"):
			break
		await process_frame
	await _frames(10)
	var controller = scene.get("controller")
	var btn := _covered_node(scene)
	if btn == null:
		_errors.append("%s: Level 1 has no covered card to test" % orientation)
		return
	var zone_before: int = controller.zone.size()
	var board_before: int = controller.board.remaining_count()
	var face := btn.get_child(0) as Control
	scene.set("_play_clock", 10.0)  # past the hints' 3 s opening quiet (W4.3)
	btn.gui_input.emit(_press())
	await _frames(2)
	if int(scene.get("blocked_taps")) != 1:
		_errors.append("%s: a press on a covered card gave no feedback" % orientation)
	if absf(face.position.x) < 0.01:
		# The wiggle starts at once; two frames in, the face must be off its rest x.
		_errors.append("%s: the covered card face did not wiggle" % orientation)
	if controller.zone.size() != zone_before or controller.board.remaining_count() != board_before:
		_errors.append("%s: a covered card tap changed the game state" % orientation)
	if controller.status != GameController.Status.PLAYING:
		_errors.append("%s: a covered card tap ended the game" % orientation)
	await create_timer(0.5).timeout
	if absf(face.position.x) > 0.001:
		_errors.append("%s: the face did not come back to rest (x=%f)" % [orientation, face.position.x])
	if game.progress.hint_count("covered_card") != 1:
		_errors.append("%s: the covered card hint was not counted (%d)" % [orientation, game.progress.hint_count("covered_card")])
	# Only the first 3 times: more presses (spaced past the anti-repeat gap) stop at 3.
	for i in 5:
		await create_timer(0.15).timeout
		if not is_instance_valid(btn):
			break
		scene.set("_play_clock", float(scene.get("_play_clock")) + 13.0)  # past the 12 s hint gap (W4.3)
		btn.gui_input.emit(_press())
	await _frames(2)
	if game.progress.hint_count("covered_card") != 3:
		_errors.append("%s: the covered hint should stop at 3, got %d" % [orientation, game.progress.hint_count("covered_card")])
	if int(scene.get("blocked_taps")) < 5:
		_errors.append("%s: every spaced tap must give feedback (got %d)" % [orientation, int(scene.get("blocked_taps"))])
	# An available card ignores this path entirely.
	var nodes: Dictionary = scene.get("_board_nodes")
	for id in nodes:
		var free_btn := nodes[id] as Button
		if is_instance_valid(free_btn) and not free_btn.disabled:
			var taps := int(scene.get("blocked_taps"))
			free_btn.gui_input.emit(_press())
			await _frames(2)
			if int(scene.get("blocked_taps")) != taps:
				_errors.append("%s: an available card was treated as covered" % orientation)
			break
