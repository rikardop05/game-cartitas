extends SceneTree

# The clock of a Level reached from the victory screen of the previous one (9 -> 10, the first timed Level):
# it must open at zero (HUD: the full limit of a timed Level, 00:00 otherwise), run from there, and the stars
# by time must be those of a fresh run (3 stars at the start). Also Retry from the result, Restart, and
# entering the Level from the map flow (loading screen). Run: godot --headless --script res://tests/smoke_clock_next_level.gd

const SAVE := "user://smoke_clock_next_level.json"
const EPS := 0.3

var _fails := 0
var _game

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if ok:
		print("PASS ", what)
	else:
		_fails += 1
		print("FAIL ", what)

func _next(prev) -> Node:
	for i in 1800:
		await process_frame
		var s = current_scene
		if s != null and s != prev and s.name == "LevelScreen" and s.get("controller") != null and s.get("deal_complete"):
			for k in 4:
				await process_frame
			return s
	_check(false, "the level scene loaded")
	return null

func _fresh(s, tag: String) -> void:
	if s == null:
		return
	var elapsed: float = s.controller.timer.elapsed_seconds()
	_check(elapsed <= EPS, "%s: opens at zero (%.2f s)" % [tag, elapsed])
	_check(s.controller.timer.is_running() and s.controller.status == GameController.Status.PLAYING, "%s: running" % tag)
	var expected: String = s.call("_format_time", s.controller.time_limit if s.controller.time_limit > 0.0 else 0.0)
	var shown: String = s.timer_label.text
	_check(shown == expected or shown == s.call("_format_time", maxf(0.0, s.controller.time_limit - 1.0)), "%s: HUD shows %s (got %s)" % [tag, expected, shown])
	_check(s.controller.calculate_stars(elapsed) == 3, "%s: stars by time start at 3" % tag)
	await create_timer(1.2).timeout
	var later: float = s.controller.timer.elapsed_seconds()
	_check(later > 0.8 and later < 2.0, "%s: runs from there (%.2f s after 1.2 s)" % [tag, later])

func _run() -> void:
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	_game.save_path = SAVE
	_game.progress = ProgressManager.new()
	for i in range(1, 9):
		_game.progress.record_victory(str(i), 3, [])
	_game.set_locale("pt")
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	root.size = Vector2i(740, 360)
	_game.sync_content_scale()

	_game.start_level("9", false)
	var nine = await _next(null)
	# Play a while: the clock really ran (a real win stops it; here the status is forced to WON the same way).
	await create_timer(3.0).timeout
	_check(nine.controller.timer.elapsed_seconds() > 2.5, "level 9 clock ran")
	nine.controller.timer.stop()
	nine.controller.status = GameController.Status.WON
	var cont: Button = null
	for i in 900:
		await process_frame
		cont = nine.find_child("VictoryContinue", true, false) as Button
		if cont != null:
			break
	_check(cont != null, "the victory screen has Continue")
	if cont == null:
		quit(1)
		return
	# Hero Card / final-art reveals sit over the plates: close any, as the player does, then Continue.
	for i in 400:
		await process_frame
		var reveal = nine.find_child("HeroCardReveal", true, false)
		if reveal == null:
			reveal = nine.find_child("FinalArtReveal", true, false)
		if reveal != null:
			if reveal.has_method("skip"):
				reveal.call("skip")
			var b = reveal.find_child("RevealContinue", true, false) as Button
			if b != null and reveal.finished:
				b.pressed.emit()
		elif i > 150:
			break
	cont.pressed.emit()
	var ten = await _next(nine)
	_check(ten != null and ten.controller.level_id == "10", "Continue goes to level 10")
	await _fresh(ten, "9 -> 10")

	# Retry (Restart) of a level that has been played for a while.
	_game.restart_level()
	var again = await _next(ten)
	await _fresh(again, "restart of 10")

	# From the map flow: the loading screen builds the Level.
	_game.go_to_menu()
	for i in 20:
		await process_frame
	_game.start_level("10")
	var via_map = await _next(again)
	await _fresh(via_map, "10 from the map (loading)")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _fails == 0:
		print("SMOKE CLOCK NEXT LEVEL OK")
	quit(_fails)
