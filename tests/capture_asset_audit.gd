extends SceneTree

## Before/after visual evidence for the asset optimization pass. Windowed (GPU) only.
## Usage: godot --path . --script tests/capture_asset_audit.gd -- <out_dir_absolute>

const SAVE := "user://capture_asset_audit_save.json"
const SIZES := {"landscape": Vector2i(1280, 720), "portrait": Vector2i(720, 1280)}

var _game: Node
var _out := ""

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _window(orientation: String) -> void:
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(SIZES[orientation])
	root.size = SIZES[orientation]
	await _frames(4)

func _shot(shot_name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot_name])
	print("SHOT ", shot_name)

func _wait_level():
	for i in 400:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(40)
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_capture"
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	var p := ProgressManager.new()
	for l in range(1, 9):
		p.record_victory(str(l), 3, [])
		p.grant_hero_card(str(l), 3, LevelLoader.hero_card_for_level(str(l)))
	p.mark_seen("l01_cat")
	_game.progress = p
	for o in ["landscape", "portrait"]:
		await _window(o)
		_game.endless_run = null
		change_scene_to_file("res://scenes/main.tscn")
		await _frames(50)
		await _shot("menu_" + o)
		change_scene_to_file("res://scenes/level_select.tscn")
		await _frames(50)
		await _shot("levelselect_" + o)
		_game.open_collection("l05_owl", "menu")
		await _frames(50)
		await _shot("collection_" + o)
		for lv in ["1", "5", "10", "15"]:
			_game.current_level_id = lv
			change_scene_to_file("res://scenes/level.tscn")
			var scene = await _wait_level()
			if scene == null:
				print("LEVEL FAIL ", lv)
				continue
			await _shot("level%s_%s" % [lv, o])
			if lv == "5":
				scene.controller.stars = 3
				scene.call("_show_end", true)
				await create_timer(1.6).timeout
				await _shot("victory_%s_reveal" % o)
				var rv = scene.find_child("HeroCardReveal", true, false)
				if rv != null:
					rv.skip()
					await _frames(6)
					await _shot("victory_%s_final" % o)
					rv.emit_signal("continued")
					await _frames(6)
					await _shot("victory_%s_plain" % o)
			if lv == "10":
				scene.call("_show_end", false)
				await create_timer(1.6).timeout
				await _shot("defeat_%s" % o)
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE AUDIT DONE")
	quit(0)
