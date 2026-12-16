extends SceneTree

## Worst-frame probe for the mascot mood change: loads a level in a real window, forces the bunny
## (the rigged hero), flips the mood HAPPY -> IDLE repeatedly and reports the worst frame time of
## the transition, plus a capture of the mascot in IDLE.
##   godot --path . --script res://tests/probe_mascot_mood.gd -- <out_dir> [tag] [level]

const SAVE := "user://probe_mascot_mood_save.json"
const WINDOW := Vector2i(1920, 1080)
const ITERATIONS := 8

var _game: Node
var _out := ""
var _tag := "before"

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "res://docs/qa/perf/mascot"
	_tag = args[1] if args.size() > 1 else "before"
	var level := args[2] if args.size() > 2 else "8"
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_orientation = _game.settings.get("orientation", "portrait")
	_game.save_path = SAVE
	_game.progress = ProgressManager.new()
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(WINDOW)
	root.size = WINDOW
	_game.sync_content_scale()
	await _frames(6)
	_game.endless_run = null
	_game.current_level_id = level
	change_scene_to_file("res://scenes/level.tscn")
	var scene := await _wait_level()
	if scene == null:
		print("LEVEL FAIL")
		quit(1)
		return
	await _wait(1.0)
	await _measure(scene)
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings["orientation"] = saved_orientation
	_game.apply_orientation()
	LevelLoader.deterministic = false
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit(0)

func _wait_level() -> Node:
	for _i in 900:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			for _j in 600:
				await process_frame
				if current_scene.find_child("IntroOverlay", true, false) == null \
						and not current_scene.call("is_dealing") and _j > 30:
					break
			return current_scene
	return null

func _find_mascot(node: Node) -> Node:
	if node.has_method("set_mood") and node.has_method("bubble_active"):
		return node
	for child in node.get_children():
		var found := _find_mascot(child)
		if found != null:
			return found
	return null

func _measure(scene: Node) -> void:
	var mascot := _find_mascot(scene)
	if mascot == null:
		print("MASCOT NOT FOUND")
		return
	# The Mood enum read at runtime (the probe cannot compile against the class: the mascot
	# script uses the Game autoload, which does not exist while a --script runner loads).
	var moods: Dictionary = mascot.get_script().get_script_constant_map().get("Mood", {})
	var idle: int = int(moods.get("IDLE", 0))
	var happy: int = int(moods.get("HAPPY", 1))
	# The rigged hero: the rig runs on IDLE (the perf spike is the return to IDLE).
	mascot.character = "bunny"
	await _frames(10)
	# Warm-up: let the first rig build happen once, as it does in a match.
	mascot.set_mood(happy)
	await _frames(6)
	mascot.set_mood(idle)
	await _frames(10)
	var worst := 0
	var times: Array[int] = []
	for _i in ITERATIONS:
		mascot.set_mood(happy)
		await _frames(6)
		var t0 := Time.get_ticks_usec()
		mascot.set_mood(idle)
		await process_frame
		var dt := Time.get_ticks_usec() - t0
		times.append(dt / 1000)
		worst = maxi(worst, dt)
	print("MOOD IDLE worst frame %.1f ms over %d transitions: %s" % [worst / 1000.0, ITERATIONS, str(times)])
	# Captures at a fixed animation time: the persistent rig and a forced fresh instance (the old
	# behaviour) must render identically.
	await _pause_rig(mascot, 0.0)
	_dump_rig(mascot, "after")
	await _capture(mascot, "after")
	if mascot._rig != null:
		mascot._rig.queue_free()
		mascot._rig = null
		mascot._rig_anim = null
	mascot.set_mood(happy)
	await _frames(3)
	mascot.set_mood(idle)
	await _frames(3)
	await _pause_rig(mascot, 0.0)
	_dump_rig(mascot, "before")
	await _capture(mascot, "before")

func _dump_rig(mascot: Node, tag: String) -> void:
	var rig: Node2D = mascot._rig
	if rig == null:
		print("RIG %s missing" % tag)
		return
	print("RIG %s pos %s scale %s" % [tag, str(rig.position), str(rig.scale)])
	var shown := 0
	var stack: Array[Node] = [rig]
	while not stack.is_empty() and shown < 6:
		var node: Node = stack.pop_back()
		if node is Bone2D:
			print("  bone %s xf %s" % [node.name, str((node as Node2D).get_global_transform())])
			shown += 1
		for child in node.get_children():
			stack.append(child)

func _pause_rig(mascot: Node, at_seconds: float) -> void:
	var rig: Node = mascot._rig
	if rig == null:
		return
	var anim := rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim == null:
		return
	# Let any pending modulate/tint tween finish before the deterministic pose.
	await _frames(30)
	anim.seek(at_seconds, true)
	anim.pause()
	await _frames(2)

func _capture(mascot: Node, tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var scale: Vector2 = root.get_final_transform().get_scale()
	var rect: Rect2 = mascot.get_global_rect()
	var region := Rect2i(Vector2i(rect.position * scale), Vector2i(rect.size * scale))
	region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.size.x > 0 and region.size.y > 0:
		var path := "%s/mascot_idle_%s.png" % [_out, tag]
		image.get_region(region).save_png(path)
		print("SHOT %s %dx%d" % [path, region.size.x, region.size.y])
