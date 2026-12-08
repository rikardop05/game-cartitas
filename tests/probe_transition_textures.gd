extends SceneTree

## Retention fix check (Game._change_scene clears UiHelpers' screen caches). Windowed (GPU) only,
## NOT part of the battery. Walks the real Game transitions and captures the frames where a cleared
## cache could show a missing texture: the loading screen while the Level builds, the Level after it,
## the Hero Card reveal, the reveal still on screen in the frame the Collection is requested, the
## Collection, and the menu after it. Every shot must show complete art (checked by eye).
## Usage: godot --path . --script res://tests/probe_transition_textures.gd -- <out_dir_absolute>

const SAVE := "user://probe_transition_save.json"
const VIEWS := {"portrait": Vector2i(360, 640), "landscape": Vector2i(640, 360)}

var _game: Node
var _out := ""

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot_name])
	print("SHOT ", shot_name)

func _wait_scene(scene_name: String, frames: int = 900) -> Node:
	for i in frames:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_probe_transition"
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = SAVE
	LoadingScreen._test_minimum_seconds = 1.0
	LevelLoader.deterministic = true
	var failures: Array[String] = []
	for o in VIEWS:
		var p := ProgressManager.new()
		p.tutorial_done = true
		_game.progress = p
		_game.settings["orientation"] = o
		_game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(VIEWS[o])
		root.size = VIEWS[o]
		await _frames(6)
		_game.go_to_menu()
		await _wait_scene("MainMenu")
		await _frames(30)
		await _shot("%s_1_menu" % o)
		_game.start_level("1")
		if await _wait_scene("LoadingScreen") == null:
			failures.append("%s: loading screen not shown" % o)
		await _frames(8)
		await _shot("%s_2_loading_early" % o)
		await _frames(30)
		await _shot("%s_3_loading_late" % o)
		var level := await _wait_scene("LevelScreen")
		if level == null:
			failures.append("%s: level not reached" % o)
			continue
		await _frames(60)
		await _shot("%s_4_level" % o)
		level.controller.stars = 3
		level.call("_show_end", true)
		var reveal: Node = null
		for i in 300:
			await process_frame
			reveal = level.find_child("HeroCardReveal", true, false)
			if reveal != null:
				break
		if reveal == null:
			failures.append("%s: reveal did not open" % o)
		else:
			reveal.call("skip")
			await _frames(6)
			await _shot("%s_5_reveal" % o)
		# Same frame as the request: the caches are already cleared, the reveal must still be whole.
		_game.open_collection(str(_game.last_hero_card.get("id", "")), "levels")
		await _shot("%s_6_reveal_during_change" % o)
		if await _wait_scene("CollectionScreen") == null:
			failures.append("%s: collection not reached" % o)
		await _frames(30)
		await _shot("%s_7_collection" % o)
		_game.go_to_menu()
		await _wait_scene("MainMenu")
		await _frames(30)
		await _shot("%s_8_menu_again" % o)
	LoadingScreen._test_minimum_seconds = -1.0
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	for suffix in ["", ".bak", ".corrupt"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	for f in failures:
		printerr("PROBE FAIL: " + f)
	print("PROBE TRANSITION DONE failures=%d" % failures.size())
	quit(1 if not failures.is_empty() else 0)
