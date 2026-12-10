extends SceneTree

## QA W0.3 (Lupa): portrait map at 20:9 (360x800) and Note9 18.5:9 (360x740), fresh save vs progress
## up to Level 5. Run with a throwaway APPDATA so the real save is untouched:
##   APPDATA=<tmp> godot --path . --script docs/qa/w0/capture_map_w03.gd -- <out_dir>

const VIEWS := [
	{"tag": "360x800", "window": Vector2i(540, 1200)},
	{"tag": "360x740", "window": Vector2i(540, 1110)},
	{"tag": "360x640", "window": Vector2i(540, 960)},
]
const SAVES := [
	{"tag": "fresh", "completed": 0},
	{"tag": "progress5", "completed": 4},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/w0"
	var game = root.get_node("Game")
	game.save_path = "user://qa_w03_throwaway.json"
	game.settings["orientation"] = "portrait"
	game.apply_orientation()
	for save in SAVES:
		game.progress = ProgressManager.new()
		for level_id in range(1, int(save["completed"]) + 1):
			game.progress.levels[str(level_id)] = {"completed": true, "stars": 3}
		game.progress.unlocked_level = int(save["completed"]) + 1
		for view in VIEWS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(view["window"])
			root.size = view["window"]
			await _frames(4)
			var scene := (load("res://scenes/level_select.tscn") as PackedScene).instantiate()
			root.add_child(scene)
			await _frames(20)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/pc_map_portrait_%s_%s.png" % [out, view["tag"], save["tag"]])
			scene.queue_free()
			await process_frame
	quit(0)
