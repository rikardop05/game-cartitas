extends SceneTree

# Windowed captures (portrait + landscape) of the F4b locks/orders test Level for visual review,
# saved in docs/qa/locks_orders/. Uses the same in-memory Level as smoke_locks_orders_ui.gd.
# Usage: godot --path . --script res://tests/capture_locks_orders.gd [out_dir]

const VIEWS := [
	{"tag": "portrait", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(1280, 720)},
]
const LocksOrdersLevel := preload("res://tests/locks_orders_level.gd")
const SAVE := "user://capture_locks_orders_save.json"

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_level():
	for i in 900:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/locks_orders"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_path: String = game.save_path
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate()
	game.save_path = SAVE
	LevelLoader.deterministic = true
	game.progress = ProgressManager.new()
	var level_script = load("res://scripts/ui/level_screen.gd")
	level_script.test_level_override = LocksOrdersLevel.build()
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		game.endless_run = null
		game.tutorial_active = false
		game.current_level_id = "23"
		change_scene_to_file("res://scenes/level.tscn")
		var scene = await _wait_level()
		if scene == null:
			print("CAPTURE LOCKS ORDERS FAIL: no LevelScreen for ", view["tag"])
			continue
		for i in 900:
			await process_frame
			if not scene.is_dealing() and scene.find_child("IntroOverlay", true, false) == null:
				break
		await _frames(45)
		for node in scene.find_children("*", "Control", true, false):
			(node as Control).tooltip_text = ""
		if scene.get("_pause_open") == true:
			scene.call("_close_pause")
			await _frames(3)
		var mascot: Node = scene.find_child("Mascot", true, false)
		if mascot != null and mascot.has_method("hide_bubble"):
			mascot.call("hide_bubble", true)
		await _frames(4)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("%s/locks_orders_%s.png" % [out, str(view["tag"])])
		print("SHOT locks_orders_%s %dx%d" % [str(view["tag"]), image.get_width(), image.get_height()])
	LevelLoader.deterministic = false
	level_script.test_level_override = {}
	game.settings = saved_settings
	game.progress = saved_progress
	game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE LOCKS ORDERS DONE")
	quit(0)
