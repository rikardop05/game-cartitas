extends SceneTree

## Captures the same frozen six-card Zone before and after the paper-mask bake.
## Usage: godot --path . --script res://tests/capture_zone_mask_bake_ab.gd -- [out_dir] landscape|portrait before|after

const LEVEL := "8"
const TARGET_ZONE_CARDS := 6
const TIME_FREEZE := 1.25
const ZONE_FOV := 10.0
const SAVE_PATH := "user://capture_zone_mask_bake_ab_save.json"

var _out := ""
var _orientation := "landscape"
var _phase := "before"
var _window_size := Vector2i(1920, 1080)
var _renderer: Node
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path(str(args[0]) if not args.is_empty() else "res://docs/qa/perf/loading_stall/masks")
	_orientation = str(args[1]) if args.size() > 1 else "landscape"
	_phase = str(args[2]) if args.size() > 2 else "before"
	_window_size = Vector2i(1080, 1920) if _orientation == "portrait" else Vector2i(1920, 1080)
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	_game = root.get_node_or_null("Game")
	if _renderer == null or _game == null or not _renderer.call("can_render"):
		printerr("MASK A/B FAIL: windowed CardRender3D renderer required")
		quit(1)
		return
	await _renderer.call("prewarm_all")
	await _configure_window()
	var old_save_path: String = _game.save_path
	var old_progress = _game.progress
	var old_orientation: String = _game.settings.get("orientation", "portrait")
	var old_gyro: bool = _game.gyro_parallax_enabled()
	_game.save_path = SAVE_PATH
	_game.progress = ProgressManager.new()
	_game.set_gyro_parallax_enabled(false)
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.current_level_id = LEVEL
	change_scene_to_file("res://scenes/level.tscn")
	var scene: Node = await _wait_level()
	if scene == null:
		printerr("MASK A/B FAIL: LevelScreen did not settle")
		quit(1)
		return
	await _keep_focus(scene)
	_park_mouse()
	scene.call("_juice_end_now")
	await _ensure_active(scene)
	await _fill_zone(scene)
	if scene.controller.zone.size() != TARGET_ZONE_CARDS:
		printerr("MASK A/B FAIL: Zone has %d cards" % scene.controller.zone.size())
		quit(1)
		return
	var entries := _configure_zone_cards(scene)
	if entries.size() != TARGET_ZONE_CARDS:
		printerr("MASK A/B FAIL: configured %d of %d Zone cards" % [entries.size(), TARGET_ZONE_CARDS])
		quit(1)
		return
	await _frames(3)
	var screenshot := await _capture(scene)
	var rect := _cards_rect(entries)
	var crop := _crop_scaled(screenshot, rect, 2)
	var tag := "1920x1080" if _orientation == "landscape" else "1080x1920"
	var source_path := _out.path_join("zone_%s_%s.png" % [_phase, tag])
	var save_error := crop.save_png(source_path)
	print("MASK A/B SHOT phase=%s orientation=%s size=%s path=%s error=%d" % [
		_phase, _orientation, str(crop.get_size()), source_path, save_error])
	if save_error == OK and _phase == "after":
		_compose_ab(tag, source_path)
	LevelLoader.deterministic = false
	_game.set_gyro_parallax_enabled(old_gyro)
	_game.save_path = old_save_path
	_game.progress = old_progress
	_game.settings["orientation"] = old_orientation
	_game.apply_orientation()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	quit(0)

func _configure_window() -> void:
	_game.settings["orientation"] = _orientation
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(_window_size)
	root.size = _window_size
	_game.sync_content_scale()
	Engine.max_fps = 60
	_park_mouse()
	await _frames(8)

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

func _fill_zone(scene: Node) -> void:
	var used_types: Dictionary = {}
	while scene.controller.zone.size() < TARGET_ZONE_CARDS:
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

func _configure_zone_cards(scene: Node) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var zone_nodes: Dictionary = scene.get("_zone_nodes")
	var pixel_scale := Vector2(DisplayServer.window_get_size()) / root.get_visible_rect().size
	for zone_card in scene.controller.zone.cards:
		var node := zone_nodes.get("card:%s" % str(zone_card.id)) as Control
		if node == null:
			continue
		var art := scene.call("_juice_art_of", node) as TextureRect
		if art == null or not art.material is ShaderMaterial:
			continue
		var mat := art.material as ShaderMaterial
		var face := str(art.get_meta("face_kind", ""))
		var mask: Texture2D
		if _phase == "before":
			mask = _renderer.call("_build_paper_mask", face) as Texture2D
		else:
			mask = _renderer.call("paper_mask_texture", face) as Texture2D
		if mask == null:
			continue
		var phase := float(str(zone_card.id).hash() % 628) / 100.0
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mat.set_shader_parameter("paper_mask_tex", mask)
		mat.set_shader_parameter("fov", ZONE_FOV)
		mat.set_shader_parameter("sway_amount", 4.0)
		mat.set_shader_parameter("sway_phase", phase)
		mat.set_shader_parameter("sway_speed", 1.4)
		mat.set_shader_parameter("holo_strength", 0.0)
		mat.set_shader_parameter("paper_holo_strength", 1.0)
		mat.set_shader_parameter("paper_holo_band_speed", 0.45)
		mat.set_shader_parameter("effect_time_override", TIME_FREEZE)
		entries.append({"node": node, "rect": _pixel_rect(node, pixel_scale)})
	return entries

func _compose_ab(tag: String, after_path: String) -> void:
	var before_path := _out.path_join("zone_before_%s.png" % tag)
	var before := Image.load_from_file(before_path)
	var after := Image.load_from_file(after_path)
	if before == null or after == null or before.is_empty() or after.is_empty() or before.get_size() != after.get_size():
		printerr("MASK A/B FAIL: before/after crops are unavailable or have different sizes")
		return
	var difference := Image.create(before.get_width(), before.get_height(), false, Image.FORMAT_RGBA8)
	var total_delta := 0.0
	var max_delta := 0.0
	var changed_pixels := 0
	for y in before.get_height():
		for x in before.get_width():
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			var delta := (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0
			total_delta += delta
			max_delta = maxf(max_delta, delta)
			if delta > 0.0:
				changed_pixels += 1
			difference.set_pixel(x, y, Color(minf(1.0, delta * 12.0), minf(1.0, delta * 12.0), minf(1.0, delta * 12.0), 1.0))
	var composite := Image.create(before.get_width() * 3, before.get_height(), false, Image.FORMAT_RGBA8)
	composite.blit_rect(before, Rect2i(Vector2i.ZERO, before.get_size()), Vector2i.ZERO)
	composite.blit_rect(after, Rect2i(Vector2i.ZERO, after.get_size()), Vector2i(before.get_width(), 0))
	composite.blit_rect(difference, Rect2i(Vector2i.ZERO, difference.get_size()), Vector2i(before.get_width() * 2, 0))
	var ab_path := _out.path_join("zone_ab_diff_%s.png" % tag)
	composite.save_png(ab_path)
	var pixels := float(before.get_width() * before.get_height())
	var mean_delta_percent := total_delta * 100.0 / maxf(1.0, pixels)
	var report := FileAccess.open(_out.path_join("zone_ab_diff_%s.csv" % tag), FileAccess.WRITE)
	if report != null:
		report.store_line("resolution,crop_width,crop_height,mean_rgb_diff_percent,max_rgb_diff_percent,changed_pixels,result")
		report.store_line("%s,%d,%d,%.6f,%.6f,%d,%s" % [tag, before.get_width(), before.get_height(), mean_delta_percent, max_delta * 100.0, changed_pixels, "PASS" if changed_pixels == 0 else "VISUAL_REVIEW"])
		report.close()
	print("MASK A/B DIFF resolution=%s mean_percent=%.6f max_percent=%.6f changed=%d composite=%s" % [
		tag, mean_delta_percent, max_delta * 100.0, changed_pixels, ab_path])

func _cards_rect(entries: Array[Dictionary]) -> Rect2:
	var bounds: Rect2 = entries[0]["rect"]
	for index in range(1, entries.size()):
		bounds = bounds.merge(entries[index]["rect"])
	return bounds

func _pixel_rect(control: Control, pixel_scale: Vector2) -> Rect2:
	var canvas_rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	return Rect2(canvas_rect.position * pixel_scale, canvas_rect.size * pixel_scale)

func _crop_scaled(source: Image, rect: Rect2, scale: int) -> Image:
	var integer_rect := Rect2i(Vector2i(floori(rect.position.x), floori(rect.position.y)), Vector2i(ceili(rect.size.x), ceili(rect.size.y)))
	var clipped := Rect2i(Vector2i.ZERO, source.get_size()).intersection(integer_rect)
	var crop := source.get_region(clipped)
	crop.resize(crop.get_width() * scale, crop.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return crop

func _capture(scene: Node) -> Image:
	await process_frame
	if scene != null and scene.get("_pause_open") == true:
		scene.call("_close_pause")
		await _frames(2)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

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

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
