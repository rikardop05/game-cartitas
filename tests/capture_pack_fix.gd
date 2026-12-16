extends SceneTree

## Packaging regression capture for the frame-alpha asset path.
## Usage: godot --path . --script res://tests/capture_pack_fix.gd -- [out_dir]

const WINDOW_SIZE := Vector2i(1920, 1080)
const LEVEL := "8"
const TARGET_ZONE_CARDS := 6
const FROZEN_TIME := 1.25
const ZONE_FOV := 10.0
const ZONE_SWAY := 4.0
const ZONE_SWAY_SPEED := 1.4
const CARD_SIZE := 512
const APPROVED_CAT_GAP := 12
const SAVE_PATH := "user://capture_pack_fix_save.json"
const APPROVED_CAT := "res://docs/qa/card-3d/round7/rest_cat_flat_vs_3d.png"
const APPROVED_ZONE := "res://docs/qa/perf/holo_match/zone_static2d_2x.png"

var _out := ""
var _renderer: Node
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path(args[0] if not args.is_empty() else "res://docs/qa/perf/pack_fix")
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	_game = root.get_node_or_null("Game")
	if _renderer == null or _game == null or not _renderer.call("can_render"):
		printerr("PACK FIX FAIL: a real-window CardRender3D renderer is required")
		quit(1)
		return
	await _renderer.call("prewarm_all")
	await _configure_window()
	await _capture_rest_cat()
	await _capture_zone()
	quit(0)

func _configure_window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(WINDOW_SIZE)
	root.size = WINDOW_SIZE
	Engine.max_fps = 60
	await _frames(8)

func _capture_rest_cat() -> void:
	var old_scene := current_scene
	if old_scene != null:
		old_scene.queue_free()
		await process_frame
	var screen := Control.new()
	screen.name = "PackFixCatRest"
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(screen)
	current_scene = screen
	var background := ColorRect.new()
	background.color = Color("#1b1e2a")
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(background)
	var texture := _renderer.call("static_texture", "cat") as Texture2D
	var image := texture.get_image()
	image.save_png("%s/rest_cat_3d_512.png" % _out)
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.size = Vector2(512.0, 512.0)
	art.position = (Vector2(WINDOW_SIZE) - art.size) * 0.5
	screen.add_child(art)
	await _frames(2)
	var capture := await _capture_image()
	_save_image(capture, "rest_cat_1920x1080.png")
	var approved := _load_image(APPROVED_CAT)
	if approved == null:
		printerr("PACK FIX FAIL: approved cat capture is missing")
		return
	var approved_3d := approved.get_region(Rect2i(CARD_SIZE + APPROVED_CAT_GAP, 0, CARD_SIZE, CARD_SIZE))
	_save_image(_side_by_side(approved_3d, image), "rest_cat_approved_vs_current_2x.png")
	var stats := _measure_diff(approved_3d, image)
	_write_text("rest_cat_diff.txt", "approved=round7/rest_cat_flat_vs_3d.png 3D image at x=%d\ncurrent=rest_cat_3d_512.png\nopaque_mean_rgb_diff_percent=%.6f\nopaque_max_channel_diff_percent=%.6f\nmean_alpha_diff=%.8f\nmax_alpha_diff=%.8f\n" % [CARD_SIZE + APPROVED_CAT_GAP, float(stats["mean"]), float(stats["max"]), float(stats["alpha_mean"]), float(stats["alpha_max"])])
	print("PACK FIX CAT opaque_mean_diff=%.6f%% max=%.6f%% alpha_mean=%.8f max=%.8f" % [float(stats["mean"]), float(stats["max"]), float(stats["alpha_mean"]), float(stats["alpha_max"])])

func _capture_zone() -> void:
	var old_save_path: String = _game.save_path
	var old_progress = _game.progress
	var old_orientation: String = _game.settings.get("orientation", "portrait")
	var old_gyro: bool = _game.gyro_parallax_enabled()
	_game.save_path = SAVE_PATH
	_game.progress = ProgressManager.new()
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	_game.sync_content_scale()
	_game.set_gyro_parallax_enabled(false)
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.current_level_id = LEVEL
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level()
	if scene == null:
		printerr("PACK FIX FAIL: level %s did not settle" % LEVEL)
		return
	await _keep_focus(scene)
	_park_mouse()
	scene.call("_juice_end_now")
	await _ensure_active(scene)
	await _fill_zone(scene, TARGET_ZONE_CARDS)
	if scene.controller.zone.size() != TARGET_ZONE_CARDS:
		printerr("PACK FIX FAIL: could not fill the six-card Zone")
		return
	var zone_nodes: Dictionary = scene.get("_zone_nodes")
	var pixel_scale := Vector2(DisplayServer.window_get_size()) / root.get_visible_rect().size
	var rects: Array[Rect2] = []
	for zone_card in scene.controller.zone.cards:
		var node := zone_nodes.get("card:%s" % str(zone_card.id)) as Control
		if node == null:
			continue
		var art := scene.call("_juice_art_of", node) as TextureRect
		if art == null or not art.material is ShaderMaterial:
			continue
		var mat := art.material as ShaderMaterial
		var face := str(art.get_meta("face_kind", ""))
		var mask := _renderer.call("paper_mask_texture", face) as Texture2D
		mat.set_shader_parameter("holo_strength", 0.0)
		mat.set_shader_parameter("paper_holo_strength", 0.0)
		mat.set_shader_parameter("effect_time_override", FROZEN_TIME)
		mat.set_shader_parameter("fov", ZONE_FOV)
		mat.set_shader_parameter("sway_amount", ZONE_SWAY)
		mat.set_shader_parameter("sway_speed", ZONE_SWAY_SPEED)
		mat.set_shader_parameter("sway_phase", float(str(zone_card.id).hash() % 628) / 100.0)
		mat.set_shader_parameter("sway_axis_sign", Vector2.ONE)
		if mask != null:
			mat.set_shader_parameter("paper_mask_tex", mask)
		rects.append(_pixel_rect(node, pixel_scale))
	if rects.size() != TARGET_ZONE_CARDS:
		printerr("PACK FIX FAIL: six Zone card materials were not found")
		return
	await _frames(3)
	var current_full := await _capture_image()
	_save_image(current_full, "zone_6_1920x1080.png")
	var zone_rect := _merge_rects(rects)
	var current_strip := _crop_scaled(current_full, zone_rect, 2)
	_save_image(current_strip, "zone_6_current_2x.png")
	var approved_zone := _load_image(APPROVED_ZONE)
	if approved_zone != null:
		var comparison_size := Vector2i(current_strip.get_width(), current_strip.get_height())
		approved_zone.resize(comparison_size.x, comparison_size.y, Image.INTERPOLATE_NEAREST)
		_save_image(_side_by_side(approved_zone, current_strip), "zone_6_approved_vs_current_2x.png")
		var stats := _measure_diff(approved_zone, current_strip)
		_write_text("zone_6_diff.txt", "approved=holo_match/zone_static2d_2x.png\ncurrent=zone_6_current_2x.png\nTIME=%.2f; holo_strength=0; sway=%.1f; FOV=%.1f\nmean_rgb_diff_percent=%.6f\nmax_channel_diff_percent=%.6f\npixels_over_1_percent=%d of %d\n" % [FROZEN_TIME, ZONE_SWAY, ZONE_FOV, float(stats["mean"]), float(stats["max"]), int(stats["pixels_over_1"]), int(stats["pixels"])])
		print("PACK FIX ZONE mean_diff=%.6f%% max=%.6f%% pixels_gt1pct=%d/%d" % [float(stats["mean"]), float(stats["max"]), int(stats["pixels_over_1"]), int(stats["pixels"])])
	else:
		printerr("PACK FIX WARNING: approved Zone strip is missing")
	LevelLoader.deterministic = false
	_game.set_gyro_parallax_enabled(old_gyro)
	_game.save_path = old_save_path
	_game.progress = old_progress
	_game.settings["orientation"] = old_orientation
	_game.apply_orientation()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			for j in 600:
				await process_frame
				if current_scene.find_child("IntroOverlay", true, false) == null \
						and not current_scene.call("is_dealing") and j > 30:
					break
			return current_scene
	return null

func _fill_zone(scene: Node, target_count: int) -> void:
	var used_types: Dictionary = {}
	while scene.controller.zone.size() < target_count:
		await _ensure_active(scene)
		var card: Variant = _next_distinct_legal_card(scene.controller, used_types)
		if card == null:
			return
		used_types[card.type] = true
		scene.call("_on_card", card.id)
		await _wait(0.85)
		_park_mouse()
	await _wait(0.5)

func _next_distinct_legal_card(controller: Variant, used_types: Dictionary) -> Variant:
	for action in controller.get_legal_actions():
		if str(action.get("action", "")) != "select_card":
			continue
		var card = controller.board.get_card(str(action.get("card_id", "")))
		if card != null and not used_types.has(card.type):
			return card
	return null

func _ensure_active(scene: Node) -> void:
	await _keep_focus(scene)
	if scene.get("_pause_open") == true:
		scene.call("_close_pause")
	if scene.controller != null and scene.controller.status == GameController.Status.PAUSED:
		scene.controller.resume()
	await _frames(2)

func _keep_focus(scene: Node) -> void:
	if not DisplayServer.window_is_focused():
		DisplayServer.window_move_to_foreground()
		var end := Time.get_ticks_msec() + 3000
		while not DisplayServer.window_is_focused() and Time.get_ticks_msec() < end:
			await process_frame
	if scene.has_method("_close_pause") and scene.get("_pause_open") == true:
		scene.call("_close_pause")
		await process_frame

func _park_mouse() -> void:
	var target := Vector2(4.0, root.size.y - 4.0)
	Input.warp_mouse(target)
	var motion := InputEventMouseMotion.new()
	motion.position = target
	motion.global_position = target
	Input.parse_input_event(motion)

func _pixel_rect(control: Control, pixel_scale: Vector2) -> Rect2:
	var viewport_rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	return Rect2(viewport_rect.position * pixel_scale, viewport_rect.size * pixel_scale)

func _merge_rects(rects: Array[Rect2]) -> Rect2:
	var bounds := rects[0]
	for index in range(1, rects.size()):
		bounds = bounds.merge(rects[index])
	return bounds

func _crop_scaled(source: Image, rect: Rect2, scale: int) -> Image:
	var integer_rect := Rect2i(Vector2i(floori(rect.position.x), floori(rect.position.y)),
		Vector2i(ceili(rect.size.x), ceili(rect.size.y)))
	var clipped := Rect2i(Vector2i.ZERO, source.get_size()).intersection(integer_rect)
	var crop := source.get_region(clipped)
	crop.resize(crop.get_width() * scale, crop.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return crop

func _side_by_side(left: Image, right: Image) -> Image:
	var result := Image.create(left.get_width() + right.get_width(), maxi(left.get_height(), right.get_height()), false, Image.FORMAT_RGBA8)
	result.blit_rect(left, Rect2i(Vector2i.ZERO, left.get_size()), Vector2i.ZERO)
	result.blit_rect(right, Rect2i(Vector2i.ZERO, right.get_size()), Vector2i(left.get_width(), 0))
	return result

func _measure_diff(left: Image, right: Image) -> Dictionary:
	var sample_right := right
	if left.get_size() != right.get_size():
		sample_right = right.duplicate() as Image
		sample_right.resize(left.get_width(), left.get_height(), Image.INTERPOLATE_BILINEAR)
	var total := 0.0
	var maximum := 0.0
	var values := 0
	var pixels_over_1 := 0
	var alpha_total := 0.0
	var alpha_maximum := 0.0
	for y in left.get_height():
		for x in left.get_width():
			var a := left.get_pixel(x, y)
			var b := sample_right.get_pixel(x, y)
			var alpha_diff := absf(a.a - b.a)
			alpha_total += alpha_diff
			alpha_maximum = maxf(alpha_maximum, alpha_diff)
			var pixel_maximum := maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
			if pixel_maximum * 100.0 > 1.0:
				pixels_over_1 += 1
			if minf(a.a, b.a) < 0.98:
				continue
			for channel_diff in [absf(a.r - b.r), absf(a.g - b.g), absf(a.b - b.b)]:
				total += channel_diff
				maximum = maxf(maximum, channel_diff)
				values += 1
	return {
		"mean": total * 100.0 / maxf(1.0, float(values)),
		"max": maximum * 100.0,
		"pixels_over_1": pixels_over_1,
		"pixels": left.get_width() * left.get_height(),
		"alpha_mean": alpha_total / maxf(1.0, float(left.get_width() * left.get_height())),
		"alpha_max": alpha_maximum,
	}

func _load_image(path: String) -> Image:
	var image := Image.new()
	var error := image.load(ProjectSettings.globalize_path(path))
	return image if error == OK else null

func _capture_image() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _save_image(image: Image, name: String) -> void:
	var path := "%s/%s" % [_out, name]
	var error := image.save_png(path)
	print("PACK FIX SHOT %s %dx%d error=%d" % [path, image.get_width(), image.get_height(), error])

func _write_text(name: String, value: String) -> void:
	var file := FileAccess.open("%s/%s" % [_out, name], FileAccess.WRITE)
	if file != null:
		file.store_string(value)
		file.close()

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
