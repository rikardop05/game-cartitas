extends SceneTree

## Back-arrow shadow check (W3.1 follow-up). Windowed (GPU) only, NOT part of the battery. Opens Level 1
## in 360x640 and 640x360, PT and EN, and saves the full frame plus a 4x crop of the HUD's top-left corner
## (where the BackButton and its drop shadow live). Run before/after the UiHelpers._editable_image fix.
## Usage: godot --path . --script res://tests/capture_level_hud_back.gd -- <out_dir_absolute> [prefix]

const SAVE := "user://capture_level_hud_back_save.json"
const VIEWS := {"portrait": Vector2i(360, 640), "landscape": Vector2i(640, 360)}

var _game: Node
var _out := ""
var _prefix := "shot"

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s/%s_%s.png" % [_out, _prefix, shot_name])
	var crop := img.get_region(Rect2i(0, 0, mini(120, img.get_width()), mini(80, img.get_height())))
	crop.resize(crop.get_width() * 4, crop.get_height() * 4, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s_%s_crop4x.png" % [_out, _prefix, shot_name])
	print("SHOT ", shot_name)

func _wait_scene(scene_name: String, frames: int = 900) -> Node:
	for i in frames:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_capture_level_hud_back"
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
			await _shot("%s_%s" % [locale, o])
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.set_locale("pt")
	for suffix in ["", ".bak", ".corrupt"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	for f in failures:
		printerr("CAPTURE FAIL: " + f)
	print("CAPTURE LEVEL HUD DONE failures=%d" % failures.size())
	quit(1 if not failures.is_empty() else 0)
