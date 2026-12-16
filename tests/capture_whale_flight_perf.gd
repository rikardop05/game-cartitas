extends SceneTree

## Windowed PC measurement of the deterministic Level 8 flight route from the Note9 probe.
## Usage: Godot --path . --script res://tests/capture_whale_flight_perf.gd -- <out_dir>

const WINDOW_SIZE := Vector2i(1920, 1080)
const LEVEL := '8'
const SAMPLE_SECONDS := 0.85
const SAVE_PATH := 'user://capture_whale_flight_save.json'

var _out := ''
var _game: Node
var _renderer: Node
var _log: FileAccess
var _failures: Array[String] = []

func _init() -> void:
	call_deferred('_run')

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path(str(args[0]) if args.size() > 0 else 'res://docs/qa/perf/memory_flip/whale_before')
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node_or_null('Game')
	_renderer = root.get_node_or_null('CardRender3D')
	if _game == null or _renderer == null or not bool(_renderer.call('can_render')):
		printerr('WHALE PERF FAIL: a real-window Game and CardRender3D renderer are required')
		quit(1)
		return
	_log = FileAccess.open('%s/measurements.log' % _out, FileAccess.WRITE)
	if _log == null:
		printerr('WHALE PERF FAIL: cannot open measurements.log')
		quit(1)
		return
	var old_save_path: String = _game.save_path
	var old_progress: Variant = _game.progress
	var old_orientation: String = _game.settings.get('orientation', 'portrait')
	var old_gyro: bool = _game.gyro_parallax_enabled()
	_game.save_path = SAVE_PATH
	_game.progress = ProgressManager.new()
	_game.set_gyro_parallax_enabled(false)
	await _configure_window()
	await _renderer.call('prewarm_all')
	await _frames(4)
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.call('start_level', LEVEL, true)
	var scene: Node = await _wait_level()
	if scene == null:
		_failures.append('Level 8 did not settle')
	else:
		scene.call('_juice_end_now')
		_park_mouse()
		await _wait(1.5)
		_write('BOARD level=%s cards=%d window=%s pool=%s' % [
			LEVEL, scene.controller.board.cards.size(), str(DisplayServer.window_get_size()), _pool_summary()])
		var used_types: Dictionary = {}
		for index in 7:
			var card: Variant = _next_distinct_legal_card(scene.controller, used_types)
			if card == null:
				_failures.append('distinct legal card %d was not found' % (index + 1))
				break
			used_types[card.type] = true
			await _measure_flight(scene, card, index + 1)
			if index == 2:
				await _wait(1.0)
	LevelLoader.deterministic = false
	_game.set_gyro_parallax_enabled(old_gyro)
	_game.save_path = old_save_path
	_game.progress = old_progress
	_game.settings['orientation'] = old_orientation
	_game.apply_orientation()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_log.close()
	if _failures.is_empty():
		print('WHALE PERF OK dir=%s' % _out)
		quit(0)
		return
	for failure in _failures:
		printerr('WHALE PERF FAIL: ' + failure)
	quit(1)

func _configure_window() -> void:
	_game.settings['orientation'] = 'landscape'
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(WINDOW_SIZE)
	root.size = WINDOW_SIZE
	_game.sync_content_scale()
	Engine.max_fps = 60
	await _frames(8)

func _wait_level() -> Node:
	for _i in 1200:
		await process_frame
		var scene := current_scene
		if scene != null and scene.name == 'LevelScreen' and scene.get('controller') != null:
			for j in 1200:
				await process_frame
				if scene.find_child('IntroOverlay', true, false) == null \
						and not scene.call('is_dealing') and j > 30:
					break
			return scene
	return null

func _next_distinct_legal_card(controller: Variant, used_types: Dictionary) -> Variant:
	for action in controller.get_legal_actions():
		if str(action.get('action', '')) != 'select_card':
			continue
		var card: Variant = controller.board.get_card(str(action.get('card_id', '')))
		if card != null and not used_types.has(card.type):
			return card
	return null

func _measure_flight(scene: Node, card: Variant, flight_index: int) -> void:
	var action_start := Time.get_ticks_usec()
	scene.call('_on_card', card.id)
	var sync_ms := float(Time.get_ticks_usec() - action_start) / 1000.0
	var started := Time.get_ticks_usec()
	var last := started
	var intervals: Array[float] = []
	var process_ms: Array[float] = []
	var draws: Array[float] = []
	var always_counts: Array[int] = []
	while float(Time.get_ticks_usec() - started) / 1000000.0 < SAMPLE_SECONDS:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := float(now - last) / 1000000.0
		last = now
		if dt > 0.0:
			intervals.append(dt)
		process_ms.append(float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0)
		draws.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		always_counts.append(_count_always_views())
	var worst_frame := _max(intervals) * 1000.0
	var worst_process := _max(process_ms)
	var line := 'FLIGHT index=%d card=%s face=%s frames=%d window_s=%.3f sync_ms=%.2f max_frame_ms=%.2f max_process_ms=%.2f avg_process_ms=%.2f max_draws=%.0f always_max=%d pool=%s' % [
		flight_index, str(card.id), str(card.type), intervals.size(), SAMPLE_SECONDS, sync_ms,
		worst_frame, worst_process, _mean(process_ms), _max(draws), _max_int(always_counts), _pool_summary()]
	_write(line)
	if str(card.type) == 'whale':
		_write('WHALE_MATCH index=%d card=%s frame_ms=%.2f process_ms=%.2f sync_ms=%.2f' % [
			flight_index, str(card.id), worst_frame, worst_process, sync_ms])

func _count_always_views() -> int:
	var count := 0
	for node in root.find_children('*', 'SubViewport', true, false):
		if (node as SubViewport).render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			count += 1
	return count

func _pool_summary() -> String:
	var parts: PackedStringArray = []
	for view in (_renderer.get('_pool') as Array):
		parts.append('%s:%s:%s' % [str(view.px), str(view.in_use), str(view.viewport.msaa_3d)])
	return ','.join(parts)

func _park_mouse() -> void:
	var target := Vector2(4.0, root.size.y - 4.0)
	Input.warp_mouse(target)
	var motion := InputEventMouseMotion.new()
	motion.position = target
	motion.global_position = target
	Input.parse_input_event(motion)

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += value
	return total / float(values.size())

func _max(values: Array[float]) -> float:
	var result := 0.0
	for value in values:
		result = maxf(result, value)
	return result

func _max_int(values: Array[int]) -> int:
	var result := 0
	for value in values:
		result = maxi(result, value)
	return result

func _write(line: String) -> void:
	print(line)
	_log.store_line(line)
	_log.flush()
