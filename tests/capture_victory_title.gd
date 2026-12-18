extends SceneTree

## Victory-title centring QA: the visible (alpha ink) centre of the VICTORY plaque against the
## centre of the board panel that holds the stars and the Continue/Retry/Quit buttons. Landscape at
## 1920x1080, 1280x720 and 2340x1080; portrait at 1080x1920 proves the portrait layout is unchanged.
## Usage: godot --path . --script tests/capture_victory_title.gd -- <out_dir_absolute> <before|after>

const SAVE := "user://capture_victory_title_save.json"
const VIEWS := [
	{"tag": "1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "1280x720", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "2340x1080", "orientation": "landscape", "window": Vector2i(2340, 1080)},
	{"tag": "1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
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

func _save_crop(image: Image, rect: Rect2, file_name: String, pad: float = 4.0) -> void:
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
	_out = args[0] if args.size() > 0 else "res://docs/qa/victory-title"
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
	print("CAPTURE VICTORY TITLE DONE ", _stage)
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
	await _frames(30)
	level.controller.stars = 3
	level.call("_show_end", true)
	await _frames(30)
	var title := level.find_child("VictoryTitle", true, false) as TextureRect
	var stars := level.find_child("VictoryStars", true, false) as Control
	var panel := level.find_child("VictoryPanel", true, false) as Control
	if title == null or panel == null:
		print("TITLE FAIL ", view["tag"])
		return
	var title_center := _ink_center_x(level, title)
	var panel_center := panel.get_global_rect().get_center().x
	var stars_center := stars.get_global_rect().get_center().x if stars != null else panel_center
	var scale := root.get_final_transform().get_scale().x
	print("DELTA %s title_ink_center=%.2f panel_center=%.2f stars_center=%.2f design_delta=%.2f physical_delta=%.2f scale=%.2f" % [
		view["tag"], title_center, panel_center, stars_center, title_center - panel_center,
		(title_center - panel_center) * scale, scale])
	var image := await _shot("%s_victory_%s" % [_stage, view["tag"]])
	await _measure_ink_pixels(title, panel, image, view["tag"])
	# The comparison crop is anchored on the PANEL centre, not on the title: a crop that follows
	# the title would hide exactly the move it is meant to show.
	var title_rect := title.get_global_rect()
	var panel_rect := panel.get_global_rect()
	var window := Rect2(
		Vector2(panel_rect.get_center().x - title_rect.size.x * 0.55, title_rect.position.y),
		Vector2(title_rect.size.x * 1.1, panel_rect.end.y - title_rect.position.y))
	_save_crop(image, window, "%s_victory_window_%s" % [_stage, view["tag"]])

## Non-circular check: the title's real ink centre from the pixels (screenshot with the title
## minus the same screenshot with it hidden), against the panel centre, in physical px.
func _measure_ink_pixels(title: Control, panel: Control, with_title: Image, tag: String) -> void:
	title.visible = false
	await _frames(2)
	await RenderingServer.frame_post_draw
	var without := root.get_texture().get_image()
	title.visible = true
	await _frames(2)
	if without == null or without.is_empty():
		print("PIXEL_DELTA %s unavailable" % tag)
		return
	var scale := _image_scale(with_title)
	# Only inside the title's own rect (no pad) and with a high threshold: the faint halo and
	# anything animating around it would otherwise pollute the measured centre.
	var region := Rect2i(Vector2i(title.get_global_rect().position * scale),
		Vector2i(title.get_global_rect().size * scale))
	region = region.intersection(Rect2i(Vector2i.ZERO, with_title.get_size()))
	var sum := 0.0
	var n := 0
	var min_x := region.end.x
	var max_x := region.position.x
	var bins := 24
	var bin_w := maxi(1, region.size.x / bins)
	var profile := PackedFloat64Array()
	profile.resize(bins)
	for y in range(region.position.y, region.end.y, 2):
		for x in range(region.position.x, region.end.x, 2):
			var a := with_title.get_pixel(x, y)
			var b := without.get_pixel(x, y)
			var d := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			if d > 0.25:
				sum += float(x)
				n += 1
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
				profile[mini(bins - 1, (x - region.position.x) / bin_w)] += d
	if n == 0:
		print("PIXEL_DELTA %s no ink found" % tag)
		return
	var ink_center := sum / float(n)
	var bbox_center := (float(min_x) + float(max_x)) * 0.5
	var panel_center := panel.get_global_rect().get_center().x * scale.x
	print("PIXEL_DELTA %s ink_mass_center=%.1f ink_bbox=%d..%d center=%.1f panel_px_center=%.1f | mass_delta=%.1f px bbox_delta=%.1f px (n=%d)" % [
		tag, ink_center, min_x, max_x, bbox_center, panel_center,
		ink_center - panel_center, bbox_center - panel_center, n])
	print("PIXEL_PROFILE %s %s" % [tag, str(profile)])

## Centre of the title's visible ink (the PNG has asymmetric transparent margins).
func _ink_center_x(level: Node, title: TextureRect) -> float:
	var rect := title.get_global_rect()
	if title.texture == null:
		return rect.get_center().x
	var ink: Rect2 = level.call("_fx_optical_rect", title.texture)
	var ratio := (ink.position.x + ink.size.x * 0.5) / maxf(1.0, float(title.texture.get_width()))
	return rect.position.x + rect.size.x * ratio
