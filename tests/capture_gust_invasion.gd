extends SceneTree

# Windowed captures (portrait + landscape) of the F5b gust/invasion test Level for visual review,
# saved in docs/qa/gust_invasion/. Drives 3 card plays so the state shows: the gust counter (1,
# pulsing next), the Deck B invasion warning, and the first invader landed on top of the board.
# Usage: godot --path . --script res://tests/capture_gust_invasion.gd [out_dir]

const VIEWS := [
	{"tag": "portrait", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(1280, 720)},
]
const GustInvasionLevel := preload("res://tests/gust_invasion_level.gd")
const SAVE := "user://capture_gust_invasion_save.json"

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

func _wait_until(predicate: Callable) -> bool:
	for i in 900:
		if predicate.call():
			return true
		await process_frame
	return false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/gust_invasion"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_path: String = game.save_path
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate()
	game.save_path = SAVE
	LevelLoader.deterministic = true
	game.progress = ProgressManager.new()
	var level_script = load("res://scripts/ui/level_screen.gd")
	level_script.test_level_override = GustInvasionLevel.build()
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
		game.current_level_id = "28"
		change_scene_to_file("res://scenes/level.tscn")
		var scene = await _wait_level()
		if scene == null:
			print("CAPTURE GUST INVASION FAIL: no LevelScreen for ", view["tag"])
			continue
		await _wait_until(func(): return not scene.is_dealing() and scene.find_child("IntroOverlay", true, false) == null)
		await _frames(20)
		scene.call("_on_card", "cat1")
		await _frames(30)
		scene.call("_on_card", "wolf1")
		await _wait_until(func():
			return int(scene.get("invasion_landings")) >= 1 and scene.get("_deal_nodes").is_empty())
		await _frames(25)
		scene.call("_on_card", "gem1")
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
		image.save_png("%s/gust_invasion_%s.png" % [out, str(view["tag"])])
		print("SHOT gust_invasion_%s %dx%d" % [str(view["tag"]), image.get_width(), image.get_height()])
	LevelLoader.deterministic = false
	level_script.test_level_override = {}
	game.settings = saved_settings
	game.progress = saved_progress
	game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE GUST INVASION DONE")
	quit(0)
