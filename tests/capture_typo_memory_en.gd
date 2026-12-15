extends SceneTree

## Typography evidence for the Memory screen in English, portrait + landscape.
## Windowed GPU capture (root.get_texture() is unavailable in headless mode).
## Usage: godot --path . --script res://tests/capture_typo_memory_en.gd -- <out_dir>

const VIEWS := [
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
]
const CAPTURE_SEED := 20261214
const SAVE := "user://capture_typo_memory_save.json"

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/typography/audit"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_settings: Dictionary = game.settings.duplicate()
	var saved_progress = game.progress
	var saved_path: String = game.save_path
	game.save_path = SAVE
	game.progress = ProgressManager.new()
	game.set_locale("en")
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		for table in [1, 5]:
			var scene := (load("res://scenes/memory.tscn") as PackedScene).instantiate()
			root.add_child(scene)
			await _frames(5)
			scene.call("start_table", table, CAPTURE_SEED)
			await _frames(30)
			var mascot: Node = scene.find_child("Mascot", true, false)
			if mascot != null and mascot.has_method("hide_bubble"):
				mascot.call("hide_bubble", true)
			await RenderingServer.frame_post_draw
			var path := "%s/typo_memory_en_table%d_%s.png" % [out, table, view["tag"]]
			root.get_texture().get_image().save_png(path)
			print("SHOT ", path)
			scene.queue_free()
			await process_frame
	game.settings = saved_settings
	game.progress = saved_progress
	game.save_path = saved_path
	game.set_locale("pt")
	for suffix in ["", ".bak", ".corrupt"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	quit(0)
