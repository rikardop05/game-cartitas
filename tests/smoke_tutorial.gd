extends SceneTree

# W4.1 (docs/spec-tutorial.md): the first-run tutorial on the real Level screen.
# - Full run, portrait and landscape: every step is reached in order, the stars and the clock are
#   hidden, the Skip plate is up, a refused tap changes nothing, Undo comes from the board's own
#   stock (the campaign Inventory never changes), the cleared board ends with tutorial_done and the
#   next Level ("1") opening. No Level result is recorded for "tutorial".
# - Skip plate: tutorial_done, on to Level 1. Pause Quit (skip_action(true)): tutorial_done, menu.
# - Replay (from the menu Help): finishing goes back to the menu.

const THROWAWAY_SAVE := "user://smoke_tutorial_save.json"

var _errors: Array[String] = []
var _game

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_scene(scene_name: String, previous: Node, max_frames: int = 900) -> Node:
	for i in max_frames:
		await process_frame
		var s := current_scene
		if s != null and s != previous and is_instance_valid(s) and s.name == scene_name:
			if scene_name != "LevelScreen" or s.get("controller") != null:
				await _frames(5)
				return s
	return null

# The director class reads the Game autoload, which a --script SceneTree cannot see at compile
# time: it is only touched untyped, through the instance and this runtime-loaded script.
var _director_script: Script

func _wait_tutorial_ready(scene):
	for i in 900:
		var director = scene.get("_tutorial")
		if director != null and director._started and scene.find_child("IntroOverlay", true, false) == null \
				and not scene.call("is_dealing"):
			await _frames(5)
			return director
		await process_frame
	return null

func _press() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(4, 300)
	ev.global_position = ev.position
	return ev

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE TUTORIAL FAIL: Game autoload missing")
		quit(1)
		return
	_game.save_path = THROWAWAY_SAVE
	_director_script = load("res://scripts/ui/tutorial/tutorial_director.gd")
	LevelLoader.deterministic = true
	_check_boards()
	await _play_button()
	for orientation in ["portrait", "landscape"]:
		await _full_run(orientation)
	await _skip_plate()
	await _pause_quit()
	await _replay()
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _errors.is_empty():
		print("SMOKE TUTORIAL OK")
		quit(0)
		return
	for error in _errors:
		printerr("SMOKE TUTORIAL FAIL: " + error)
	quit(1)

# A fresh profile: the menu's real Play button opens the tutorial (through the loading screen).
func _play_button() -> void:
	_game.progress.reset()
	LoadingScreen._test_minimum_seconds = 0.1
	_game.settings["orientation"] = "portrait"
	_game.apply_orientation()
	root.size = Vector2i(360, 640)
	var previous := current_scene
	change_scene_to_file("res://scenes/main.tscn")
	var menu = await _wait_scene("MainMenu", previous)
	if menu == null:
		_errors.append("play button: the menu did not open")
		return
	await _frames(20)
	var play := menu.find_child("PlayButton", true, false) as BaseButton
	if play == null:
		_errors.append("play button: no PlayButton in the menu")
		return
	play.pressed.emit()
	var scene = await _wait_scene("LevelScreen", menu, 1200)
	if scene == null:
		_errors.append("play button: a fresh profile did not reach the tutorial board")
		return
	if not _game.tutorial_active or await _wait_tutorial_ready(scene) == null:
		_errors.append("play button: the Level screen opened without the tutorial")
	# Leave through the pause hook so the next case starts clean.
	(scene.get("_pause_skip_action") as Callable).call(true)
	await _wait_scene("MainMenu", scene, 900)

# Board Envelopes measured on the Level screen (360x640, 360x740, 360x800, 412x915, 640x360,
# 740x360, 800x360, 480x360): each must get a board with a free trio and a covered card.
func _check_boards() -> void:
	var envelopes := [
		[Vector2(312, 301), 1], [Vector2(312, 401), 1], [Vector2(312, 461), 1], [Vector2(312, 460), 1],
		[Vector2(418, 257), 0], [Vector2(513.8, 257), 0], [Vector2(566, 257), 0], [Vector2(418, 377), 0],
	]
	for env in envelopes:
		var level: Dictionary = _director_script.load_board(env[0], env[1])
		if level.has("error"):
			_errors.append("board %s: %s" % [env[0], level["error"]])
		elif not _director_script.board_teaches(level):
			_errors.append("board %s: no free trio or no covered card" % env[0])

func _open(orientation: String, replay: bool) -> Array:
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	root.size = Vector2i(360, 640) if orientation == "portrait" else Vector2i(640, 360)
	await _frames(3)
	var previous := current_scene
	_game.start_tutorial(replay, false)
	var scene = await _wait_scene("LevelScreen", previous)
	if scene == null:
		_errors.append("%s: the tutorial did not open the Level screen (scene %s, controller %s)" % [orientation,
			current_scene.name if current_scene != null else "none",
			str(current_scene.get("controller")) if current_scene != null else "-"])
		return [null, null]
	var director = await _wait_tutorial_ready(scene)
	if director == null:
		_errors.append("%s: no tutorial director on the tutorial board" % orientation)
		return [scene, null]
	return [scene, director]

func _full_run(orientation: String) -> void:
	_game.progress.reset()
	var inventory_before: Dictionary = _game.progress.get_inventory()
	if not _game.tutorial_pending():
		_errors.append("a fresh profile must have the tutorial pending")
	var opened: Array = await _open(orientation, false)
	var scene = opened[0]
	var director = opened[1]
	if director == null:
		return
	var tag := orientation
	var controller = scene.get("controller")
	# HUD: no stars, no clock, the Skip plate where the logo was.
	for piece in ["StarsPill", "ClockPill", "Logo"]:
		var node := scene.find_child(piece, true, false) as CanvasItem
		if node != null and node.visible:
			_errors.append("%s: %s must be hidden in the tutorial" % [tag, piece])
	var skip := director.find_child("TutorialSkip", true, false) as Control
	if skip == null or not skip.visible:
		_errors.append("%s: the Skip plate is missing" % tag)
	elif not Rect2(Vector2(5.9, 5.9), Vector2(root.size) - Vector2(11.8, 11.8)).encloses(skip.get_global_rect()):
		_errors.append("%s: the Skip plate %s is closer than 6 px to the screen edge" % [tag, skip.get_global_rect()])
	elif skip.size.y < 44.0:
		_errors.append("%s: the Skip plate is under 44 px tall (%.1f)" % [tag, skip.size.y])
	var bubble := director.find_child("TutorialBubble", true, false) as Control
	var seen: Array[String] = []
	var guard := 0
	while director.index < director.steps.size() and guard < 60:
		guard += 1
		var step: Dictionary = director.current_step()
		var key := str(step.get("text", ""))
		if seen.is_empty() or seen[-1] != key:
			seen.append(key)
			if bubble == null or not bubble.visible:
				_errors.append("%s: step %s shows no speech plate" % [tag, key])
			else:
				var r := bubble.get_global_rect()
				var view := Rect2(Vector2.ZERO, Vector2(root.size))
				var plate: Rect2 = (bubble as SpeechBubble).plate_global_rect()
				if not view.encloses(plate.grow(-0.5)):
					_errors.append("%s: step %s plate leaves the screen %s" % [tag, key, plate])
				# The text sits inside the drawn plate (a stale minimum size once kept the plate at a
				# previous text's size while the label shrank to the new one).
				# The plate covers no card this step or the next one points at.
				for i in [director.index, director.index + 1]:
					for id in director._step_card_ids(i):
						var card_node := (scene.get("_board_nodes") as Dictionary).get(id) as Control
						if card_node != null and plate.intersects(card_node.get_global_rect()):
							_errors.append("%s: step %s plate covers target card %s" % [tag, key, id])
				var label := bubble.get_node("BubbleText") as Control
				if not plate.grow(1.0).encloses(label.get_global_rect()) or not r.size.is_equal_approx(bubble.custom_minimum_size):
					_errors.append("%s: step %s text %s is off its plate %s" % [tag, key, label.get_global_rect(), plate])
		var until: String = director.current_until()
		match until:
			"tap":
				director._input(_press())
				await create_timer(0.3).timeout
			"card_to_zone", "match":
				# A refused tap first: another free card must not move.
				if key == "tut_select":
					var other := _other_free_card(controller, director.target_id)
					if other != "":
						var zone_n: int = controller.zone.size()
						scene.call("_on_card", other)
						await _frames(2)
						if controller.zone.size() != zone_n or director.nudges < 1:
							_errors.append("%s: a tap off the pointer was not refused" % tag)
				scene.call("_on_card", director.target_id)
				await create_timer(0.35).timeout
			"power:undo":
				if not scene.get("power_buttons").has("undo"):
					_errors.append("%s: no Undo button on the tutorial board" % tag)
				scene.call("_on_power", "undo")
				await create_timer(0.35).timeout
			"board_clear":
				await _clear_board(scene, controller, director)
				break
			_:
				_errors.append("%s: unexpected step %s" % [tag, until])
				break
	var expected := ["tut_welcome", "tut_select", "tut_find_two", "tut_trio", "tut_zone_full",
		"tut_covered", "tut_take_this", "tut_undo", "tut_your_turn"]
	if seen != expected:
		_errors.append("%s: steps seen %s" % [tag, seen])
	# The board is clear: the goodbye line, then Level 1 opens.
	var next = await _wait_scene("LevelScreen", scene, 900)
	if next == null:
		_errors.append("%s: the next Level did not open after the tutorial" % tag)
	elif str(_game.current_level_id) != "1" or next.get("_tutorial") != null:
		_errors.append("%s: after the tutorial the screen is %s" % [tag, _game.current_level_id])
	if not _game.progress.tutorial_done or _game.tutorial_active:
		_errors.append("%s: tutorial_done not recorded" % tag)
	if _game.progress.get_inventory() != inventory_before:
		_errors.append("%s: the tutorial changed the campaign Inventory" % tag)
	if _game.progress.levels.has("tutorial"):
		_errors.append("%s: the tutorial recorded a Level result" % tag)
	if director != null and is_instance_valid(director) and director.elapsed > 0.0 and director.elapsed > 600.0:
		_errors.append("%s: elapsed time is off" % tag)

func _other_free_card(controller, except_id: String) -> String:
	for card in _director_script.available_cards(controller):
		if card.id != except_id:
			return card.id
	return ""

# Free play: take the free card whose type has most copies in the Zone (no overflow on 3 types).
func _clear_board(scene, controller, director) -> void:
	for i in 40:
		if controller.status != GameController.Status.PLAYING:
			return
		var cards: Array = _director_script.available_cards(controller)
		if cards.is_empty():
			await _frames(5)
			continue
		var zone: Dictionary = _director_script.zone_counts(controller)
		var best = cards[0]
		for card in cards:
			if int(zone.get(card.type, 0)) > int(zone.get(best.type, 0)):
				best = card
		scene.call("_on_card", best.id)
		await create_timer(0.3).timeout
	if controller.status == GameController.Status.PLAYING:
		_errors.append("free play did not clear the board")

func _skip_plate() -> void:
	_game.progress.reset()
	var opened: Array = await _open("portrait", false)
	var scene = opened[0]
	var director = opened[1]
	if director == null:
		return
	director._input(_press())
	await create_timer(0.3).timeout
	var skip := director.find_child("TutorialSkip", true, false) as Button
	skip.pressed.emit()
	var next = await _wait_scene("LevelScreen", scene, 900)
	if next == null or str(_game.current_level_id) != "1":
		_errors.append("skip plate: Level 1 did not open")
	if not _game.progress.tutorial_done:
		_errors.append("skip plate: tutorial_done not recorded")

func _pause_quit() -> void:
	_game.progress.reset()
	var opened: Array = await _open("landscape", false)
	var scene = opened[0]
	if opened[1] == null:
		return
	var action: Callable = scene.get("_pause_skip_action")
	if not action.is_valid():
		_errors.append("pause: the tutorial did not register the skip action")
		return
	action.call(true)
	var menu = await _wait_scene("MainMenu", scene, 900)
	if menu == null:
		_errors.append("pause quit: the menu did not open")
	if not _game.progress.tutorial_done:
		_errors.append("pause quit: tutorial_done not recorded")

func _replay() -> void:
	# tutorial_done is already true from the previous case.
	if _game.tutorial_pending():
		_errors.append("replay: the tutorial must not be pending once done")
	var opened: Array = await _open("portrait", true)
	var scene = opened[0]
	var director = opened[1]
	if director == null:
		return
	if not director.replay:
		_errors.append("replay: the director does not know it is a replay")
	director.skip(false)
	var menu = await _wait_scene("MainMenu", scene, 900)
	if menu == null:
		_errors.append("replay: finishing a replay must go back to the menu")
