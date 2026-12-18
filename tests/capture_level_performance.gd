extends SceneTree

## Windowed performance capture for the level card renderer regression.
## Usage: godot --path . --script res://tests/capture_level_performance.gd [out_dir] [level]

const DEFAULT_OUT := "res://docs/qa/perf/before"
const LEVEL := "8"
const WINDOW_SIZE := Vector2i(1920, 1080)
const SAMPLE_SECONDS := 3.0
const MEMORY_SEED := 20261216
const SAVE_PATH := "user://capture_level_performance_save.json"

var _out := ""
var _renderer: Node
var _game: Node
var _created_viewports := 0
var _created_views: Array[String] = []
var _resize_events: Array[String] = []
var _size_by_view: Dictionary = {}
var _last_used_by_view: Dictionary = {}
var _profile_only := false

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path(args[0] if args.size() > 0 else DEFAULT_OUT)
	var level := args[1] if args.size() > 1 else LEVEL
	_profile_only = args.size() > 2 and args[2] == "profile_only"
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	_game = root.get_node_or_null("Game")
	if _renderer == null or _game == null or not _renderer.call("can_render"):
		printerr("PERF FAIL: a real-window game and CardRender3D renderer are required")
		quit(1)
		return
	var clean_log := FileAccess.open("%s/measurements.log" % _out, FileAccess.WRITE)
	if clean_log != null:
		clean_log.close()
	_renderer.child_entered_tree.connect(_on_renderer_child_entered)
	await _renderer.call("prewarm_all")
	_created_viewports = 0
	_created_views.clear()
	_resize_events.clear()
	_size_by_view.clear()
	_last_used_by_view.clear()
	for view in (_renderer.get("_pool") as Array):
		_last_used_by_view[int(view.get_instance_id())] = int(view.last_used)
	await _configure_window()
	await _capture_levels(level)
	if not _profile_only:
		await _capture_memory()
	_write_capture_log()
	print("PERF OK dir=%s actual_window=%s" % [_out, str(DisplayServer.window_get_size())])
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

func _capture_levels(level: String) -> void:
	var old_save_path: String = _game.save_path
	var old_progress = _game.progress
	var old_orientation: String = _game.settings.get("orientation", "portrait")
	var old_gyro: bool = _game.gyro_parallax_enabled()
	_game.save_path = SAVE_PATH
	_game.progress = ProgressManager.new()
	_game.set_gyro_parallax_enabled(false)
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.current_level_id = level
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level()
	if scene == null:
		printerr("PERF FAIL: level %s did not settle" % level)
		return
	await _keep_focus(scene)
	print("PERF BOARD: level=%s cards=%d" % [level, scene.controller.board.cards.size()])
	_park_mouse()
	scene.call("_juice_end_now")
	await _wait(1.5)
	await _measure_state("levels_board_idle", scene, SAMPLE_SECONDS)
	var used_types: Dictionary = {}
	var flight_sampled := false
	for target_count in [3, 6]:
		while scene.controller.zone.size() < target_count:
			var card: Variant = _next_distinct_legal_card(scene.controller, used_types)
			if card == null:
				printerr("PERF FAIL: could not select %d distinct zone cards" % target_count)
				break
			used_types[card.type] = true
			if target_count == 6 and scene.controller.zone.size() == 5:
				var flight_action: Callable = func(): _invoke_select(scene, card)
				await _measure_state("levels_select_and_flight", scene, 1.5, flight_action)
				flight_sampled = true
				await _wait(0.85)
			else:
				_invoke_select(scene, card)
				await _wait(0.85)
		if target_count == 3 or target_count == 6:
			await _measure_state("levels_zone_%d_settled" % target_count, scene, SAMPLE_SECONDS)
			if target_count == 6:
				await _measure_repeat_render(scene)
				var capture_stage := "before" if _out.replace("\\", "/").ends_with("/before") else "after"
				await _capture_game("zone_%s_1920x1080.png" % capture_stage)
	if not flight_sampled:
		printerr("PERF FAIL: flight sample was not reached while filling the Zone")
	scene.queue_free()
	await _frames(3)
	LevelLoader.deterministic = false
	_game.set_gyro_parallax_enabled(old_gyro)
	_game.save_path = old_save_path
	_game.progress = old_progress
	_game.settings["orientation"] = old_orientation
	_game.apply_orientation()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _capture_memory() -> void:
	var packed := load("res://scenes/memory.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await _frames(5)
	scene.call("start_table", 5, MEMORY_SEED)
	await _frames(12)
	await _wait(1.5)
	await _measure_state("memory_table_idle", scene, SAMPLE_SECONDS)
	var game: MemoryGame = scene.get("game")
	var made_pairs := 0
	while made_pairs < 3:
		var pair := _find_memory_pair(game)
		if pair.size() != 2:
			break
		for index in pair:
			var button := scene.find_child("Card_%d" % int(index), true, false) as Button
			if button != null:
				button.pressed.emit()
				await _frames(2)
		await _frames(24)
		made_pairs += 1
	await _measure_state("memory_three_pairs_settled", scene, SAMPLE_SECONDS)
	var pair := _find_memory_pair(game)
	if pair.size() == 2:
		var first := scene.find_child("Card_%d" % pair[0], true, false) as Button
		var second := scene.find_child("Card_%d" % pair[1], true, false) as Button
		if first != null:
			first.pressed.emit()
			await _frames(1)
		if second != null:
			second.pressed.emit()
		await _measure_state("memory_pair_flip", scene, 1.5)
	await _capture_game("memory_reference_1920x1080.png")
	scene.queue_free()
	await _frames(3)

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

func _next_distinct_legal_card(controller: Variant, used_types: Dictionary) -> Variant:
	for action in controller.get_legal_actions():
		if str(action.get("action", "")) != "select_card":
			continue
		var card = controller.board.get_card(str(action.get("card_id", "")))
		if card != null and not used_types.has(card.type):
			return card
	return null

func _invoke_select(scene: Node, card: Variant) -> void:
	var before_created := _created_viewports
	var start := Time.get_ticks_usec()
	scene.call("_on_card", card.id)
	var elapsed_ms := float(Time.get_ticks_usec() - start) / 1000.0
	var line := "ACTION card=%s type=%s sync_ms=%.2f viewports_created=%d" % [
		str(card.id), str(card.type), elapsed_ms, _created_viewports - before_created]
	print("PERF " + line)
	_append_log(line)

func _find_memory_pair(game: MemoryGame) -> Array[int]:
	for i in game.card_count():
		if game.card_state(i) != MemoryGame.CardState.DOWN:
			continue
		var type := game.card_type(i)
		if type == MemoryGame.JOKER_TYPE:
			continue
		for j in range(i + 1, game.card_count()):
			if game.card_state(j) == MemoryGame.CardState.DOWN and game.card_type(j) == type:
				return [i, j]
	return []

func _measure_state(label: String, scene: Node, seconds: float, action: Callable = Callable()) -> void:
	var intervals: Array[float] = []
	var process_ms: Array[float] = []
	var draw_calls: Array[float] = []
	var viewport_counts: Array[int] = []
	var live_counts: Array[int] = []
	var acquisitions := 0
	var before_created := _created_viewports
	var before_resizes := _resize_events.size()
	var start_usec := Time.get_ticks_usec()
	var last_usec := start_usec
	var sample_index := 0
	var cached_counts: Dictionary = _viewport_snapshot()
	var action_sync_ms := 0.0
	if action.is_valid():
		var action_start := Time.get_ticks_usec()
		action.call()
		action_sync_ms = float(Time.get_ticks_usec() - action_start) / 1000.0
	while float(Time.get_ticks_usec() - start_usec) / 1000000.0 < seconds:
		await process_frame
		_scan_view_sizes()
		var now := Time.get_ticks_usec()
		var dt := float(now - last_usec) / 1000000.0
		last_usec = now
		if dt > 0.0:
			intervals.append(dt)
		process_ms.append(float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0)
		draw_calls.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		if sample_index % 15 == 0:
			cached_counts = _viewport_snapshot()
		viewport_counts.append(int(cached_counts["always"]))
		live_counts.append(int(cached_counts["live_in_use"]))
		acquisitions += _count_acquisition_updates()
		sample_index += 1
	var avg_fps: float = 1.0 / (float(intervals.reduce(func(a, b): return a + b, 0.0)) / maxf(1.0, float(intervals.size())))
	var min_fps: float = 1.0 / maxf(0.0001, float(intervals.max()) if not intervals.is_empty() else 0.0)
	var avg_process_ms: float = float(process_ms.reduce(func(a, b): return a + b, 0.0)) / maxf(1.0, float(process_ms.size()))
	var max_process_ms: float = float(process_ms.max()) if not process_ms.is_empty() else 0.0
	var avg_draw_calls: float = float(draw_calls.reduce(func(a, b): return a + b, 0.0)) / maxf(1.0, float(draw_calls.size()))
	var avg_always: float = float(viewport_counts.reduce(func(a, b): return a + b, 0)) / maxf(1.0, float(viewport_counts.size()))
	var max_always: int = int(viewport_counts.max()) if not viewport_counts.is_empty() else 0
	var max_live: int = int(live_counts.max()) if not live_counts.is_empty() else 0
	var pool_size := (_renderer.get("_pool") as Array).size()
	var summary := "%s | fps_avg=%.1f fps_min=%.1f process_ms_avg=%.2f process_ms_max=%.2f draw_calls_avg=%.1f viewports_always_avg=%.2f max=%d live_in_use_max=%d pool=%d acquire_updates=%d new_views=%d resize_events=%d action_sync_ms=%.2f" % [
		label, avg_fps, min_fps, avg_process_ms, max_process_ms, avg_draw_calls,
		avg_always, max_always, max_live, pool_size, acquisitions,
		_created_viewports - before_created, _resize_events.size() - before_resizes, action_sync_ms]
	print("PERF " + summary)
	_append_log(summary)

func _measure_repeat_render(scene: Node) -> void:
	var total_ms := 0.0
	var max_ms := 0.0
	var before_used: Dictionary = {}
	for view in (_renderer.get("_pool") as Array):
		before_used[int(view.get_instance_id())] = int(view.last_used)
	for i in 10:
		var started := Time.get_ticks_usec()
		scene.call("render")
		var elapsed := float(Time.get_ticks_usec() - started) / 1000.0
		total_ms += elapsed
		max_ms = maxf(max_ms, elapsed)
	var reacquired := 0
	for view in (_renderer.get("_pool") as Array):
		if int(view.last_used) > int(before_used.get(int(view.get_instance_id()), 0)):
			reacquired += 1
	var line := "repeat_render calls=10 avg_sync_ms=%.2f max_sync_ms=%.2f live_views_reacquired=%d" % [
		total_ms / 10.0, max_ms, reacquired]
	print("PERF " + line)
	_append_log(line)

func _viewport_snapshot() -> Dictionary:
	var always := 0
	var live_in_use := 0
	for node in _all_nodes(root):
		if node is SubViewport and node.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			always += 1
	var pool: Array = _renderer.get("_pool")
	for view in pool:
		if bool(view.in_use):
			live_in_use += 1
	for view in (_renderer.get("_shared") as Dictionary).values():
		if bool(view.in_use):
			live_in_use += 1
	var static_view: SubViewport = _renderer.get("_static_view")
	if static_view != null and static_view.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
		live_in_use += 1
	return {"always": always, "live_in_use": live_in_use}

func _all_nodes(node: Node) -> Array[Node]:
	var result: Array[Node] = [node]
	for child in node.get_children():
		result.append_array(_all_nodes(child))
	return result

func _count_acquisition_updates() -> int:
	var changes := 0
	for view in (_renderer.get("_pool") as Array):
		var id := int(view.get_instance_id())
		var last_used := int(view.last_used)
		if last_used > int(_last_used_by_view.get(id, 0)):
			changes += 1
			_last_used_by_view[id] = last_used
	for view in (_renderer.get("_shared") as Dictionary).values():
		var id := int(view.get_instance_id())
		var last_used := int(view.last_used)
		if last_used > int(_last_used_by_view.get(id, 0)):
			changes += 1
			_last_used_by_view[id] = last_used
	return changes

func _on_renderer_child_entered(node: Node) -> void:
	if not node is SubViewport:
		return
	_created_viewports += 1
	var id := int(node.get_instance_id())
	_size_by_view[id] = (node as SubViewport).size
	var note := "created id=%d size=%s at=%dms" % [id, str((node as SubViewport).size), Time.get_ticks_msec()]
	_created_views.append(note)

func _scan_view_sizes() -> void:
	for child in _renderer.get_children():
		if not child is SubViewport:
			continue
		var vp := child as SubViewport
		var id := int(vp.get_instance_id())
		var old_size: Vector2i = _size_by_view.get(id, vp.size)
		if old_size != vp.size:
			var note := "resized id=%d %s->%s at=%dms" % [id, str(old_size), str(vp.size), Time.get_ticks_msec()]
			_resize_events.append(note)
			_size_by_view[id] = vp.size

func _capture_game(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s" % [_out, name]
	var err := image.save_png(path)
	print("SHOT %s %dx%d error=%d" % [path, image.get_width(), image.get_height(), err])
	_append_log("SHOT %s %dx%d error=%d" % [path, image.get_width(), image.get_height(), err])

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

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

func _append_log(line: String) -> void:
	var file := FileAccess.open("%s/measurements.log" % _out, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open("%s/measurements.log" % _out, FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line(line)
	file.close()

func _write_capture_log() -> void:
	_append_log("TOTAL new_viewports=%d resizes=%d" % [_created_viewports, _resize_events.size()])
	for item in _created_views:
		_append_log("VIEW " + item)
	for item in _resize_events:
		_append_log("VIEW " + item)
