extends SceneTree

## W4.4 combo plate check (VRAM follow-up, O-38). Windowed (GPU) only, NOT part of the battery. Opens Level 1
## in 360x640 and 640x360, PT and EN, pops the "COMBO x3" plate over the board centre and saves the frame
## plus a 3x crop of the plate. Run before/after the combo_plate.png import change and compare by eye.
## Usage: godot --path . --script res://tests/capture_combo_plate.gd -- <out_dir_absolute> [prefix]

const SAVE := "user://capture_combo_plate_save.json"
const VIEWS := {"portrait": Vector2i(360, 640), "landscape": Vector2i(640, 360)}

var _game: Node
var _out := ""
var _prefix := "shot"

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(shot_name: String, view: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s/%s_%s.png" % [_out, _prefix, shot_name])
	var box := Rect2i(view.x / 2 - 90, view.y / 2 - 50, 180, 100)
	var crop := img.get_region(box.intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s_%s_crop3x.png" % [_out, _prefix, shot_name])
	print("SHOT ", shot_name)

func _wait_scene(scene_name: String, frames: int = 900) -> Node:
	for i in frames:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_capture_combo_plate"
	_prefix = args[1] if args.size() > 1 else "shot"
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = SAVE
	var failures: Array[String] = []
	for locale in ["pt", "en"]:
		_game.set_locale(locale)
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
			_game.start_level(1, false)
			var level := await _wait_scene("LevelScreen")
			if level == null:
				failures.append("%s %s: level not reached" % [locale, o])
				continue
			await _frames(60)
			var view: Vector2i = VIEWS[o]
			level.call("_show_combo_popup", 3, [Rect2(Vector2(view.x / 2 - 20, view.y / 2 - 20), Vector2(40, 40))])
			await _frames(8)
			await _shot("%s_%s" % [locale, o], view)
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.set_locale("pt")
	for suffix in ["", ".bak", ".corrupt"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	for f in failures:
		printerr("CAPTURE FAIL: " + f)
	print("CAPTURE COMBO PLATE DONE failures=%d" % failures.size())
	quit(1 if not failures.is_empty() else 0)
