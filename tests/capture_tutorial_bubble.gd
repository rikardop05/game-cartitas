extends SceneTree

## Windowed (GPU) captures of the L1 how-to-play bubble in portrait 360x640 / 360x800 and landscape.
## Usage: godot --path . --script tests/capture_tutorial_bubble.gd -- <out_dir_absolute> <prefix>

const SAVE := "user://capture_tutorial_bubble_save.json"
const VIEWS := [
	{"tag": "portrait640", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "portrait800", "orientation": "portrait", "window": Vector2i(540, 1200)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(960, 540)},
]
const LINES := ["instruction", "mascot_warn_1", "mascot_tip_4"]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/bubble"
	var prefix: String = args[1] if args.size() > 1 else "after"
	DirAccess.make_dir_recursive_absolute(out)
	LoadingScreen._test_minimum_seconds = 0.1
	var game = root.get_node("Game")
	var saved_path: String = game.save_path
	var saved_progress = game.progress
	game.save_path = SAVE
	LevelLoader.deterministic = true
	game.progress = ProgressManager.new()
	game.set_locale("pt")
	game.settings["mascot"] = true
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
				scene = current_scene
				break
		if scene == null:
			print("LEVEL FAIL ", view["tag"])
			continue
		await _frames(60)
		for key in LINES:
			scene.mascot.call("say_text", Localizer.t(key), 30.0, "")
			await _frames(15)
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.save_png("%s/%s_L1_%s_%s.png" % [out, prefix, key, view["tag"]])
			print("SHOT %s_%s_%s" % [prefix, key, view["tag"]])
	LevelLoader.deterministic = false
	game.save_path = saved_path
	game.progress = saved_progress
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE TUTORIAL BUBBLE DONE")
	quit(0)
