extends SceneTree

## Lupa (QA) - tutorial completo no PC com perfil novo. Nao faz parte do jogo; so le o estado.
## Uso (APPDATA hermetico = diretorio vazio, user:// isolado, nao toca o save real):
##   export APPDATA=$(cygpath -w $(mktemp -d))
##   ./Godot/Godot_v4.7-stable_win64_console.exe --path . --script res://docs/qa/tutorial_pc_fresh/drive_tutorial.gd -- run1 <out_dir> [pt|en] [WxH]
##   (mesmo APPDATA)  ... -- run2 <out_dir> [pt|en] [WxH]    # reabre: tutorial nao deve voltar
## run1: menu -> Jogar (PlayButton) -> cada passo capturado -> fim -> confere tutorial_done no save.
## run2: reabre o jogo com o save gravado: Jogar abre o Nivel 1, nao o tutorial.

var _game
var _out := ""
var _tag := ""
var _issues: Array[String] = []
var _n := 0

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_scene(scene_name: String, previous: Node, max_frames: int = 1200) -> Node:
	for i in max_frames:
		await process_frame
		var s := current_scene
		if s != null and s != previous and is_instance_valid(s) and s.name == scene_name:
			if scene_name != "LevelScreen" or s.get("controller") != null:
				await _frames(5)
				return s
	return null

func _shot(name: String) -> void:
	await _frames(12)
	await RenderingServer.frame_post_draw
	_n += 1
	var path := "%s/%02d_%s_%s.png" % [_out, _n, _tag, name]
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _press() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(root.size.x * 0.5, root.size.y * 0.5)
	ev.global_position = ev.position
	return ev

func _flag(msg: String) -> void:
	_issues.append(msg)
	print("ISSUE ", msg)

# Metrics of the current step: bubble plate, target, paw, overlaps with playable cards / buttons.
func _step_report(scene, director, key: String) -> void:
	var text := Localizer.t(key)
	if text == key or text.begins_with("tut_") or text.contains("##"):
		_flag("raw key / missing translation: %s -> '%s'" % [key, text])
	var bubble := director.find_child("TutorialBubble", true, false) as SpeechBubble
	if bubble == null or not bubble.visible:
		_flag("step %s: no bubble" % key)
		return
	var plate: Rect2 = bubble.plate_global_rect()
	var view := Rect2(Vector2.ZERO, Vector2(root.size))
	print("STEP %s plate=%s view=%s target=%s/%s" % [key, plate, view, director.target_kind, director.target_id])
	if not view.encloses(plate.grow(-0.5)):
		_flag("step %s: plate leaves the screen %s" % [key, plate])
	var nodes: Dictionary = scene.get("_board_nodes")
	var controller = scene.get("controller")
	for id in nodes.keys():
		var c := nodes[id] as Control
		if c == null or not c.is_visible_in_tree():
			continue
		if plate.intersects(c.get_global_rect()):
			# playable = free card (not covered); the controller exposes availability
			var free := false
			for card in director.get_script().available_cards(controller):
				if card.id == id:
					free = true
			if free:
				_flag("step %s: plate covers playable card %s (%s)" % [key, id, c.get_global_rect()])
	for btn_name in ["PauseButton", "BackButton", "MusicButton", "TutorialSkip"]:
		var b := scene.find_child(btn_name, true, false) as Control
		if b == null:
			b = director.find_child(btn_name, true, false) as Control
		if b != null and b.is_visible_in_tree() and plate.intersects(b.get_global_rect()):
			_flag("step %s: plate covers button %s" % [key, btn_name])
	var paw := director.find_child("TutorialPaw", true, false) as Control
	if paw != null:
		print("   paw visible=%s rect=%s" % [paw.visible, paw.get_global_rect()])
		if paw.visible and plate.intersects(paw.get_global_rect()):
			_flag("step %s: plate covers the pointer paw %s" % [key, paw.get_global_rect()])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "run1"
	_out = args[1] if args.size() > 1 else "E:/Cartitas/docs/qa/tutorial_pc_fresh"
	var lang: String = args[2] if args.size() > 2 else "pt"
	var size_arg: String = args[3] if args.size() > 3 else "1480x720"
	_tag = "%s_%s" % [mode, lang]
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("Game autoload missing")
		quit(1)
		return
	var parts := size_arg.split("x")
	var win := Vector2i(int(parts[0]), int(parts[1]))
	# O tamanho vem de "--window=WxH" (arg de usuario lido pelo Game); ver ROTEIRO.md.
	if _game.dev_window_size == Vector2i.ZERO:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(win)
		root.size = win
	LoadingScreen._test_minimum_seconds = 0.1
	_game.set_locale(lang)
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	await _frames(6)
	print("WINDOW ", DisplayServer.window_get_size(), " root=", root.size)
	print("PROFILE tutorial_done at start = ", _game.progress.tutorial_done, " save=", ProjectSettings.globalize_path(_game.save_path))
	var previous := current_scene
	change_scene_to_file("res://scenes/main.tscn")
	var menu = await _wait_scene("MainMenu", previous)
	if menu == null:
		_flag("menu did not open")
		_finish()
		return
	await _frames(20)
	await _shot("menu")
	var play := menu.find_child("PlayButton", true, false) as BaseButton
	play.pressed.emit()
	var scene = await _wait_scene("LevelScreen", menu, 1500)
	if scene == null:
		_flag("Play did not open a Level screen")
		_finish()
		return
	if mode == "run2":
		await _frames(30)
		await _shot("after_play_reopen")
		if scene.get("_tutorial") != null or _game.tutorial_active:
			_flag("run2: the tutorial reappeared (tutorial_done=%s)" % _game.progress.tutorial_done)
		else:
			print("OK run2: Play opened level ", _game.current_level_id, " without the tutorial")
		_finish()
		return
	var director = null
	for i in 900:
		director = scene.get("_tutorial")
		if director != null and director._started and scene.find_child("IntroOverlay", true, false) == null \
				and not scene.call("is_dealing"):
			break
		await process_frame
	if director == null:
		_flag("no tutorial director after Play on a fresh profile")
		_finish()
		return
	await _frames(10)
	var controller = scene.get("controller")
	var seen: Array[String] = []
	var guard := 0
	while director.index < director.steps.size() and guard < 60:
		guard += 1
		var step: Dictionary = director.current_step()
		var key := str(step.get("text", ""))
		var until: String = director.current_until()
		if seen.is_empty() or seen[-1] != key:
			seen.append(key)
			await _frames(10)
			_step_report(scene, director, key)
			await _shot(key)
		match until:
			"tap":
				director._input(_press())
				await create_timer(0.35).timeout
			"card_to_zone", "match":
				scene.call("_on_card", director.target_id)
				await create_timer(0.4).timeout
				if until == "match":
					await _shot(key + "_after")
			"power:undo":
				scene.call("_on_power", "undo")
				await create_timer(0.4).timeout
			"board_clear":
				await _clear_board(scene, controller, director)
				break
			_:
				_flag("unexpected until %s" % until)
				break
	print("STEPS SEEN ", seen)
	await _shot("board_cleared")
	var next = await _wait_scene("LevelScreen", scene, 1500)
	if next == null:
		_flag("the next level did not open after the tutorial")
	else:
		await _frames(30)
		await _shot("level1_after_tutorial")
	if not _game.progress.tutorial_done:
		_flag("tutorial_done NOT recorded")
	else:
		print("OK tutorial_done = true")
	await _frames(30)
	_finish()

func _clear_board(scene, controller, director) -> void:
	var ds: Script = director.get_script()
	for i in 40:
		if controller.status != GameController.Status.PLAYING:
			return
		var cards: Array = ds.available_cards(controller)
		if cards.is_empty():
			await _frames(5)
			continue
		var zone: Dictionary = ds.zone_counts(controller)
		var best = cards[0]
		for card in cards:
			if int(zone.get(card.type, 0)) > int(zone.get(best.type, 0)):
				best = card
		scene.call("_on_card", best.id)
		await create_timer(0.3).timeout
	if i_cleared(controller) == false:
		_flag("free play did not clear the board")

func i_cleared(controller) -> bool:
	return controller.status != GameController.Status.PLAYING

func _finish() -> void:
	print("SUMMARY issues=%d" % _issues.size())
	for s in _issues:
		print("  - ", s)
	quit(0)
