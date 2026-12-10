extends SceneTree

# W4.3 on the real Level screen: the mascot speaks after 8 s without a player action (never while the
# player keeps acting), at most one hint per 12 s, nothing while Help is open, and the old 10-14 s
# random timer is gone. The decisions themselves are unit-tested (test_gameplay_wave4, MascotHints).

const THROWAWAY_SAVE := "user://smoke_mascot_hints_save.json"
var _errors: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _fail(msg: String) -> void:
	_errors.append(msg)

func _run() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE MASCOT HINTS FAIL: Game autoload missing")
		quit(1)
		return
	game.save_path = THROWAWAY_SAVE
	LevelLoader.deterministic = true
	for orientation in ["portrait", "landscape"]:
		await _case(game, orientation)
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _errors.is_empty():
		print("SMOKE MASCOT HINTS OK")
		quit(0)
		return
	for e in _errors:
		printerr("SMOKE MASCOT HINTS FAIL: " + e)
	quit(1)

func _case(game, orientation: String) -> void:
	game.progress.reset()
	game.endless_run = null
	game.current_level_id = "1"
	game.settings["orientation"] = orientation
	game.apply_orientation()
	root.size = Vector2i(360, 640) if orientation == "portrait" else Vector2i(640, 360)
	await _frames(3)
	change_scene_to_file("res://scenes/level.tscn")
	var scene = null
	for i in 300:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			scene = current_scene
			break
	if scene == null:
		_fail("%s: no LevelScreen" % orientation)
		return
	for i in 600:
		if scene.find_child("IntroOverlay", true, false) == null and not scene.call("is_dealing"):
			break
		await process_frame
	await _frames(10)
	var mascot = scene.get("mascot")
	var hints = scene.get("_hints")
	mascot.hide_bubble(true)
	# The play clock is what counts (not wall time), so drive it directly.
	hints.reset(0.0)
	# A player acting every 2 s never hears an idle hint.
	for i in 12:
		var now := 20.0 + float(i) * 2.0
		scene.set("_play_clock", now)
		hints.note_action(now)
		scene.call("_hint_tick")
	if hints.hints_given != 0 or mascot.bubble_active():
		_fail("%s: an active player got a hint" % orientation)
	# 9 s without acting: the mascot speaks.
	var base := float(scene.get("_play_clock"))
	scene.set("_play_clock", base + 9.0)
	scene.call("_hint_tick")
	await _frames(2)
	if hints.hints_given != 1 or not mascot.bubble_active():
		_fail("%s: no hint after 9 s of stillness (given %d)" % [orientation, hints.hints_given])
	# Another 5 s: inside the 12 s gap, nothing more.
	scene.set("_play_clock", base + 14.0)
	scene.call("_hint_tick")
	if hints.hints_given != 1:
		_fail("%s: two hints inside 12 s" % orientation)
	# Help open: frozen, even after a long stillness.
	mascot.hide_bubble(true)
	scene.set("_help_shown", true)
	scene.set("_play_clock", base + 200.0)
	scene.call("_hint_tick")
	if hints.hints_given != 1:
		_fail("%s: a hint came while Help was open" % orientation)
	scene.set("_help_shown", false)
	# The old random timer is gone: wall time alone makes the mascot say nothing.
	if mascot.get("_tip_in") != null:
		_fail("%s: the old random tip timer is still there" % orientation)
