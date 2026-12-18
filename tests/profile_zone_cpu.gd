extends SceneTree

## CPU profile of the Clearing Zone:
##  - cycle (default): fill the Zone, empty it and fill it again three times in one session,
##    recording the REAL frame interval stats of each fill (median, p95, worst, over 25/50 ms);
##  - prewarm / noprewarm: the same cycles with the Zone's juice material drawn once at level
##    load (or not), the A/B of its first draw;
##  - states: the 0/3/6 card states with the 5 s TIME_PROCESS monitors (not reliable, they
##    contradict the fps) and the material experiment.
##   godot --path . --script res://tests/profile_zone_cpu.gd [-- cycle|prewarm|noprewarm|states]

const LEVEL := "8"
const WINDOW_SIZE := Vector2i(1920, 1080)
const SAMPLE_SECONDS := 5.0
const SAVE_PATH := "user://profile_zone_cpu_save.json"

var _game: Node
var _scene: Node
var _mode := "cycle"

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_mode = args[0] if args.size() > 0 else "cycle"
	# No frame cap while measuring the real frame intervals (project.godot sets run/max_fps=60).
	var project_cap := int(ProjectSettings.get_setting("application/run/max_fps", 0))
	Engine.max_fps = 0
	print("FRAME CAP project=%d now=%d vsync=%d" % [project_cap, Engine.max_fps,
		int(DisplayServer.window_get_vsync_mode()) if DisplayServer.has_method("window_get_vsync_mode") else -1])
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var old_save_path: String = _game.save_path
	var old_progress = _game.progress
	var old_orientation: String = _game.settings.get("orientation", "portrait")
	var old_gyro: bool = _game.gyro_parallax_enabled()
	_game.save_path = SAVE_PATH
	_game.progress = ProgressManager.new()
	_game.set_gyro_parallax_enabled(false)
	LevelLoader.deterministic = true
	_game.settings["orientation"] = "portrait" if OS.get_cmdline_user_args().has("portrait") else "landscape"
	_game.apply_orientation()
	var window: Vector2i = Vector2i(1080, 1920) if OS.get_cmdline_user_args().has("portrait") else WINDOW_SIZE
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(window)
	root.size = window
	_game.sync_content_scale()
	await _frames(8)
	_game.endless_run = null
	_game.current_level_id = LEVEL
	if _mode == "loading":
		# The real flow: the loading screen does the prewarms (faces first, then LevelScreen).
		_game.pending_loading_scene = "res://scenes/level.tscn"
		_game.pending_loading_is_level = true
		change_scene_to_file("res://scenes/loading.tscn")
	else:
		change_scene_to_file("res://scenes/level.tscn")
	_scene = await _wait_level()
	if _scene == null:
		print("PROFILE FAIL: level did not settle")
		quit(1)
		return
	await _wait(1.0)
	_scene.call("_juice_end_now")
	await _wait(1.5)
	print("SHADOW CACHE after load: %d entries (limit %d)" % [UiHelpers._shadow_cache.size(), UiHelpers.SHADOW_CACHE_LIMIT])
	# Same preparation as the loading screen: the 3D faces are rendered once up front, so the
	# fill below measures the game and not a first-time face render. Skipped in the loading
	# mode, which already did exactly what the game does.
	if _mode != "loading":
		var renderer := root.get_node_or_null("CardRender3D")
		if renderer != null and renderer.has_method("prewarm_all"):
			var prewarm_start := Time.get_ticks_usec()
			await renderer.call("prewarm_all")
			print("RENDER PREWARM done in %d ms" % int((Time.get_ticks_usec() - prewarm_start) / 1000))
		# Optional: the LevelScreen shadow prewarm AFTER the faces, i.e. keyed on the textures the
		# game really draws (the loading screen order swapped).
		if OS.get_cmdline_user_args().has("shadow_prewarm"):
			var shadow_start := Time.get_ticks_usec()
			_scene.call("_prewarm_level_shadows")
			print("SHADOW PREWARM done in %d ms" % int((Time.get_ticks_usec() - shadow_start) / 1000))
	if _mode == "prewarm" or _mode == "noprewarm":
		# A/B of the juice material's first draw: same three cycles, with the Zone's material
		# drawn once at level load (or not).
		if _mode == "prewarm":
			await _prewarm_zone_juice()
		for round in 3:
			if round > 0:
				_empty_zone()
				await _wait(0.5)
			await _fill_and_measure("ab_%s_cycle_%d" % [_mode, round])
	elif _mode == "states":
		await _measure("zone_0", 0)
		var used_types: Dictionary = {}
		for target in [3, 6]:
			while _scene.controller.zone.size() < target:
				var card: Variant = _next_distinct_legal_card(used_types)
				if card == null:
					print("PROFILE FAIL: could not select a distinct card for %d" % target)
					break
				used_types[card.type] = true
				_scene.call("_on_card", card.id)
				await _wait(0.85)
			await _measure("zone_%d" % target, target)
			if target == 6:
				await _material_experiment()
	else:
		# Three fill/empty cycles in one session: only the first fill pays any one-time cost
		# (e.g. the card_juice shader compiling on its first draw in gl_compatibility).
		for round in 3:
			if round > 0:
				_empty_zone()
				await _wait(0.5)
			await _fill_and_measure("cycle_%d" % round)
	_scene.queue_free()
	await _frames(3)
	LevelLoader.deterministic = false
	_game.set_gyro_parallax_enabled(old_gyro)
	_game.save_path = old_save_path
	_game.progress = old_progress
	_game.settings["orientation"] = old_orientation
	_game.apply_orientation()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	quit(0)

# Fills the Zone to six cards sampling the REAL frame interval (Time.get_ticks_usec between
# process_frame signals; TIME_PROCESS contradicts the fps and is not trusted), then samples 2 s
# more. Each _on_card call window is recorded so the worst frame can be attributed to a phase.
func _fill_and_measure(label: String) -> void:
	var used_types: Dictionary = {}
	var samples: Array = []   # [usec, interval_ms, phase]
	var action_ms: Array[float] = []
	var fill_start := Time.get_ticks_usec()
	var last := fill_start
	while _scene.controller.zone.size() < 6:
		var card: Variant = _next_distinct_legal_card(used_types)
		var retries := 0
		while card == null and retries < 10:
			# The board can be mid-resolve (a match clearing) with no legal action for a moment.
			await _wait(0.3)
			card = _next_distinct_legal_card(used_types)
			retries += 1
		if card == null:
			print("PROFILE FAIL: no legal card left for %s" % label)
			break
		used_types[card.type] = true
		var t0 := Time.get_ticks_usec()
		_scene.call("_on_card", card.id)
		var t1 := Time.get_ticks_usec()
		action_ms.append(float(t1 - t0) / 1000.0)
		# ~0.85 s of frames while the card flies
		while Time.get_ticks_usec() - t1 < 850000:
			await process_frame
			var now := Time.get_ticks_usec()
			samples.append([now, float(now - last) / 1000.0, "flight"])
			last = now
	var settle_start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - settle_start < 2000000:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append([now, float(now - last) / 1000.0, "settle"])
		last = now
	var intervals: Array[float] = []
	var worst_ms := 0.0
	var worst_phase := ""
	var worst_at := 0
	for sample in samples:
		var dt: float = sample[1]
		intervals.append(dt)
		if dt > worst_ms:
			worst_ms = dt
			worst_phase = str(sample[2])
			worst_at = int((int(sample[0]) - fill_start) / 1000)
	var sorted := intervals.duplicate()
	sorted.sort()
	var median: float = sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0
	var p95: float = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.95))] if not sorted.is_empty() else 0.0
	var over25 := 0
	var over50 := 0
	for dt in intervals:
		if dt > 25.0:
			over25 += 1
		if dt > 50.0:
			over50 += 1
	print("FILL %s zone=%d fill_ms=%d frames=%d median=%.1f p95=%.1f worst=%.1f at=%dms phase=%s over25=%d over50=%d on_card_ms=%s" % [
		label, _scene.controller.zone.size(), int((Time.get_ticks_usec() - fill_start) / 1000),
		intervals.size(), median, p95, worst_ms, worst_at, worst_phase, over25, over50,
		str(action_ms.map(func(v): return snappedf(v, 0.1)))])
	print("SHADOW CACHE %s: %d entries" % [label, UiHelpers._shadow_cache.size()])
	if label.ends_with("cycle_0") and DisplayServer.get_name() != "headless":
		var run_args := OS.get_cmdline_user_args()
		var suffix := "1080x1920" if run_args.has("portrait") else "1920x1080"
		var path := ""
		if run_args.has("capture_before"):
			path = "E:/Cartitas/docs/qa/perf/zone_cpu/fix/zone6_before_%s.png" % suffix
		elif run_args.has("capture_after"):
			path = "E:/Cartitas/docs/qa/perf/zone_cpu/fix/zone6_after_%s.png" % suffix
		if path != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(path)
			print("SHOT %s" % path)

# Draws the Zone's card_juice material once (on screen, almost invisible) so the shader compiles
# before the first real Zone card: gl_compatibility compiles a shader on its first draw.
func _prewarm_zone_juice() -> void:
	var consts: Dictionary = _scene.get_script().get_script_constant_map()
	var mat := ShaderMaterial.new()
	mat.shader = consts["JUICE_SHADER"]
	mat.set_shader_parameter("rect_size", Vector2(150, 200))
	mat.set_shader_parameter("fov", consts["ZONE_JUICE_FOV"])
	mat.set_shader_parameter("sway_amount", consts["ZONE_SWAY_DEG"])
	mat.set_shader_parameter("holo_strength", consts["ZONE_HOLO"])
	mat.set_shader_parameter("sway_phase", 0.5)
	var inner: Rect2 = consts["JUICE_INNER_RECT"]
	mat.set_shader_parameter("inner_rect", Vector4(inner.position.x, inner.position.y, inner.end.x, inner.end.y))
	mat.set_shader_parameter("inner_strength", consts["JUICE_INNER_STRENGTH"])
	mat.set_shader_parameter("inner_feather", consts["JUICE_INNER_FEATHER"])
	var art := TextureRect.new()
	art.texture = UiHelpers.hires_texture("res://assets/cards/card_cat.png")
	art.material = mat
	art.size = Vector2(150, 200)
	art.position = (Vector2(root.size) - art.size) * 0.5
	art.modulate.a = 0.01
	_scene.add_child(art)
	await _frames(3)
	art.queue_free()
	await _frames(3)
	print("PREWARM zone juice drawn once")

# Empties the Zone between fills; the cards leave the board's hands, only the timings matter here.
func _empty_zone() -> void:
	var zone = _scene.controller.zone
	var taken: Array = zone.take_first(zone.size())
	print("EMPTY zone took %d cards" % taken.size())
	_scene.call("render")

# Which node group owns the extra process time: the Zone card materials, every shader material,
# the mascot or the Zone nodes' own processing. Each variant measures 2 s and is undone.
func _material_experiment() -> void:
	var shader_arts: Array = []
	for node in _scene.find_children("*", "TextureRect", true, false):
		if node.material is ShaderMaterial:
			shader_arts.append(node)
	var zone_rect: Rect2 = _scene.zone_container.get_global_rect().grow(240.0) if _scene.zone_container != null else Rect2()
	var zone_arts: Array = []
	for art in shader_arts:
		if zone_rect.has_area() and zone_rect.has_point((art as Control).get_global_rect().get_center()):
			zone_arts.append(art)
	print("EXPERIMENT shader_arts=%d zone_arts=%d" % [shader_arts.size(), zone_arts.size()])
	# Let the zone's entry animation finish: the cost right after filling decays.
	await _wait(8.0)
	await _measure_short("exp_baseline")
	var mascot = _scene.get("mascot")
	if mascot != null:
		(mascot as Node).process_mode = Node.PROCESS_MODE_DISABLED
		await _measure_short("exp_mascot_process_off")
		(mascot as Node).process_mode = Node.PROCESS_MODE_INHERIT
	await _measure_short("exp_baseline_2")
	var saved: Array = []
	for art in zone_arts:
		saved.append(art.material)
		art.material = null
	await _measure_short("exp_zone_materials_off")
	for i in zone_arts.size():
		zone_arts[i].material = saved[i]
	await _measure_short("exp_baseline_3")

func _measure_short(label: String) -> void:
	var process_ms: Array[float] = []
	var start := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - start) / 1000000.0 < 5.0:
		await process_frame
		process_ms.append(float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0)
	process_ms.sort()
	var median: float = process_ms[process_ms.size() / 2] if not process_ms.is_empty() else 0.0
	var p95: float = process_ms[int(process_ms.size() * 0.95)] if not process_ms.is_empty() else 0.0
	print("VARIANT %s process_avg=%.2f median=%.2f p95=%.2f max=%.2f" % [label, _avg(process_ms), median, p95, _max(process_ms)])

func _next_distinct_legal_card(used_types: Dictionary) -> Variant:
	for action in _scene.controller.get_legal_actions():
		if str(action.get("action", "")) != "select_card":
			continue
		var card = _scene.controller.board.get_card(str(action.get("card_id", "")))
		if card != null and not used_types.has(card.type):
			return card
	return null

func _wait_level() -> Node:
	for i in 900:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			for j in 900:
				await process_frame
				if current_scene.find_child("IntroOverlay", true, false) == null \
						and not current_scene.call("is_dealing") and j > 30:
					break
			return current_scene
	return null

func _measure(label: String, zone_cards: int) -> void:
	# Reset the temporary instrumentation counters, if the level screen carries them.
	if _scene.get("_prof") != null:
		(_scene.get("_prof") as Dictionary).clear()
	var process_ms: Array[float] = []
	var draw_calls: Array[float] = []
	var objects: Array[float] = []
	var nodes: Array[float] = []
	var orphans: Array[float] = []
	var start := Time.get_ticks_usec()
	var frames := 0
	while float(Time.get_ticks_usec() - start) / 1000000.0 < SAMPLE_SECONDS:
		await process_frame
		frames += 1
		process_ms.append(float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0)
		draw_calls.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		objects.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		nodes.append(float(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		orphans.append(float(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
	var fps := float(frames) / (float(Time.get_ticks_usec() - start) / 1000000.0)
	print("STATE %s zone=%d fps=%.1f process_avg=%.2f process_max=%.2f draw=%.1f objects=%.1f nodes=%.0f orphans=%.0f" % [
		label, zone_cards, fps, _avg(process_ms), _max(process_ms), _avg(draw_calls), _avg(objects), _avg(nodes), _avg(orphans)])
	var sources := {"level": _scene.get("_prof")}
	var mascot = _scene.get("mascot")
	if mascot != null and mascot.get("_prof") != null:
		sources["mascot"] = mascot.get("_prof")
	for source in sources:
		var prof: Dictionary = sources[source]
		if prof == null:
			continue
		var rows: Array = []
		for key in prof:
			var entry: Array = prof[key]
			rows.append({"name": key, "total": float(entry[0]) / 1000.0, "calls": int(entry[1]), "worst": float(entry[2]) / 1000.0})
		rows.sort_custom(func(a, b): return a["total"] > b["total"])
		for row in rows:
			print("PROF %s %s.%s total=%.2f ms calls=%d avg=%.3f ms worst=%.2f ms" % [
				label, source, row["name"], row["total"], row["calls"], row["total"] / maxf(1.0, float(row["calls"])), row["worst"]])

func _avg(values: Array[float]) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total / maxf(1.0, float(values.size()))

func _max(values: Array[float]) -> float:
	var best := 0.0
	for v in values:
		best = maxf(best, v)
	return best
