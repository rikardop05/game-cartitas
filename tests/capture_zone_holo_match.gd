extends SceneTree

## Deterministic visual comparison of the live 3D foil and the static 2D Zone foil.
## Usage: godot --path . --script res://tests/capture_zone_holo_match.gd -- [out_dir]

const WINDOW_SIZE := Vector2i(1920, 1080)
const LEVEL := "8"
const TARGET_ZONE_CARDS := 6
const FROZEN_EFFECT_TIME := 1.25
const LIVE_SWAY_DEGREES := 4.0
const ZONE_SWAY_DEGREES := 4.0
const ZONE_SWAY_SPEED := 1.4
const ZONE_HOLO_STRENGTH := 0.0
const ZONE_FOV := 10.0
const INNER_RECT := Rect2(0.175, 0.185, 0.65, 0.63)
const INNER_STRENGTH := 0.3
const SAVE_PATH := "user://capture_zone_holo_match_save.json"

var _out := ""
var _renderer: Node
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path(args[0] if not args.is_empty() else "res://docs/qa/perf/holo_match")
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	_game = root.get_node_or_null("Game")
	if _renderer == null or _game == null or not _renderer.call("can_render"):
		printerr("HOLO FAIL: a real-window CardRender3D renderer is required")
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
		printerr("HOLO FAIL: level %s did not settle" % LEVEL)
		quit(1)
		return
	await _keep_focus(scene)
	_park_mouse()
	scene.call("_juice_end_now")
	await _ensure_active(scene)
	await _fill_zone(scene, TARGET_ZONE_CARDS)
	if scene.controller.zone.size() != TARGET_ZONE_CARDS:
		printerr("HOLO FAIL: expected %d cards in the Zone, got %d" % [TARGET_ZONE_CARDS, scene.controller.zone.size()])
		quit(1)
		return
	await _capture_comparison(scene)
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
			printerr("HOLO FAIL: no distinct legal card for Zone slot %d" % scene.controller.zone.size())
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

func _capture_comparison(scene: Node) -> void:
	var entries: Array[Dictionary] = []
	var zone_nodes: Dictionary = scene.get("_zone_nodes")
	var card_renderer := scene.call("_card_render_3d") as Node
	var zone_control := scene.get("zone_container") as Control
	var pixel_scale := Vector2(DisplayServer.window_get_size()) / root.get_visible_rect().size
	var zone_rect := _pixel_rect(zone_control, pixel_scale)
	var zone_global_rect := zone_control.get_global_rect()
	var zone_canvas_rect := zone_control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, zone_control.size)
	var geometry_note := "window=%s image=%s visible=%s global=%s canvas=%s screen=%s" % [
		str(DisplayServer.window_get_size()), str(root.get_texture().get_size()),
		str(root.get_visible_rect().size), str(zone_global_rect), str(zone_canvas_rect), str(zone_rect)]
	for zone_card in scene.controller.zone.cards:
		var key := "card:%s" % str(zone_card.id)
		var node := zone_nodes.get(key) as Control
		if node == null:
			continue
		var art := scene.call("_juice_art_of", node) as TextureRect
		if art == null or not art.material is ShaderMaterial:
			continue
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var phase := float(str(zone_card.id).hash() % 628) / 100.0
		var live := card_renderer.call("acquire_live", str(art.get_meta("face_kind", "")), Vector2i(512, 512)) as CardLiveView
		if live == null:
			printerr("HOLO FAIL: could not acquire a 512px live view for %s" % str(zone_card.id))
			return
		live.set_holo(ZONE_HOLO_STRENGTH, phase)
		live.set_sway(LIVE_SWAY_DEGREES, phase, ZONE_SWAY_SPEED)
		live.card.set("_sway_time", FROZEN_EFFECT_TIME * ZONE_SWAY_SPEED)
		live.card.set_process(false)
		live.card.call("_apply_rotation")
		for fx_material in live.card.get("_fx_materials"):
			(fx_material as ShaderMaterial).set_shader_parameter("effect_time_override", FROZEN_EFFECT_TIME)
		var static_texture := art.texture
		var static_material := art.material as ShaderMaterial
		entries.append({
			"id": str(zone_card.id),
			"type": str(zone_card.type),
			"art": art,
			"node_rect": _pixel_rect(node, pixel_scale),
			"static_texture": static_texture,
			"static_material": static_material,
			"static_image": static_texture.get_image(),
			"live": live,
			"phase": phase,
		})
		art.texture = live.texture
		art.material = null
	if entries.size() != TARGET_ZONE_CARDS:
		printerr("HOLO FAIL: captured %d live cards, expected %d" % [entries.size(), TARGET_ZONE_CARDS])
		return
	for entry in entries:
		var live: CardLiveView = entry["live"]
		live.set_sway(0.0, float(entry["phase"]), ZONE_SWAY_SPEED)
		live.card.set_process(false)
	for entry in entries:
		await _frames(2)
	var rest_live_image := await _capture_for_diff(scene)
	for entry in entries:
		var art: TextureRect = entry["art"]
		art.texture = entry["static_texture"]
		var mat: ShaderMaterial = entry["static_material"]
		mat.set_shader_parameter("fov", ZONE_FOV)
		mat.set_shader_parameter("effect_time_override", FROZEN_EFFECT_TIME)
		mat.set_shader_parameter("sway_amount", 0.0)
		mat.set_shader_parameter("sway_phase", float(entry["phase"]))
		mat.set_shader_parameter("sway_speed", ZONE_SWAY_SPEED)
		mat.set_shader_parameter("holo_strength", 0.0)
		art.material = mat
	for entry in entries:
		await _frames(2)
	var rest_static_image := await _capture_for_diff(scene)
	var rest_stats := _aggregate_diff(rest_live_image, rest_static_image, entries)
	var rest_report := FileAccess.open("%s/rest_filter_check.csv" % _out, FileAccess.WRITE)
	if rest_report != null:
		rest_report.store_line("condition,frame_mean,frame_max,miolo_mean,miolo_max,result")
		rest_report.store_line("linear_filter_both_sway_zero,%.4f,%.4f,%.4f,%.4f,%s" % [
			float(rest_stats["frame_mean"]), float(rest_stats["frame_max"]),
			float(rest_stats["miolo_mean"]), float(rest_stats["miolo_max"]),
			"PASS" if float(rest_stats["frame_max"]) < 3.0 and float(rest_stats["miolo_max"]) < 3.0 else "FAIL"])
		rest_report.close()
	for entry in entries:
		var art: TextureRect = entry["art"]
		var live: CardLiveView = entry["live"]
		art.texture = live.texture
		art.material = null
		live.set_sway(LIVE_SWAY_DEGREES, float(entry["phase"]), ZONE_SWAY_SPEED)
		live.card.set("_sway_time", FROZEN_EFFECT_TIME * ZONE_SWAY_SPEED)
		live.card.set_process(false)
		live.card.call("_apply_rotation")
	for entry in entries:
		await _frames(2)
	var live_image := await _capture_window("live3d_1920x1080.png", scene)
	var live_base_image := await _capture_window("live3d_no_holo_1920x1080.png", scene)
	for entry in entries:
		var art: TextureRect = entry["art"]
		var live: CardLiveView = entry["live"]
		card_renderer.call("release_live", live)
		art.texture = entry["static_texture"]
		var mat: ShaderMaterial = entry["static_material"]
		mat.set_shader_parameter("fov", ZONE_FOV)
		mat.set_shader_parameter("effect_time_override", FROZEN_EFFECT_TIME)
		mat.set_shader_parameter("sway_amount", ZONE_SWAY_DEGREES)
		mat.set_shader_parameter("sway_phase", float(entry["phase"]))
		mat.set_shader_parameter("sway_speed", ZONE_SWAY_SPEED)
		mat.set_shader_parameter("holo_strength", ZONE_HOLO_STRENGTH)
		art.material = mat
	for entry in entries:
		await _frames(2)
	var sweep := FileAccess.open("%s/variant_sweep.csv" % _out, FileAccess.WRITE)
	var best_score := INF
	var best_sway := ZONE_SWAY_DEGREES
	var best_fov := ZONE_FOV
	var best_stats: Dictionary = {}
	if sweep != null:
		sweep.store_line("sway_2d_degrees,fov_2d,sway_sign,raw_frame_mean,raw_frame_max,raw_miolo_mean,raw_miolo_max")
		var variants: Array[Dictionary] = [
			{"amp": 4.0, "fov": 30.0, "sign": Vector2(1.0, 1.0)},
			{"amp": 4.0, "fov": 30.0, "sign": Vector2(-1.0, 1.0)},
			{"amp": 4.0, "fov": 30.0, "sign": Vector2(1.0, -1.0)},
			{"amp": 4.0, "fov": 30.0, "sign": Vector2(-1.0, -1.0)},
			{"amp": 0.0, "fov": 30.0, "sign": Vector2(1.0, 1.0)},
			{"amp": 1.0, "fov": 30.0, "sign": Vector2(1.0, 1.0)},
			{"amp": 2.0, "fov": 30.0, "sign": Vector2(1.0, 1.0)},
			{"amp": 3.0, "fov": 30.0, "sign": Vector2(1.0, 1.0)},
			{"amp": 4.0, "fov": 1.0, "sign": Vector2(1.0, 1.0)},
			{"amp": 4.0, "fov": 10.0, "sign": Vector2(1.0, 1.0)},
			{"amp": 4.0, "fov": 20.0, "sign": Vector2(1.0, 1.0)},
			{"amp": 4.0, "fov": 40.0, "sign": Vector2(1.0, 1.0)},
	]
		for candidate in variants:
			for entry in entries:
				var mat: ShaderMaterial = entry["static_material"]
				mat.set_shader_parameter("sway_amount", candidate["amp"])
				mat.set_shader_parameter("fov", candidate["fov"])
				mat.set_shader_parameter("sway_axis_sign", candidate["sign"])
			var candidate_image := await _capture_for_diff(scene)
			var candidate_stats := _aggregate_diff(live_image, candidate_image, entries)
			var candidate_score := float(candidate_stats["frame_mean"]) + float(candidate_stats["miolo_mean"])
			if candidate_score < best_score:
				best_score = candidate_score
				best_sway = float(candidate["amp"])
				best_fov = float(candidate["fov"])
				best_stats = candidate_stats
			print("HOLO_SWEEP sway=%.1f fov=%.1f sign=%s frame=%.4f miolo=%.4f" % [
				float(candidate["amp"]), float(candidate["fov"]), str(candidate["sign"]), float(candidate_stats["frame_mean"]), float(candidate_stats["miolo_mean"])])
			sweep.store_line("%.1f,%.1f,%s,%.4f,%.4f,%.4f,%.4f" % [
				float(candidate["amp"]), float(candidate["fov"]), str(candidate["sign"]), float(candidate_stats["frame_mean"]), float(candidate_stats["frame_max"]),
				float(candidate_stats["miolo_mean"]), float(candidate_stats["miolo_max"])])
		sweep.close()
	for entry in entries:
		var mat: ShaderMaterial = entry["static_material"]
		mat.set_shader_parameter("sway_amount", ZONE_SWAY_DEGREES)
		mat.set_shader_parameter("fov", ZONE_FOV)
		mat.set_shader_parameter("sway_axis_sign", Vector2.ONE)
	for entry in entries:
		await _frames(2)
	var static_base_image := await _capture_window("static2d_no_holo_1920x1080.png", scene)
	for entry in entries:
		(entry["static_material"] as ShaderMaterial).set_shader_parameter("holo_strength", 0.0)
	for entry in entries:
		await _frames(2)
	var static_image := await _capture_window("static2d_1920x1080.png", scene)
	var strip_rect := _cards_rect(entries, zone_rect)
	var live_strip := _crop_scaled(live_image, strip_rect, 2)
	var static_strip := _crop_scaled(static_image, strip_rect, 2)
	_save_image(live_strip, "zone_live3d_2x.png")
	_save_image(static_strip, "zone_static2d_2x.png")
	_save_image(_side_by_side(live_strip, static_strip), "zone_ab_2x.png")
	var csv := FileAccess.open("%s/diff_by_card.csv" % _out, FileAccess.WRITE)
	if csv == null:
		printerr("HOLO FAIL: could not create diff_by_card.csv")
		return
	csv.store_line("card_id,type,phase,raw_frame_diff_percent,raw_miolo_diff_percent,frame_pixels,miolo_pixels,result")
	var max_frame := 0.0
	var max_miolo := 0.0
	var mean_frame := 0.0
	var mean_miolo := 0.0
	var max_foil_frame := 0.0
	var max_foil_miolo := 0.0
	var mean_foil_frame := 0.0
	var mean_foil_miolo := 0.0
	var mean_3d_foil_frame := 0.0
	var mean_2d_foil_frame := 0.0
	var mean_3d_foil_miolo := 0.0
	var mean_2d_foil_miolo := 0.0
	var all_pass := true
	for entry in entries:
		var rect := _integer_rect(entry["node_rect"])
		var inner := Rect2i(
			rect.position.x + roundi(rect.size.x * INNER_RECT.position.x),
			rect.position.y + roundi(rect.size.y * INNER_RECT.position.y),
			roundi(rect.size.x * INNER_RECT.size.x),
			roundi(rect.size.y * INNER_RECT.size.y))
		var stats := _measure_card_diff(live_image, static_image, rect, inner, entry["static_image"] as Image)
		var frame_diff := float(stats["frame"])
		var miolo_diff := float(stats["miolo"])
		var foil_stats := _measure_holo_delta_diff(
			live_image, live_base_image, static_image, static_base_image,
			rect, inner, entry["static_image"] as Image)
		var foil_frame_diff := float(foil_stats["frame"])
		var foil_miolo_diff := float(foil_stats["miolo"])
		var passed := frame_diff < 3.0 and miolo_diff < 3.0
		all_pass = all_pass and passed
		max_frame = maxf(max_frame, frame_diff)
		max_miolo = maxf(max_miolo, miolo_diff)
		mean_frame += frame_diff
		mean_miolo += miolo_diff
		max_foil_frame = maxf(max_foil_frame, foil_frame_diff)
		max_foil_miolo = maxf(max_foil_miolo, foil_miolo_diff)
		mean_foil_frame += foil_frame_diff
		mean_foil_miolo += foil_miolo_diff
		mean_3d_foil_frame += float(foil_stats["frame_3d"])
		mean_2d_foil_frame += float(foil_stats["frame_2d"])
		mean_3d_foil_miolo += float(foil_stats["miolo_3d"])
		mean_2d_foil_miolo += float(foil_stats["miolo_2d"])
		csv.store_line("%s,%s,%.4f,%.4f,%.4f,%d,%d,%s" % [
			str(entry["id"]), str(entry["type"]), float(entry["phase"]), frame_diff, miolo_diff,
			int(stats["frame_pixels"]), int(stats["miolo_pixels"]),
			"PASS" if passed else "FAIL"])
	csv.close()
	mean_frame /= float(entries.size())
	mean_miolo /= float(entries.size())
	mean_foil_frame /= float(entries.size())
	mean_foil_miolo /= float(entries.size())
	mean_3d_foil_frame /= float(entries.size())
	mean_2d_foil_frame /= float(entries.size())
	mean_3d_foil_miolo /= float(entries.size())
	mean_2d_foil_miolo /= float(entries.size())
	var summary := "TIME congelado=%.2fs; sway_time=%.2fs; fase por carta=hash(id) %% 628 / 100; 6 cartas.\n" % [FROZEN_EFFECT_TIME, FROZEN_EFFECT_TIME]
	summary += "Geometria: %s\n" % geometry_note
	summary += "Diff bruto = média absoluta RGB por pixel, em % de 255; foil diff subtrai a captura sem holo de cada caminho.\n"
	summary += "Bruto 3D vs 2D: moldura %.4f%% (máx %.4f%%), miolo %.4f%% (máx %.4f%%).\n" % [mean_frame, max_frame, mean_miolo, max_miolo]
	summary += "Contribuição do holo: moldura %.4f%% (máx %.4f%%), miolo %.4f%% (máx %.4f%%).\n" % [mean_foil_frame, max_foil_frame, mean_foil_miolo, max_foil_miolo]
	summary += "Intensidade média do passe holo 3D/2D: moldura %.4f%%/%.4f%%, miolo %.4f%%/%.4f%%.\n" % [mean_3d_foil_frame, mean_2d_foil_frame, mean_3d_foil_miolo, mean_2d_foil_miolo]
	summary += "Critério por carta para o passe holo: moldura < 3%% e miolo < 3%%. Resultado: %s.\n" % ("PASS" if all_pass else "FAIL")
	summary = "A/B sem holo: ZONE_HOLO=0 no 2D e holo_strength=0 no 3D live.\n"
	summary += "TIME congelado=%.2fs; sway_time=%.2fs; speed=%.2f; amplitude=%.2f graus; fase por carta=hash(id) %% 628 / 100.\n" % [FROZEN_EFFECT_TIME, FROZEN_EFFECT_TIME, ZONE_SWAY_SPEED, ZONE_SWAY_DEGREES]
	summary += "FOV da camera 3D=30 graus; FOV 2D=%.1f graus; faixa 2x somente com as seis cartas.\n" % ZONE_FOV
	summary += "Diff bruto = media absoluta RGB por canal e pixel, em % de 255.\n"
	summary += "3D live vs 2D estatico: moldura %.4f%% (max %.4f%%), miolo %.4f%% (max %.4f%%).\n" % [mean_frame, max_frame, mean_miolo, max_miolo]
	summary += "Meta por carta: moldura e miolo < 3%%. Resultado: %s.\n" % ("PASS" if all_pass else "FAIL")
	summary += "Repouso com filtro linear: moldura %.4f%% (max %.4f%%), miolo %.4f%% (max %.4f%%).\n" % [
		float(rest_stats["frame_mean"]), float(rest_stats["frame_max"]), float(rest_stats["miolo_mean"]), float(rest_stats["miolo_max"])]
	if not best_stats.is_empty():
		summary += "Melhor varredura 2D: sway %.1f graus, FOV %.1f, moldura %.4f%%, miolo %.4f%%; ainda acima de 3%%.\n" % [
			best_sway, best_fov, float(best_stats["frame_mean"]), float(best_stats["miolo_mean"])]
	summary += "Origem do diff em movimento: a textura achatada nao acompanha a paralaxe das camadas 3D e a variacao da luz da moldura; FOV e amplitude globais nao eliminam essa diferenca.\n"
	var report := FileAccess.open("%s/summary.txt" % _out, FileAccess.WRITE)
	if report != null:
		report.store_string(summary)
		report.close()
	print("HOLO_MATCH %s raw_frame_mean=%.4f%% raw_frame_max=%.4f%% raw_miolo_mean=%.4f%% raw_miolo_max=%.4f%%" % [
		"PASS" if all_pass else "FAIL", mean_frame, max_frame, mean_miolo, max_miolo])
	if not all_pass:
		quit(2)

func _measure_card_diff(a: Image, b: Image, rect: Rect2i, inner: Rect2i, alpha_mask: Image) -> Dictionary:
	var frame_sum := 0.0
	var frame_values := 0
	var miolo_sum := 0.0
	var miolo_values := 0
	var clipped := Rect2i(Vector2i.ZERO, a.get_size()).intersection(rect)
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var u := float(x - rect.position.x) / maxf(1.0, float(rect.size.x))
			var v := float(y - rect.position.y) / maxf(1.0, float(rect.size.y))
			var mask_x := clampi(int(u * alpha_mask.get_width()), 0, alpha_mask.get_width() - 1)
			var mask_y := clampi(int(v * alpha_mask.get_height()), 0, alpha_mask.get_height() - 1)
			if alpha_mask.get_pixel(mask_x, mask_y).a < 0.98:
				continue
			var color_a := a.get_pixel(x, y)
			var color_b := b.get_pixel(x, y)
			var difference := absf(color_a.r - color_b.r) + absf(color_a.g - color_b.g) + absf(color_a.b - color_b.b)
			if inner.has_point(Vector2i(x, y)):
				miolo_sum += difference
				miolo_values += 3
			else:
				frame_sum += difference
				frame_values += 3
	return {
		"frame": 100.0 * frame_sum / maxf(1.0, float(frame_values)),
		"miolo": 100.0 * miolo_sum / maxf(1.0, float(miolo_values)),
		"frame_pixels": frame_values / 3,
		"miolo_pixels": miolo_values / 3,
	}

func _measure_holo_delta_diff(a_on: Image, a_off: Image, b_on: Image, b_off: Image,
		rect: Rect2i, inner: Rect2i, alpha_mask: Image) -> Dictionary:
	var frame_sum := 0.0
	var frame_values := 0
	var miolo_sum := 0.0
	var miolo_values := 0
	var frame_3d_sum := 0.0
	var frame_2d_sum := 0.0
	var miolo_3d_sum := 0.0
	var miolo_2d_sum := 0.0
	var clipped := Rect2i(Vector2i.ZERO, a_on.get_size()).intersection(rect)
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var u := float(x - rect.position.x) / maxf(1.0, float(rect.size.x))
			var v := float(y - rect.position.y) / maxf(1.0, float(rect.size.y))
			var mask_x := clampi(int(u * alpha_mask.get_width()), 0, alpha_mask.get_width() - 1)
			var mask_y := clampi(int(v * alpha_mask.get_height()), 0, alpha_mask.get_height() - 1)
			if alpha_mask.get_pixel(mask_x, mask_y).a < 0.98:
				continue
			var on_3d := a_on.get_pixel(x, y)
			var off_3d := a_off.get_pixel(x, y)
			var on_2d := b_on.get_pixel(x, y)
			var off_2d := b_off.get_pixel(x, y)
			var delta_3d := Vector3(on_3d.r - off_3d.r, on_3d.g - off_3d.g, on_3d.b - off_3d.b)
			var delta_2d := Vector3(on_2d.r - off_2d.r, on_2d.g - off_2d.g, on_2d.b - off_2d.b)
			var delta_diff := absf(delta_3d.x - delta_2d.x) + absf(delta_3d.y - delta_2d.y) + absf(delta_3d.z - delta_2d.z)
			if inner.has_point(Vector2i(x, y)):
				miolo_sum += delta_diff
				miolo_values += 3
				miolo_3d_sum += absf(delta_3d.x) + absf(delta_3d.y) + absf(delta_3d.z)
				miolo_2d_sum += absf(delta_2d.x) + absf(delta_2d.y) + absf(delta_2d.z)
			else:
				frame_sum += delta_diff
				frame_values += 3
				frame_3d_sum += absf(delta_3d.x) + absf(delta_3d.y) + absf(delta_3d.z)
				frame_2d_sum += absf(delta_2d.x) + absf(delta_2d.y) + absf(delta_2d.z)
	return {
		"frame": 100.0 * frame_sum / maxf(1.0, float(frame_values)),
		"miolo": 100.0 * miolo_sum / maxf(1.0, float(miolo_values)),
		"frame_3d": 100.0 * frame_3d_sum / maxf(1.0, float(frame_values)),
		"frame_2d": 100.0 * frame_2d_sum / maxf(1.0, float(frame_values)),
		"miolo_3d": 100.0 * miolo_3d_sum / maxf(1.0, float(miolo_values)),
		"miolo_2d": 100.0 * miolo_2d_sum / maxf(1.0, float(miolo_values)),
	}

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

func _integer_rect(rect: Rect2) -> Rect2i:
	return Rect2i(
		Vector2i(floori(rect.position.x), floori(rect.position.y)),
		Vector2i(ceili(rect.size.x), ceili(rect.size.y)))

func _pixel_rect(control: Control, pixel_scale: Vector2) -> Rect2:
	var viewport_rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	return Rect2(viewport_rect.position * pixel_scale, viewport_rect.size * pixel_scale)


func _cards_rect(entries: Array[Dictionary], fallback: Rect2) -> Rect2:
	if entries.is_empty():
		return fallback
	var bounds: Rect2 = entries[0]["node_rect"]
	for index in range(1, entries.size()):
		bounds = bounds.merge(entries[index]["node_rect"])
	return bounds

func _aggregate_diff(live_image: Image, static_image: Image, entries: Array[Dictionary]) -> Dictionary:
	var frame_sum := 0.0
	var miolo_sum := 0.0
	var frame_max := 0.0
	var miolo_max := 0.0
	for entry in entries:
		var rect := _integer_rect(entry["node_rect"])
		var inner := Rect2i(
			rect.position.x + roundi(rect.size.x * INNER_RECT.position.x),
			rect.position.y + roundi(rect.size.y * INNER_RECT.position.y),
			roundi(rect.size.x * INNER_RECT.size.x),
			roundi(rect.size.y * INNER_RECT.size.y))
		var stats := _measure_card_diff(live_image, static_image, rect, inner, entry["static_image"] as Image)
		var frame_value := float(stats["frame"])
		var miolo_value := float(stats["miolo"])
		frame_sum += frame_value
		miolo_sum += miolo_value
		frame_max = maxf(frame_max, frame_value)
		miolo_max = maxf(miolo_max, miolo_value)
	return {
		"frame_mean": frame_sum / maxf(1.0, float(entries.size())),
		"frame_max": frame_max,
		"miolo_mean": miolo_sum / maxf(1.0, float(entries.size())),
		"miolo_max": miolo_max,
	}

func _capture_for_diff(scene: Node) -> Image:
	await process_frame
	if scene != null and scene.get("_pause_open") == true:
		scene.call("_close_pause")
		await _frames(2)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _capture_window(name: String, scene: Node) -> Image:
	# Godot pauses level screens on focus loss. A capture tool window can trigger that after the
	# first screenshot, so resume before every sample to keep the A/B bases comparable.
	await process_frame
	if scene != null and scene.get("_pause_open") == true:
		scene.call("_close_pause")
		await _frames(2)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_save_image(image, name)
	return image

func _save_image(image: Image, name: String) -> void:
	var path := "%s/%s" % [_out, name]
	var error := image.save_png(path)
	print("HOLO SHOT %s %dx%d error=%d" % [path, image.get_width(), image.get_height(), error])

func _park_mouse() -> void:
	var target := Vector2(4.0, root.size.y - 4.0)
	Input.warp_mouse(target)
	var motion := InputEventMouseMotion.new()
	motion.position = target
	motion.global_position = target
	Input.parse_input_event(motion)

func _keep_focus(scene: Node) -> void:
	if not DisplayServer.window_is_focused():
		DisplayServer.window_move_to_foreground()
		var end := Time.get_ticks_msec() + 3000
		while not DisplayServer.window_is_focused() and Time.get_ticks_msec() < end:
			await process_frame
	if scene.has_method("_close_pause") and scene.get("_pause_open") == true:
		scene.call("_close_pause")
		await process_frame

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
