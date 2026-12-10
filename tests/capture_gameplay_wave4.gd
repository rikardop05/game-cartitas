extends SceneTree

## Windowed (GPU) captures for the Gameplay & Tutorial items (W2.6, W4.x) in the 4 review views and
## both locales. Usage:
##   godot --path . --script tests/capture_gameplay_wave4.gd -- <out_dir_absolute> <prefix> <mode>
## Modes: covered (tap on a covered card: wiggle + first-time hint).

const SAVE := "user://capture_gameplay_wave4_save.json"
# Window = 1.5x the design size, as the other review captures.
const VIEWS := [
	{"tag": "360x640", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "360x800", "orientation": "portrait", "window": Vector2i(540, 1200)},
	{"tag": "640x360", "orientation": "landscape", "window": Vector2i(960, 540)},
	{"tag": "740x360", "orientation": "landscape", "window": Vector2i(1110, 540)},
	{"tag": "1280x720", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "1480x720", "orientation": "landscape", "window": Vector2i(1480, 720)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])

func _open_level(game, level_id: String):
	game.endless_run = null
	game.current_level_id = level_id
	change_scene_to_file("res://scenes/level.tscn")
	for i in 900:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			var scene = current_scene
			for j in 900:
				if scene.find_child("IntroOverlay", true, false) == null and not scene.call("is_dealing"):
					break
				await process_frame
			await _frames(30)
			return scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/wave4"
	var prefix: String = args[1] if args.size() > 1 else "after"
	var mode: String = args[2] if args.size() > 2 else "covered"
	DirAccess.make_dir_recursive_absolute(out)
	LoadingScreen._test_minimum_seconds = 0.1
	var game = root.get_node("Game")
	game.save_path = SAVE
	LevelLoader.deterministic = true
	# Optional 4th arg: only this view_locale (e.g. 740x360_en), to redo one set.
	var only: String = args[3] if args.size() > 3 else ""
	for view in VIEWS:
		for locale in ["pt", "en"]:
			if only != "" and only != "%s_%s" % [view["tag"], locale]:
				continue
			game.progress = ProgressManager.new()
			game.progress.tutorial_done = true
			game.set_locale(locale)
			game.settings["orientation"] = view["orientation"]
			game.apply_orientation()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(view["window"])
			root.size = view["window"]
			await _frames(4)
			var tag := "%s_%s_%s" % [prefix, view["tag"], locale]
			match mode:
				"covered":
					await _capture_covered(game, out, tag)
				"tutorial":
					await _capture_tutorial(game, out, tag)
				"wiggle":
					if locale == "pt" and view["tag"] in ["360x640", "640x360"]:
						await _capture_wiggle(game, out, tag)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE GAMEPLAY WAVE4 DONE: ", out)
	quit(0)

func _capture_covered(game, out: String, tag: String) -> void:
	var scene = await _open_level(game, "1")
	if scene == null:
		print("LEVEL FAIL ", tag)
		return
	var nodes: Dictionary = scene.get("_board_nodes")
	var covered: Button = null
	for id in nodes:
		var btn := nodes[id] as Button
		if is_instance_valid(btn) and btn.disabled:
			covered = btn
			break
	await _shot(out, "covered_%s_0_idle" % tag)
	if covered == null:
		print("NO COVERED CARD ", tag)
		return
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	covered.gui_input.emit(ev)
	await _frames(3)
	await _shot(out, "covered_%s_1_wiggle" % tag)
	await _frames(20)
	await _shot(out, "covered_%s_2_hint" % tag)

# W2.6: a strip through the covered-card wiggle. The tween is paused and stepped by hand, so each
# frame shows a known moment (0.2, 0.4 and 0.6 of BLOCKED_SHAKE_SECONDS).
func _capture_wiggle(game, out: String, tag: String) -> void:
	var scene = await _open_level(game, "1")
	if scene == null:
		print("LEVEL FAIL ", tag)
		return
	var nodes: Dictionary = scene.get("_board_nodes")
	var covered: Button = null
	for id in nodes:
		var btn := nodes[id] as Button
		if is_instance_valid(btn) and btn.disabled:
			covered = btn
			break
	if covered == null:
		print("NO COVERED CARD ", tag)
		return
	var face := covered.get_child(0) as Control
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	covered.gui_input.emit(ev)
	var tween: Tween = covered.get_meta("blocked_tween") if covered.has_meta("blocked_tween") else null
	if tween == null:
		print("NO WIGGLE TWEEN ", tag)
		return
	tween.pause()
	var total: float = scene.BLOCKED_SHAKE_SECONDS
	var done := 0.0
	for i in 3:
		var at := total * 0.2 * float(i + 1)
		tween.custom_step(at - done)
		done = at
		await _frames(1)
		print("wiggle %s frame %d x=%.2f" % [tag, i, face.position.x])
		await _shot(out, "wiggle_%s_%d" % [tag, i])
	tween.play()
	await _frames(30)

# W4.1: one shot per tutorial step (pointer, veil and speech plate), then the goodbye line.
func _capture_tutorial(game, out: String, tag: String) -> void:
	game.progress.tutorial_done = false
	var previous := current_scene
	game.start_tutorial(false, false)
	var scene = null
	for i in 900:
		await process_frame
		if current_scene != null and current_scene != previous and current_scene.name == "LevelScreen" \
				and current_scene.get("controller") != null:
			scene = current_scene
			break
	if scene == null:
		print("TUTORIAL FAIL ", tag)
		return
	var director = null
	for i in 900:
		director = scene.get("_tutorial")
		if director != null and director._started and scene.find_child("IntroOverlay", true, false) == null \
				and not scene.call("is_dealing"):
			break
		await process_frame
	var controller = scene.get("controller")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = Vector2(2, 200)
	for guard in 40:
		if director.index >= director.steps.size() or director.finished:
			break
		await _frames(30)
		# The ring pulses (alpha 0.95 -> 0 in 1.2 s): shoot at the peak of the pulse.
		if director._ring.visible:
			for wait in 120:
				if director._ring.modulate.a >= 0.85:
					break
				await process_frame
		var step_name := "tutorial_%s_%d_%s" % [tag, director.index, str(director.current_step().get("text", ""))]
		await _shot(out, step_name)
		match str(director.current_until()):
			"tap":
				director._input(tap)
				await create_timer(0.3).timeout
			"card_to_zone", "match":
				var before: int = director.index
				while director.index == before and not director.finished:
					scene.call("_on_card", director.target_id)
					await create_timer(0.4).timeout
			"power:undo":
				scene.call("_on_power", "undo")
				await create_timer(0.4).timeout
			"board_clear":
				for i in 40:
					if controller.status != GameController.Status.PLAYING:
						break
					var cards: Array = director.available_cards(controller)
					if cards.is_empty():
						await _frames(5)
						continue
					var zone: Dictionary = director.zone_counts(controller)
					var best = cards[0]
					for card in cards:
						if int(zone.get(card.type, 0)) > int(zone.get(best.type, 0)):
							best = card
					scene.call("_on_card", best.id)
					await create_timer(0.35).timeout
				await _frames(40)
				await _shot(out, "tutorial_%s_9_done" % tag)
				break
	# Leave before the next Level opens (the next view starts from a fresh scene).
	await create_timer(3.0).timeout
