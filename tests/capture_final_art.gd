extends SceneTree

## W4.5: the final art reveal with the real art (data/rewards.json), PT, and that it closes.
## Usage: godot --path . --script res://tests/capture_final_art.gd -- <out_dir>

const VIEWS := [
	{"tag": "740x360", "orientation": "landscape", "window": Vector2i(1480, 720)},
	{"tag": "640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "360x800", "orientation": "portrait", "window": Vector2i(450, 1000)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/final_art"
	DirAccess.make_dir_recursive_absolute(out)
	LoadingScreen._test_minimum_seconds = 0.1
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_path: String = game.save_path
	game.save_path = "user://capture_final_save.json"
	game.progress = ProgressManager.new()
	LevelLoader.deterministic = true
	Localizer.current = "pt"
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rewards.json"))["final_art"]
	var fails := 0
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		game.endless_run = null
		game.current_level_id = "1"
		change_scene_to_file("res://scenes/level.tscn")
		var scene = null
		for i in 600:
			await process_frame
			if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
				await _frames(30)
				scene = current_scene
				break
		if scene == null:
			print("LEVEL FAIL ", view["tag"])
			fails += 1
			continue
		var reveal = scene.call("show_final_art_reveal", rule)
		await _frames(20)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/final_art_%s_pt_mid.png" % [out, view["tag"]])
		await _frames(120)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/final_art_%s_pt.png" % [out, view["tag"]])
		var marked: bool = game.progress.final_art_unlocked.has(str(rule["id"]))
		var btn := reveal.find_child("RevealContinue", true, false) as Button
		var was_finished: bool = reveal.finished
		btn.pressed.emit()
		await _frames(5)
		var closed: bool = not is_instance_valid(reveal) or reveal.is_queued_for_deletion()
		print("VIEW ", view["tag"], " finished=", was_finished, " marked_shown=", marked, " closed=", closed)
		if not (marked and closed):
			fails += 1
		game.progress.final_art_unlocked.clear()
	LevelLoader.deterministic = false
	game.progress = saved_progress
	game.save_path = saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_final_save.json"))
	print("CAPTURE FINAL ART DONE fails=", fails)
	quit(fails)
