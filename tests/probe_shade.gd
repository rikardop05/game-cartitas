extends SceneTree

# Probe: BoardShade rect vs BoardFrame rect at several window sizes (landscape and portrait).
const SIZES := [Vector2i(640, 360), Vector2i(720, 360), Vector2i(740, 360), Vector2i(780, 360), Vector2i(840, 360), Vector2i(640, 480), Vector2i(360, 640), Vector2i(360, 800)]

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	var game = root.get_node("Game")
	game.save_path = "user://probe_shade_save.json"
	for size in SIZES:
		game.settings["orientation"] = "landscape" if size.x > size.y else "portrait"
		game.apply_orientation()
		root.size = size
		for i in 3:
			await process_frame
		game.endless_run = null
		game.current_level_id = "6"
		change_scene_to_file("res://scenes/level.tscn")
		var scene = null
		for i in 600:
			await process_frame
			if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
				scene = current_scene
				break
		for i in 20:
			await process_frame
		var frame := scene.find_child("BoardFrame", true, false) as Control
		var shade := frame.find_child("BoardShade", true, false) as Control
		print("PROBE %s frame=%s shade_local=%s inner=%s" % [size, frame.size, Rect2(shade.position, shade.size), frame.get_meta("inner_rect")])
	quit(0)
