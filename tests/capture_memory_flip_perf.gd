extends SceneTree

## Windowed 1.5 s Memory flip measurements and matching visual snapshots.
## Usage: Godot --path . --script res://tests/capture_memory_flip_perf.gd -- <out_dir> <measure|capture> <baseline|msaa2|warm>

const DEFAULT_WINDOW_SIZE := Vector2i(1920, 1080)
const MEMORY_SEED := 20261216
const SAMPLE_SECONDS := 1.5
const WARM_PAIRS := 3
const MEASURE_PAIRS := 3
const SAVE_PATH := 'user://capture_memory_flip_save.json'

var _out := ''
var _mode := 'measure'
var _variant := 'baseline'
var _window_size := DEFAULT_WINDOW_SIZE
var _resolution_tag := '1920x1080'
var _renderer: Node
var _game: Node
var _failures: Array[String] = []
var _log: FileAccess

func _init() -> void:
	call_deferred('_run')

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path(str(args[0]) if args.size() > 0 else 'res://docs/qa/perf/memory_flip/before')
	_mode = str(args[1]) if args.size() > 1 else 'measure'
	_variant = str(args[2]) if args.size() > 2 else 'baseline'
	if args.size() > 3:
		_resolution_tag = str(args[3])
		match _resolution_tag:
			'1080x1920':
				_window_size = Vector2i(1080, 1920)
			'2960x1440':
				_window_size = Vector2i(2960, 1440)
			_:
				_resolution_tag = '1920x1080'
				_window_size = DEFAULT_WINDOW_SIZE
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null('CardRender3D')
	_game = root.get_node_or_null('Game')
	if _renderer == null or _game == null or not bool(_renderer.call('can_render')):
		printerr('MEMORY FLIP FAIL: a real-window CardRender3D renderer and Game are required')
		quit(1)
		return
	if _mode == 'compose':
		_compose_ab()
		return
	_log = FileAccess.open('%s/measurements.log' % _out, FileAccess.WRITE)
	if _log == null:
		printerr('MEMORY FLIP FAIL: cannot open measurements.log')
		quit(1)
		return
	await _configure_window()
	var prewarm_trace_available := _renderer.has_method('begin_memory_flip_trace')
	var prewarm_started_usec := Time.get_ticks_usec()
	if prewarm_trace_available:
		_renderer.call('begin_memory_flip_trace')
	await _renderer.call('prewarm_all')
	var prewarm_wall_ms := float(Time.get_ticks_usec() - prewarm_started_usec) / 1000.0
	var prewarm_events: Array = _renderer.call('end_memory_flip_trace') if prewarm_trace_available else []
	_write('[MEMFLIP-PERF] PREWARM total_ms=%.2f' % prewarm_wall_ms)
	for event in prewarm_events:
		_write('[MEMFLIP-PERF] PREWARM_EVENT stage=%s face=%s duration_ms=%.3f detail=%s' % [
			str(event.get('stage', 'unknown')), str(event.get('face', '')),
			float(int(event.get('end_usec', 0)) - int(event.get('start_usec', 0))) / 1000.0,
			str(event.get('detail', ''))])
	await _frames(3)
	await _start_memory_table()
	var scene := root.get_node_or_null('MemoryScreen')
	if scene == null:
		for child in root.get_children():
			if child.name == 'MemoryScreen':
				scene = child
				break
	if scene == null or scene.get('game') == null:
		printerr('MEMORY FLIP FAIL: MemoryScreen did not start')
		quit(1)
		return
	if _variant == 'msaa2':
		_set_pool_msaa(Viewport.MSAA_2X)
	for index in WARM_PAIRS:
		var warm_pair := _find_pair(scene.get('game') as MemoryGame)
		if warm_pair.size() != 2:
			_failures.append('warm pair %d was not found' % index)
			break
		_press_timed(scene, warm_pair[0])
		await _frames(1)
		_press_timed(scene, warm_pair[1])
		await _frames(24)
	if _variant == 'warm':
		await _warm_all_live_faces(scene)
	await _frames(30)
	_write('SETUP window=%s oversample=%.2f variant=%s pool=%s always=%d' % [
		str(DisplayServer.window_get_size()), UiHelpers.ui_oversample(), _variant, _pool_summary(), _count_always_views()])
	if _mode == 'capture':
		await _capture_flip(scene)
	else:
		await _measure_flips(scene)
	_log.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	if _failures.is_empty():
		print('MEMORY FLIP OK mode=%s variant=%s dir=%s' % [_mode, _variant, _out])
		quit(0)
		return
	for failure in _failures:
		printerr('MEMORY FLIP FAIL: ' + failure)
	quit(1)

func _configure_window() -> void:
	_game.save_path = SAVE_PATH
	_game.progress = ProgressManager.new()
	_game.settings['orientation'] = 'portrait' if _window_size.y > _window_size.x else 'landscape'
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(_window_size)
	root.size = _window_size
	_game.sync_content_scale()
	Engine.max_fps = 60
	await _frames(12)

func _start_memory_table() -> void:
	var packed := load('res://scenes/memory.tscn') as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await _frames(8)
	scene.call('start_table', 5, MEMORY_SEED)
	await _frames(12)

func _press_timed(scene: Node, index: int) -> float:
	var button := scene.find_child('Card_%d' % index, true, false) as Button
	if button == null:
		_failures.append('Card_%d button missing' % index)
		return 0.0
	var started := Time.get_ticks_usec()
	button.pressed.emit()
	return float(Time.get_ticks_usec() - started) / 1000.0

func _measure_flips(scene: Node) -> void:
	var memory := scene.get('game') as MemoryGame
	var trace_available := _renderer.has_method('begin_memory_flip_trace') and _renderer.has_method('end_memory_flip_trace')
	for flip_index in MEASURE_PAIRS:
		var pair := _find_pair(memory)
		if pair.size() != 2:
			_failures.append('measured pair %d was not found' % flip_index)
			return
		if trace_available:
			_renderer.call('begin_memory_flip_trace')
		var first_ms := _press_timed(scene, pair[0])
		await _frames(1)
		var second_ms := _press_timed(scene, pair[1])
		await _sample_flip(flip_index + 1, memory.card_type(pair[0]), pair, first_ms, second_ms)
		await _frames(48)

func _sample_flip(flip_index: int, face_name: String, pair: Array[int], first_ms: float, second_ms: float) -> void:
	var started := Time.get_ticks_usec()
	var last := started
	var intervals: Array[float] = []
	var process_ms: Array[float] = []
	var draws: Array[float] = []
	var always_counts: Array[int] = []
	var frame_samples: Array[Dictionary] = []
	var frame_index := 0
	while float(Time.get_ticks_usec() - started) / 1000000.0 < SAMPLE_SECONDS:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := float(now - last) / 1000000.0
		var frame_start_usec := last
		last = now
		if dt > 0.0:
			intervals.append(dt)
		var process_time := float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
		var draw_count := float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var always := _count_always_views()
		process_ms.append(process_time)
		draws.append(draw_count)
		always_counts.append(always)
		frame_samples.append({
			'index': frame_index,
			'start_usec': frame_start_usec,
			'end_usec': now,
			'frame_ms': dt * 1000.0,
			'process_ms': process_time,
			'draws': draw_count,
			'always': always,
		})
		if dt * 1000.0 > 20.0 or process_time > 50.0:
			_write('FLIP_FRAME flip=%d face=%s frame=%d frame_ms=%.2f process_ms=%.2f draws=%.0f always=%d' % [
				flip_index, face_name, frame_index, dt * 1000.0, process_time, draw_count, always])
		frame_index += 1
	var trace_events: Array = []
	if _renderer.has_method('end_memory_flip_trace'):
		trace_events = _renderer.call('end_memory_flip_trace')
	var peak_frame_index := _max_frame_index(frame_samples, 'frame_ms')
	var peak_process_index := _max_frame_index(frame_samples, 'process_ms')
	var peak_frame: Dictionary = frame_samples[peak_frame_index] if peak_frame_index >= 0 else {}
	if not peak_frame.is_empty():
		_write('[MEMFLIP-PERF] PEAK_FRAME flip=%d face=%s frame=%d start_usec=%d end_usec=%d frame_ms=%.2f process_ms=%.2f draws=%.0f always=%d' % [
			flip_index, face_name, peak_frame_index, int(peak_frame['start_usec']), int(peak_frame['end_usec']),
			float(peak_frame['frame_ms']), float(peak_frame['process_ms']), float(peak_frame['draws']), int(peak_frame['always'])])
	_write('[MEMFLIP-PERF] PEAK_PROCESS flip=%d frame=%d process_ms=%.2f frame_ms=%.2f draws=%.0f always=%d' % [
		flip_index, peak_process_index,
		float(frame_samples[peak_process_index]['process_ms']) if peak_process_index >= 0 else 0.0,
		float(frame_samples[peak_process_index]['frame_ms']) if peak_process_index >= 0 else 0.0,
		float(frame_samples[peak_process_index]['draws']) if peak_process_index >= 0 else 0.0,
		int(frame_samples[peak_process_index]['always']) if peak_process_index >= 0 else 0])
	for event in trace_events:
		var event_start := int(event.get('start_usec', 0))
		var event_end := int(event.get('end_usec', event_start))
		var event_frame := _event_frame_index(event_start, event_end, frame_samples)
		var frame_label := 'pre_sample' if event_frame == -2 else str(event_frame) if event_frame >= 0 else 'outside_sample'
		var peak_mark := ' peak_frame' if event_frame == peak_frame_index else ''
		_write('[MEMFLIP-PERF] EVENT flip=%d frame=%s%s stage=%s face=%s start_usec=%d duration_ms=%.3f detail=%s' % [
			flip_index, frame_label, peak_mark, str(event.get('stage', 'unknown')), str(event.get('face', '')),
			event_start, float(event_end - event_start) / 1000.0, str(event.get('detail', ''))])
	if peak_frame_index >= 0 and trace_events.size() > 0:
		var peak_event_count := 0
		for event in trace_events:
			if _event_frame_index(int(event.get('start_usec', 0)), int(event.get('end_usec', 0)), frame_samples) == peak_frame_index:
				peak_event_count += 1
		if peak_event_count == 0:
			_write('[MEMFLIP-PERF] PEAK_FRAME has no instrumented synchronous event; inspect viewport/GPU work and frame submission')
	var summary := 'FLIP flip=%d face=%s pair=%s frames=%d window_s=%.3f avg_fps=%.1f max_frame_ms=%.2f max_process_ms=%.2f avg_process_ms=%.2f max_draws=%.0f views_always_max=%d tap1_sync_ms=%.2f tap2_sync_ms=%.2f pool=%s' % [
		flip_index, face_name, str(pair), intervals.size(), SAMPLE_SECONDS,
		1.0 / maxf(0.0001, _mean(intervals)), _max(intervals) * 1000.0, _max(process_ms),
		_mean(process_ms), _max(draws), _max_int(always_counts), first_ms, second_ms, _pool_summary()]
	_write(summary)

func _max_frame_index(samples: Array[Dictionary], key: String) -> int:
	var result := -1
	var highest := -INF
	for index in samples.size():
		var value := float(samples[index].get(key, 0.0))
		if value > highest:
			highest = value
			result = index
	return result

func _event_frame_index(event_start: int, event_end: int, samples: Array[Dictionary]) -> int:
	if samples.is_empty():
		return -1
	if event_end < int(samples[0]['start_usec']):
		return -2
	for sample in samples:
		if event_start <= int(sample['end_usec']) and event_end >= int(sample['start_usec']):
			return int(sample['index'])
	return -1

func _capture_flip(scene: Node) -> void:
	var memory := scene.get('game') as MemoryGame
	var pair := _find_pair(memory)
	if pair.size() != 2:
		_failures.append('capture pair was not found')
		return
	_press_timed(scene, pair[0])
	await _frames(1)
	_press_timed(scene, pair[1])
	await _capture_frame('flip_start')
	await _frames(6)
	await _capture_frame('flip_mid')
	await _frames(6)
	await _capture_frame('flip_end')

func _capture_frame(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		_failures.append('%s: root image unavailable' % tag)
		return
	var path := '%s/%s.png' % [_out, tag]
	var error := image.save_png(path)
	if error != OK:
		_failures.append('%s: could not save %s (err %d)' % [tag, path, error])
	else:
		_write('SHOT %s size=%dx%d' % [path, image.get_width(), image.get_height()])

func _warm_all_live_faces(scene: Node) -> void:
	var memory := scene.get('game') as MemoryGame
	var button := scene.find_child('Card_0', true, false) as Button
	if button == null:
		_failures.append('cannot find a card size for live face warmup')
		return
	var scale := root.get_viewport().get_final_transform().get_scale()
	var px := Vector2i(roundi(button.size.x * scale.x), roundi(button.size.y * scale.y))
	var faces: Dictionary = {'back': true}
	for index in memory.card_count():
		faces[memory.card_type(index)] = true
	for face in faces.keys():
		var started := Time.get_ticks_usec()
		var view = _renderer.call('acquire_live', str(face), px)
		await RenderingServer.frame_post_draw
		if view != null:
			_renderer.call('release_live', view)
		_write('WARM face=%s wall_ms=%.2f pool=%s' % [str(face), float(Time.get_ticks_usec() - started) / 1000.0, _pool_summary()])
		await _frames(1)

func _set_pool_msaa(mode: int) -> void:
	var pool: Array = _renderer.get('_pool')
	for view in pool:
		if view.viewport != null and is_instance_valid(view.viewport):
			view.viewport.msaa_3d = mode
	_write('VARIANT msaa=%s' % str(mode))

func _find_pair(memory: MemoryGame) -> Array[int]:
	for i in memory.card_count():
		if memory.card_state(i) != MemoryGame.CardState.DOWN:
			continue
		var face := memory.card_type(i)
		if face == MemoryGame.JOKER_TYPE:
			continue
		for j in range(i + 1, memory.card_count()):
			if memory.card_state(j) == MemoryGame.CardState.DOWN and memory.card_type(j) == face:
				return [i, j]
	return []

func _count_always_views() -> int:
	var count := 0
	for node in root.find_children('*', 'SubViewport', true, false):
		if (node as SubViewport).render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			count += 1
	return count

func _pool_summary() -> String:
	var parts: PackedStringArray = []
	var pool: Array = _renderer.get('_pool')
	for view in pool:
		parts.append('%s:%s:%s' % [str(view.px), str(view.in_use), str(view.viewport.msaa_3d)])
	return ','.join(parts)

func _compose_ab() -> void:
	var base := _out
	var before_dir := base.path_join('before').path_join(_resolution_tag)
	var after_dir := base.path_join('after').path_join(_resolution_tag)
	if DirAccess.dir_exists_absolute(before_dir.path_join('capture')):
		before_dir = before_dir.path_join('capture')
	if DirAccess.dir_exists_absolute(after_dir.path_join('capture')):
		after_dir = after_dir.path_join('capture')
	if not DirAccess.dir_exists_absolute(before_dir):
		before_dir = base.path_join('before')
		after_dir = base.path_join('after')
	var tags := ['flip_start', 'flip_mid', 'flip_end']
	for tag in tags:
		var before := Image.load_from_file(before_dir.path_join('%s.png' % tag))
		var after := Image.load_from_file(after_dir.path_join('%s.png' % tag))
		if before == null or after == null or before.is_empty() or after.is_empty() or before.get_size() != after.get_size():
			printerr('MEMORY FLIP FAIL: matching before/after %s images are required' % tag)
			quit(1)
			return
		var composite := Image.create(before.get_width() * 2, before.get_height(), false, Image.FORMAT_RGBA8)
		composite.blit_rect(before, Rect2i(Vector2i.ZERO, before.get_size()), Vector2i.ZERO)
		composite.blit_rect(after, Rect2i(Vector2i.ZERO, after.get_size()), Vector2i(before.get_width(), 0))
		var error := composite.save_png(base.path_join('ab_%s_%s.png' % [tag, _resolution_tag]))
		if error != OK:
			printerr('MEMORY FLIP FAIL: could not save AB %s (err %d)' % [tag, error])
			quit(1)
			return
		var card_crop := Rect2i(80, 100, 720, 830) if _window_size.y > _window_size.x else Rect2i(540, 120, 1150, 940)
		var before_crop := before.get_region(card_crop)
		var after_crop := after.get_region(card_crop)
		var focused := Image.create(card_crop.size.x * 2, card_crop.size.y, false, Image.FORMAT_RGBA8)
		focused.blit_rect(before_crop, Rect2i(Vector2i.ZERO, card_crop.size), Vector2i.ZERO)
		focused.blit_rect(after_crop, Rect2i(Vector2i.ZERO, card_crop.size), Vector2i(card_crop.size.x, 0))
		error = focused.save_png(base.path_join('ab_cards_%s_%s.png' % [tag, _resolution_tag]))
		if error != OK:
			printerr('MEMORY FLIP FAIL: could not save focused AB %s (err %d)' % [tag, error])
			quit(1)
			return
		print('MEMORY FLIP AB OK %s' % tag)
	quit(0)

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
	if _log != null:
		_log.store_line(line)
		_log.flush()
