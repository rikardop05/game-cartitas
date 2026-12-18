extends SceneTree

## HUD plates QA: the Level's time-left and progress strips plus the sound button (on/off), in
## the real 1920x1080 and 1080x1920 windows, with 3x crops for inspecting the plate middle.
## Usage: godot --path . --script tests/capture_hud_plates.gd -- <out_dir_absolute> <before|after>

const SAVE := "user://capture_hud_plates_save.json"
const VIEWS := [
	{"tag": "landscape_1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "portrait_1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
]
const ZOOM := 3

var _game: Node
var _out := ""
var _stage := "before"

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

func _save_crop(image: Image, control: Control, file_name: String, pad: float = 3.0) -> void:
	if control == null:
		print("CROP MISSING ", file_name)
		return
	var scale := _image_scale(image)
	var rect := control.get_global_rect().grow(pad)
	var region := Rect2i(
		Vector2i(roundi(rect.position.x * scale.x), roundi(rect.position.y * scale.y)),
		Vector2i(roundi(rect.size.x * scale.x), roundi(rect.size.y * scale.y)))
	region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.size.x <= 0 or region.size.y <= 0:
		print("CROP EMPTY ", file_name)
		return
	var crop := image.get_region(region)
	crop.resize(crop.get_width() * ZOOM, crop.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s.png" % [_out, file_name])
	print("CROP %s %s %dx%d zoom=%d" % [file_name, str(control.get_global_rect()), region.size.x, region.size.y, ZOOM])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "res://docs/qa/hud-plates"
	_stage = args[1] if args.size() > 1 else "before"
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate(true)
	_game.save_path = SAVE
	_game.set_locale("pt")
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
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
	print("CAPTURE HUD PLATES DONE ", _stage)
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
	_save_crop(image, level.find_child("StarTimeStrip", true, false) as Control, "%s_star_time_strip_%s" % [_stage, view["tag"]])
	_save_crop(image, level.find_child("LevelProgressStrip", true, false) as Control, "%s_progress_strip_%s" % [_stage, view["tag"]])
	for strip_name in ["StarTimeStrip", "LevelProgressStrip"]:
		var strip := level.find_child(strip_name, true, false) as Control
		if strip == null:
			continue
		for child in strip.get_children():
			var piece := child as TextureRect
			if piece == null:
				continue
			var atlas := piece.texture as AtlasTexture
			print("PIECE %s/%s region=%s drawn=%s" % [strip_name, piece.name,
				str(atlas.region) if atlas != null else "none", str(piece.size)])
	var sound_on := await _shot("%s_level_sound_on_%s" % [_stage, view["tag"]])
	_save_crop(sound_on, level.find_child("SoundButton", true, false) as Control, "%s_sound_on_%s" % [_stage, view["tag"]], 6.0)
	level.call("_on_sound_toggle")
	await _frames(8)
	var sound_off := await _shot("%s_level_sound_off_%s" % [_stage, view["tag"]])
	_save_crop(sound_off, level.find_child("SoundButton", true, false) as Control, "%s_sound_off_%s" % [_stage, view["tag"]], 6.0)
	level.call("_on_sound_toggle")
	await _frames(4)
