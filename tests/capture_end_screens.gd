extends SceneTree

## Windowed (GPU) captures of the end-of-level screens (defeat and victory) in portrait 16:9
## (360x640 design), portrait 20:9 (360x800 design) and landscape (640x360).
## Usage: godot --path . --script tests/capture_end_screens.gd -- <out_dir_absolute> <prefix>

const SAVE := "user://capture_end_screens_save.json"
const VIEWS := [
	{"tag": "portrait640", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "portrait800", "orientation": "portrait", "window": Vector2i(540, 1200)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(960, 540)},
]
const LEVELS := ["1", "8"]

var _game: Node
var _out := ""
var _prefix := "after"

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(shot_name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s_%s.png" % [_out, _prefix, shot_name])
	print("SHOT %s_%s %dx%d" % [_prefix, shot_name, image.get_width(), image.get_height()])

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(30)
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_audit/end"
	_prefix = args[1] if args.size() > 1 else "after"
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	_game.progress = ProgressManager.new()
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
		_game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		for lv in LEVELS:
			# victory = 3 stars (+ Hero Card); victory_1 / victory_2 are the dimmed-star cases.
			var results := ["defeat", "victory"]
			if lv == "1":
				results.append_array(["victory_1", "victory_2"])
			for result in results:
				_game.endless_run = null
				_game.current_level_id = lv
				change_scene_to_file("res://scenes/level.tscn")
				var scene = await _wait_level()
				if scene == null:
					print("LEVEL FAIL ", lv, " ", view["tag"])
					continue
				var won: bool = result.begins_with("victory")
				if won:
					scene.controller.stars = int(result.get_slice("_", 1)) if "_" in result else 3
				scene.call("_show_end", won)
				# The Hero Card reveal enters ~0.8 s after the victory plaque; capture both moments.
				await _frames(40)
				await _shot("L%s_%s_%s" % [lv, result, view["tag"]])
				if result == "victory" and scene.find_child("HeroCardReveal", true, false) == null:
					await create_timer(1.6).timeout
				if result == "victory" and scene.find_child("HeroCardReveal", true, false) != null:
					await create_timer(2.5).timeout
					await _shot("L%s_%s_%s_herocard" % [lv, result, view["tag"]])
		# The Endless round-cleared panel shares the victory composition.
		_game.endless_run = EndlessRun.new()
		change_scene_to_file("res://scenes/level.tscn")
		var endless_scene = await _wait_level()
		if endless_scene != null:
			endless_scene.call("_show_end", true)
			await _frames(40)
			await _shot("endless_victory_%s" % view["tag"])
		_game.endless_run = null
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE END SCREENS DONE")
	quit(0)
