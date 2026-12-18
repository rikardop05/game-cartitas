extends SceneTree

## Side-panel layout QA (landscape): the powers column + deck B hugging the Board, and the top-right
## Pause/sound row. Real windows at 1920x1080, 1280x720 and a phone-landscape 2340x1080.
## Usage: godot --path . --script tests/capture_side_panel.gd -- <out_dir_absolute> <before|after>

const SAVE := "user://capture_side_panel_save.json"
const VIEWS := [
	{"tag": "1920x1080", "window": Vector2i(1920, 1080)},
	{"tag": "1280x720", "window": Vector2i(1280, 720)},
	{"tag": "2340x1080", "window": Vector2i(2340, 1080)},
]

var _game: Node
var _out := ""
var _stage := "after"

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _wait_level() -> Node:
	for _i in 900:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			return current_scene
	return null

func _shot(file_name: String) -> Image:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, file_name])
	print("SHOT %s %dx%d" % [file_name, image.get_width(), image.get_height()])
	return image

func _image_scale(image: Image) -> Vector2:
	var design := root.get_visible_rect().size
	return Vector2(float(image.get_width()), float(image.get_height())) / design if design.x > 0.0 else Vector2.ONE

func _save_crop(image: Image, rect: Rect2, file_name: String, pad: float = 3.0) -> void:
	var scale := _image_scale(image)
	var region := Rect2i(
		Vector2i(roundi((rect.position.x - pad) * scale.x), roundi((rect.position.y - pad) * scale.y)),
		Vector2i(roundi((rect.size.x + pad * 2.0) * scale.x), roundi((rect.size.y + pad * 2.0) * scale.y)))
	region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.size.x <= 0 or region.size.y <= 0:
		print("CROP EMPTY ", file_name)
		return
	image.get_region(region).save_png("%s/%s.png" % [_out, file_name])
	print("CROP %s %s %dx%d" % [file_name, str(rect), region.size.x, region.size.y])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "res://docs/qa/side-panel"
	_stage = args[1] if args.size() > 1 else "after"
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate(true)
	_game.save_path = SAVE
	_game.set_locale("pt")
	_game.settings["orientation"] = "landscape"
	for view in VIEWS:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		_game.sync_content_scale()
		await _frames(6)
		var measured := root.get_final_transform().get_scale()
		print("VIEW %s window=%s design=%s measured_scale=%s" % [
			view["tag"], str(DisplayServer.window_get_size()), str(root.get_visible_rect().size), str(measured)])
		await _capture(view)
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings = saved_settings
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE SIDE PANEL DONE ", _stage)
	quit(0)

func _capture(view: Dictionary) -> void:
	_game.progress = ProgressManager.new()
	_game.progress.tutorial_done = true
	_game.endless_run = null
	_game.current_level_id = "1"
	change_scene_to_file("res://scenes/level.tscn")
	var level := await _wait_level()
	if level == null:
		print("LEVEL FAIL ", view["tag"])
		return
	await _frames(40)
	await create_timer(1.2).timeout
	var image := await _shot("%s_level_%s" % [_stage, view["tag"]])
	var powers: Rect2 = level.call("_rect", "powers")
	var deck_b: Rect2 = level.call("_rect", "deck_b")
	var reserve: Rect2 = level.call("_rect", "reserve")
	var side := powers.merge(deck_b).merge(reserve)
	_save_crop(image, side, "%s_side_panel_%s" % [_stage, view["tag"]])
	var sound: Rect2 = level.call("_rect", "sound")
	var gear: Rect2 = level.call("_rect", "gear")
	_save_crop(image, sound.merge(gear), "%s_top_buttons_%s" % [_stage, view["tag"]], 2.0)
	print("RECTS %s powers=%s deck_b=%s reserve=%s sound=%s gear=%s" % [
		view["tag"], str(powers), str(deck_b), str(reserve), str(sound), str(gear)])
