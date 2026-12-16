extends SceneTree

## Captures deterministic paper-only foil comparisons for the six-card Clearing Zone.
## Usage: godot --path . --script res://tests/capture_zone_paper_holo.gd -- [out_dir]

const WINDOW_SIZE := Vector2i(1920, 1080)
const LEVEL := "8"
const TARGET_ZONE_CARDS := 6
const TIME_SAMPLES: Array[float] = [0.0, 2.0, 4.0]
const INTENSITY_SAMPLES: Array[float] = [0.75, 1.0, 1.25]
const BAND_SPEED := 0.45
const SAVE_PATH := "user://capture_zone_paper_holo_save.json"
const FRAME_MASK_SOURCE := preload("res://assets/cards/3d/moldura_3d.png")
const MASK_SIZE := 512

var _out := ""
var _renderer: Node
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path(args[0] if not args.is_empty() else "res://docs/qa/perf/holo_paper")
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	_game = root.get_node_or_null("Game")
	if _renderer == null or _game == null or not _renderer.call("can_render"):
		printerr("PAPER HOLO FAIL: a real-window CardRender3D renderer is required")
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
	var scene = await _wait_level()
	if scene == null:
		printerr("PAPER HOLO FAIL: level %s did not settle" % LEVEL)
		quit(1)
		return
	await _keep_focus(scene)
	_park_mouse()
	scene.call("_juice_end_now")
	await _ensure_active(scene)
	await _fill_zone(scene, TARGET_ZONE_CARDS)
	if scene.controller.zone.size() != TARGET_ZONE_CARDS:
		printerr("PAPER HOLO FAIL: expected %d Zone cards, got %d" % [TARGET_ZONE_CARDS, scene.controller.zone.size()])
		quit(1)
		return
	var entries := _collect_entries(scene)
	if entries.size() != TARGET_ZONE_CARDS:
		printerr("PAPER HOLO FAIL: only %d paper masks were available" % entries.size())
		quit(1)
		return
	await _capture_samples(scene, entries)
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
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(WINDOW_SIZE)
	root.size = WINDOW_SIZE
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

func _fill_zone(scene: Node, target_count: int) -> void:
	var used_types: Dictionary = {}
	while scene.controller.zone.size() < target_count:
		await _ensure_active(scene)
		var card: Variant = _next_distinct_legal_card(scene.controller, used_types)
		if card == null:
			printerr("PAPER HOLO FAIL: no distinct legal card for Zone slot %d" % scene.controller.zone.size())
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

func _collect_entries(scene: Node) -> Array[Dictionary]:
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
		var face := str(art.get_meta("face_kind", ""))
		var mask := _renderer.call("paper_mask_texture", face) as Texture2D
		if mask == null:
			continue
		var mat := art.material as ShaderMaterial
		mat.set_shader_parameter("paper_mask_tex", mask)
		mat.set_shader_parameter("holo_strength", 0.0)
		mat.set_shader_parameter("paper_holo_band_speed", BAND_SPEED)
		mat.set_shader_parameter("paper_holo_strength", 0.0)
		mat.set_shader_parameter("effect_time_override", 0.0)
		entries.append({
			"id": str(zone_card.id),
			"face": face,
			"art": art,
			"material": mat,
			"rect": _pixel_rect(node, pixel_scale),
			"paper_mask": _scaled_image(mask.get_image()),
			"char_mask": _layer_image(face, "char"),
			"frame_mask": _scaled_image(FRAME_MASK_SOURCE.get_image()),
		})
	return entries

func _capture_samples(scene: Node, entries: Array[Dictionary]) -> void:
	var diff_file := FileAccess.open("%s/diff_by_region.csv" % _out, FileAccess.WRITE)
	if diff_file == null:
		printerr("PAPER HOLO FAIL: could not create diff_by_region.csv")
		return
	diff_file.store_line("time_s,strength,card_id,frame_diff_percent,character_diff_percent,paper_delta_percent,frame_pixels,character_pixels,paper_pixels,result")
	var summary_lines := PackedStringArray([
		"Paper-only holo; frozen sway and time are shared by the off/on captures.",
		"6 Zone cards at 1920x1080; band speed %.2f; strengths 0.75, 1.00, 1.25." % BAND_SPEED,
		"Each PNG is a 2x crop with holo off on the left and paper-only holo on the right.",
	])
	var all_pass := true
	var max_frame_diff := 0.0
	var max_character_diff := 0.0
	var min_paper_delta := INF
	var max_paper_delta := 0.0
	for time_value in TIME_SAMPLES:
		_set_effect_state(entries, time_value, 0.0)
		await _frames(2)
		var off_image := await _capture_for_diff(scene)
		var strip_rect := _cards_rect(entries)
		var off_strip := _crop_scaled(off_image, strip_rect, 2)
		for strength in INTENSITY_SAMPLES:
			_set_effect_state(entries, time_value, strength)
			await _frames(2)
			var on_image := await _capture_for_diff(scene)
			var on_strip := _crop_scaled(on_image, strip_rect, 2)
			var time_label := "%02d" % int(time_value)
			var strength_label := "%.2f" % strength
			var filename := "time_%ss_strength_%s_ab_2x.png" % [time_label, strength_label]
			_save_image(_side_by_side(off_strip, on_strip), filename)
			for entry in entries:
				var stats := _measure_card_regions(off_image, on_image, entry)
				var frame_diff := float(stats["frame"])
				var character_diff := float(stats["character"])
				var paper_delta := float(stats["paper"])
				var passed := frame_diff < 0.5 and character_diff < 0.5 and paper_delta > 1.0
				all_pass = all_pass and passed
				max_frame_diff = maxf(max_frame_diff, frame_diff)
				max_character_diff = maxf(max_character_diff, character_diff)
				min_paper_delta = minf(min_paper_delta, paper_delta)
				max_paper_delta = maxf(max_paper_delta, paper_delta)
				diff_file.store_line("%.1f,%.2f,%s,%.4f,%.4f,%.4f,%d,%d,%d,%s" % [
					time_value, strength, str(entry["id"]), frame_diff,
					character_diff, paper_delta, int(stats["frame_pixels"]),
					int(stats["character_pixels"]), int(stats["paper_pixels"]), "PASS" if passed else "FAIL"])
			summary_lines.append("TIME %.0f s, strength %.2f: %s" % [time_value, strength, filename])
	diff_file.close()
	summary_lines.append("Measured maxima: frame %.4f%%, character %.4f%%; paper delta %.4f%% to %.4f%%." % [
		max_frame_diff, max_character_diff, min_paper_delta, max_paper_delta])
	summary_lines.append("Proof: %s; frame and character <0.5%%, paper foil delta >1%%." % ["PASS" if all_pass else "FAIL"])
	var summary := "\n".join(summary_lines)
	summary += "\n\nRegion means are in diff_by_region.csv."
	var report := FileAccess.open("%s/summary.txt" % _out, FileAccess.WRITE)
	if report != null:
		report.store_string(summary)
		report.close()
	print("PAPER HOLO %s: captures=%d times=%d intensities=%d" % ["PASS" if all_pass else "CHECK", TARGET_ZONE_CARDS, TIME_SAMPLES.size(), INTENSITY_SAMPLES.size()])
	for entry in entries:
		var mat: ShaderMaterial = entry["material"]
		mat.set_shader_parameter("effect_time_override", -1.0)
		mat.set_shader_parameter("paper_holo_strength", 1.0)

func _set_effect_state(entries: Array[Dictionary], time_value: float, strength: float) -> void:
	for entry in entries:
		var mat: ShaderMaterial = entry["material"]
		mat.set_shader_parameter("effect_time_override", time_value)
		mat.set_shader_parameter("paper_holo_strength", strength)

func _measure_card_regions(off_image: Image, on_image: Image, entry: Dictionary) -> Dictionary:
	var rect := _integer_rect(entry["rect"])
	var clipped := Rect2i(Vector2i.ZERO, off_image.get_size()).intersection(rect)
	var frame_sum := 0.0
	var character_sum := 0.0
	var paper_sum := 0.0
	var frame_pixels := 0
	var character_pixels := 0
	var paper_pixels := 0
	var paper_mask: Image = entry["paper_mask"]
	var char_mask: Image = entry["char_mask"]
	var frame_mask: Image = entry["frame_mask"]
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var u := clampf(float(x - rect.position.x) / maxf(1.0, float(rect.size.x)), 0.0, 0.9999)
			var v := clampf(float(y - rect.position.y) / maxf(1.0, float(rect.size.y)), 0.0, 0.9999)
			var mx := int(u * MASK_SIZE)
			var my := int(v * MASK_SIZE)
			var frame_alpha := frame_mask.get_pixel(mx, my).a
			var char_alpha := char_mask.get_pixel(mx, my).a * (1.0 - frame_alpha)
			var paper_alpha := paper_mask.get_pixel(mx, my).a
			var off_color := off_image.get_pixel(x, y)
			var on_color := on_image.get_pixel(x, y)
			var diff := (absf(off_color.r - on_color.r) + absf(off_color.g - on_color.g) + absf(off_color.b - on_color.b)) * (100.0 / 3.0)
			if frame_alpha >= 0.8:
				frame_sum += diff
				frame_pixels += 1
			elif char_alpha >= 0.8:
				character_sum += diff
				character_pixels += 1
			elif paper_alpha >= 0.8:
				paper_sum += diff
				paper_pixels += 1
	return {
		"frame": frame_sum / maxf(1.0, float(frame_pixels)),
		"character": character_sum / maxf(1.0, float(character_pixels)),
		"paper": paper_sum / maxf(1.0, float(paper_pixels)),
		"frame_pixels": frame_pixels,
		"character_pixels": character_pixels,
		"paper_pixels": paper_pixels,
	}

func _layer_image(face: String, layer: String) -> Image:
	var texture := UiHelpers.hires_texture("res://assets/cards/layers/card_%s_%s.png" % [face, layer])
	return _scaled_image(texture.get_image()) if texture != null else Image.create(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_RGBA8)

func _scaled_image(source: Image) -> Image:
	var image := source.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(MASK_SIZE, MASK_SIZE, Image.INTERPOLATE_BILINEAR)
	return image

func _pixel_rect(control: Control, pixel_scale: Vector2) -> Rect2:
	var viewport_rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	return Rect2(viewport_rect.position * pixel_scale, viewport_rect.size * pixel_scale)

func _cards_rect(entries: Array[Dictionary]) -> Rect2:
	var bounds: Rect2 = entries[0]["rect"]
	for index in range(1, entries.size()):
		bounds = bounds.merge(entries[index]["rect"])
	return bounds

func _integer_rect(rect: Rect2) -> Rect2i:
	return Rect2i(Vector2i(floori(rect.position.x), floori(rect.position.y)),
		Vector2i(ceili(rect.size.x), ceili(rect.size.y)))

func _crop_scaled(source: Image, rect: Rect2, scale: int) -> Image:
	var integer_rect := _integer_rect(rect)
	var clipped := Rect2i(Vector2i.ZERO, source.get_size()).intersection(integer_rect)
	var crop := source.get_region(clipped)
	crop.resize(crop.get_width() * scale, crop.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return crop

func _side_by_side(left: Image, right: Image) -> Image:
	var result := Image.create(left.get_width() + right.get_width(), maxi(left.get_height(), right.get_height()), false, Image.FORMAT_RGBA8)
	result.blit_rect(left, Rect2i(Vector2i.ZERO, left.get_size()), Vector2i.ZERO)
	result.blit_rect(right, Rect2i(Vector2i.ZERO, right.get_size()), Vector2i(left.get_width(), 0))
	return result

func _capture_for_diff(scene: Node) -> Image:
	await process_frame
	if scene != null and scene.get("_pause_open") == true:
		scene.call("_close_pause")
		await _frames(2)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _save_image(image: Image, name: String) -> void:
	var path := "%s/%s" % [_out, name]
	var error := image.save_png(path)
	print("PAPER HOLO SHOT %s %dx%d error=%d" % [path, image.get_width(), image.get_height(), error])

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
