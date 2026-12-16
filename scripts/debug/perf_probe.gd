extends Node

## On-device performance probe for the measurement build only (docs/qa/perf/note9/PROTOCOL.md).
## Registered as the last autoload. Without the `perf_probe` export feature it frees itself in
## _ready before doing anything: no overlay, no processing, no scene or save access.
## With the feature (preset "Android Perf") it runs the same states as
## tests/capture_level_performance.gd inside the game, prints PERF lines to logcat (tag godot)
## and appends them to user://perf_probe.log. The player's save is never written: the run uses
## a throwaway save path and a fresh ProgressManager, restored at the end.

const FEATURE := "perf_probe"
const LEVEL := "8"
const SAMPLE_SECONDS := 10.0
const SETTLE_SECONDS := 3.0
const HOLD_SECONDS := 5.0
const SHOT_SECONDS := 4.0
const FLIGHT_WINDOW := 0.85
const MEMORY_SEED := 20261216
const MEMORY_FLIPS := 3
const TEMP_SAVE := "user://perf_probe_save.json"
const LOG_PATH := "user://perf_probe.log"
const LOADING_SCENE := "res://scenes/loading.tscn"
const MENU_SCENE := "res://scenes/main.tscn"
const VIEW_SCAN_EVERY := 30

var _overlay: CanvasLayer
var _label: Label
var _state := "boot"
var _overlay_frames: Array[float] = []
var _overlay_last_usec := 0
var _overlay_accum := 0.0
var _flight_intervals: Array[float] = []
var _flight_process: Array[float] = []
var _flight_draws: Array[float] = []
var _level_scene: Node
var _reloads := 0

func _ready() -> void:
	if not OS.has_feature(FEATURE):
		set_process(false)
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_overlay()
	_run.call_deferred()

# A second LevelScreen entering the tree while one is being measured invalidates the sample.
func _watch_nodes() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	if node.name != "LevelScreen" or _level_scene == null or node == _level_scene:
		return
	_reloads += 1
	_emit("PERF_SCENE_RELOAD state=%s reloads=%d old_valid=%s" % [
		_state, _reloads, str(is_instance_valid(_level_scene))])

# --- overlay -----------------------------------------------------------------------------------

func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 128
	add_child(_overlay)
	_label = Label.new()
	_label.position = Vector2(6, 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_overlay.add_child(_label)
	_overlay_last_usec = Time.get_ticks_usec()

func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	_overlay_frames.append(float(now - _overlay_last_usec) / 1000.0)
	_overlay_last_usec = now
	_overlay_accum += delta
	if _overlay_accum < 0.5:
		return
	_overlay_accum = 0.0
	var avg := _mean(_overlay_frames)
	var worst: float = _overlay_frames.max() if not _overlay_frames.is_empty() else 0.0
	_overlay_frames.clear()
	_label.text = "%d fps  %.1f/%.1f ms  dc %d\ntex %.0fM  vid %.0fM  st %.0fM\n%s" % [
		Engine.get_frames_per_second(), avg, worst,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		_mib(Performance.RENDER_TEXTURE_MEM_USED), _mib(Performance.RENDER_VIDEO_MEM_USED),
		_mib(Performance.MEMORY_STATIC), _state]

# --- scripted run ------------------------------------------------------------------------------

func _run() -> void:
	var tree := get_tree()
	_watch_nodes()
	var log_file := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if log_file != null:
		log_file.close()
	_state = "wait_menu"
	while tree.current_scene == null or tree.current_scene.scene_file_path == LOADING_SCENE:
		await tree.process_frame
	await _wait(SETTLE_SECONDS)
	var game: Node = get_node_or_null("/root/Game")
	var renderer: Node = get_node_or_null("/root/CardRender3D")
	if game == null or renderer == null:
		_emit("PERF_FAIL missing Game or CardRender3D autoload")
		return
	_emit("PERF_READY window=%s screen=%s renderer=%s pool=%d device=%s" % [
		str(DisplayServer.window_get_size()), str(DisplayServer.screen_get_size()),
		str(renderer.call("can_render")), (renderer.get("_pool") as Array).size(),
		OS.get_model_name()])
	# Throwaway profile: switch the save path first, so every write below lands in TEMP_SAVE.
	var old_save_path: String = game.save_path
	var old_progress: Variant = game.progress
	var settings: Dictionary = game.settings
	var old_settings: Dictionary = settings.duplicate(true)
	game.save_path = TEMP_SAVE
	game.progress = ProgressManager.new()
	settings["orientation"] = "landscape"
	settings["gyro_parallax"] = false
	var tilt: Node = get_node_or_null("/root/DeviceTiltService")
	if tilt != null:
		tilt.call("set_enabled", false)
	game.call("apply_orientation")
	await _wait(SETTLE_SECONDS)
	LevelLoader.deterministic = true
	game.endless_run = null
	await _run_level(game, renderer)
	_level_scene = null
	await _run_memory(renderer)
	LevelLoader.deterministic = false
	# Restore the real profile in place (other nodes hold this Dictionary) without saving.
	game.save_path = old_save_path
	game.progress = old_progress
	settings.clear()
	settings.merge(old_settings, true)
	if tilt != null:
		tilt.call("set_enabled", bool(settings.get("gyro_parallax", true)))
	game.call("apply_orientation")
	for path in [TEMP_SAVE, TEMP_SAVE + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	tree.change_scene_to_file(MENU_SCENE)
	_state = "done"
	_emit("PERF_DONE")

func _run_level(game: Node, renderer: Node) -> void:
	var tree := get_tree()
	_state = "load_level"
	# The player's path: Game.start_level goes through the loading screen, which builds the Level.
	game.call("start_level", LEVEL, true)
	var scene: Node = await _wait_level()
	if scene == null:
		_emit("PERF_FAIL level %s did not settle" % LEVEL)
		return
	_level_scene = scene
	_emit("PERF_BOARD level=%s cards=%d window=%s" % [
		LEVEL, scene.controller.board.cards.size(), str(DisplayServer.window_get_size())])
	scene.call("_juice_end_now")
	await _idle_state("levels_board_idle", renderer, "board_landscape")
	var used_types: Dictionary = {}
	for target in [3, 6, 7]:
		if not is_instance_valid(scene):
			_emit("PERF_FAIL level scene was replaced before zone=%d" % target)
			return
		while scene.controller.zone.size() < target:
			var card: Variant = _next_distinct_legal_card(scene.controller, used_types)
			if card == null:
				_emit("PERF_FAIL no distinct legal card for zone=%d" % target)
				break
			used_types[card.type] = true
			await _flight_window(scene, card, renderer)
		if target == 3:
			await _idle_state("levels_zone_3_settled", renderer, "")
		elif target == 6:
			await _idle_state("levels_zone_6_settled", renderer, "zone6_landscape")
	_emit(_summary("levels_select_and_flight", _flight_intervals, _flight_process, _flight_draws,
		[], renderer, " flights=%d" % used_types.size()))
	await _wait(1.0)

func _run_memory(renderer: Node) -> void:
	var tree := get_tree()
	_state = "load_memory"
	var game: Node = get_node_or_null("/root/Game")
	game.call("open_memory")
	for i in 600:
		await tree.process_frame
		if tree.current_scene != null and tree.current_scene.scene_file_path == "res://scenes/memory.tscn":
			break
	var scene: Node = tree.current_scene
	if scene == null or not scene.has_method("start_table"):
		_emit("PERF_FAIL memory scene not ready")
		return
	await _frames(5)
	scene.call("start_table", 5, MEMORY_SEED)
	await _frames(12)
	await _idle_state("memory_table_idle", renderer, "memory_landscape")
	var memory: MemoryGame = scene.get("game")
	for made in 3:
		var pair := _find_memory_pair(memory)
		if pair.size() != 2:
			break
		for index in pair:
			_press_memory(scene, index)
			await _frames(2)
		await _frames(24)
	await _idle_state("memory_three_pairs_settled", renderer, "")
	var intervals: Array[float] = []
	var process_ms: Array[float] = []
	var draws: Array[float] = []
	var views: Array[int] = []
	for flip in MEMORY_FLIPS:
		var pair := _find_memory_pair(memory)
		if pair.size() != 2:
			break
		_press_memory(scene, pair[0])
		await _frames(1)
		_press_memory(scene, pair[1])
		await _sample(1.5, intervals, process_ms, draws, views)
		await _wait(0.8)
	_emit(_summary("memory_pair_flip", intervals, process_ms, draws, views, renderer, ""))

# Settle, sample, then hold still while the host reads dumpsys (kept out of the fps sample).
func _idle_state(label: String, renderer: Node, shot: String) -> void:
	_state = label
	await _wait(SETTLE_SECONDS)
	_emit("PERF_BEGIN %s" % label)
	var intervals: Array[float] = []
	var process_ms: Array[float] = []
	var draws: Array[float] = []
	var views: Array[int] = []
	await _sample(SAMPLE_SECONDS, intervals, process_ms, draws, views)
	_emit(_summary(label, intervals, process_ms, draws, views, renderer, ""))
	_emit("PERF_END %s" % label)
	_emit("PERF_HOLD %s seconds=%.0f" % [label, HOLD_SECONDS])
	await _wait(HOLD_SECONDS)
	if shot != "":
		_overlay.visible = false
		await _frames(3)
		_emit("PERF_SHOT %s seconds=%.0f" % [shot, SHOT_SECONDS])
		await _wait(SHOT_SECONDS)
		_overlay.visible = true

func _flight_window(scene: Node, card: Variant, renderer: Node) -> void:
	_state = "levels_select_and_flight"
	var started := Time.get_ticks_usec()
	scene.call("_on_card", card.id)
	var sync_ms := float(Time.get_ticks_usec() - started) / 1000.0
	var views: Array[int] = []
	var intervals: Array[float] = []
	await _sample(FLIGHT_WINDOW, intervals, _flight_process, _flight_draws, views)
	_flight_intervals.append_array(intervals)
	var worst: float = intervals.max() if not intervals.is_empty() else 0.0
	_emit("PERF_ACTION card=%s type=%s sync_ms=%.2f window_frames=%d worst_ms=%.2f views_always_max=%d pool=%d" % [
		str(card.id), str(card.type), sync_ms, intervals.size(), worst * 1000.0,
		int(views.max()) if not views.is_empty() else 0, (renderer.get("_pool") as Array).size()])

func _sample(seconds: float, intervals: Array[float], process_ms: Array[float],
		draws: Array[float], views: Array[int]) -> void:
	var tree := get_tree()
	var start := Time.get_ticks_usec()
	var last := start
	var index := 0
	var always := _count_always_views()
	while float(Time.get_ticks_usec() - start) / 1000000.0 < seconds:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		var dt := float(now - last) / 1000000.0
		last = now
		if dt > 0.0:
			intervals.append(dt)
		process_ms.append(float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0)
		draws.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		if index % VIEW_SCAN_EVERY == 0:
			always = _count_always_views()
		views.append(always)
		index += 1

func _summary(label: String, intervals: Array[float], process_ms: Array[float],
		draws: Array[float], views: Array[int], renderer: Node, extra: String) -> String:
	var sorted := intervals.duplicate()
	sorted.sort()
	var count := sorted.size()
	var mean_dt := _mean(intervals)
	var worst: float = sorted[count - 1] if count > 0 else 0.0
	var p95: float = sorted[mini(count - 1, int(floor(float(count) * 0.95)))] if count > 0 else 0.0
	var slow_count := maxi(1, int(ceil(float(count) * 0.01)))
	var slow_sum := 0.0
	for i in mini(slow_count, count):
		slow_sum += float(sorted[count - 1 - i])
	var low_1 := 1.0 / maxf(0.0001, slow_sum / float(slow_count)) if count > 0 else 0.0
	return "PERF %s | frames=%d fps_avg=%.1f fps_min=%.1f fps_1pct_low=%.1f frame_ms_avg=%.2f frame_ms_p95=%.2f frame_ms_max=%.2f process_ms_avg=%.2f draw_calls_avg=%.1f views_always_avg=%.2f max=%d pool=%d tex_mib=%.1f video_mib=%.1f buffer_mib=%.1f static_mib=%.1f window=%s reloads=%d%s" % [
		label, count, 1.0 / maxf(0.0001, mean_dt), 1.0 / maxf(0.0001, worst), low_1,
		mean_dt * 1000.0, p95 * 1000.0, worst * 1000.0, _mean(process_ms), _mean(draws),
		_mean_int(views), int(views.max()) if not views.is_empty() else 0,
		(renderer.get("_pool") as Array).size(),
		_mib(Performance.RENDER_TEXTURE_MEM_USED), _mib(Performance.RENDER_VIDEO_MEM_USED),
		_mib(Performance.RENDER_BUFFER_MEM_USED), _mib(Performance.MEMORY_STATIC),
		str(DisplayServer.window_get_size()), _reloads, extra]

# --- helpers (same selection rules as tests/capture_level_performance.gd) ----------------------

func _wait_level() -> Node:
	var tree := get_tree()
	for i in 1200:
		await tree.process_frame
		var scene := tree.current_scene
		if scene != null and scene.name == "LevelScreen" and scene.get("controller") != null:
			for j in 1200:
				await tree.process_frame
				if scene.find_child("IntroOverlay", true, false) == null \
						and not scene.call("is_dealing") and j > 30:
					break
			return scene
	return null

func _next_distinct_legal_card(controller: Variant, used_types: Dictionary) -> Variant:
	for action in controller.get_legal_actions():
		if str(action.get("action", "")) != "select_card":
			continue
		var card: Variant = controller.board.get_card(str(action.get("card_id", "")))
		if card != null and not used_types.has(card.type):
			return card
	return null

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

func _press_memory(scene: Node, index: int) -> void:
	var button := scene.find_child("Card_%d" % index, true, false) as Button
	if button != null:
		button.pressed.emit()

func _count_always_views() -> int:
	var count := 0
	for node in get_tree().root.find_children("*", "SubViewport", true, false):
		if (node as SubViewport).render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			count += 1
	return count

func _emit(line: String) -> void:
	print(line)
	var file := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line("%d %s" % [Time.get_ticks_msec(), line])
	file.close()

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout

func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += value
	return total / float(values.size())

func _mean_int(values: Array[int]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0
	for value in values:
		total += value
	return float(total) / float(values.size())

func _mib(monitor: Performance.Monitor) -> float:
	return float(Performance.get_monitor(monitor)) / 1048576.0
