extends SceneTree

## Profiles the Loading screen's character animation against main-thread stalls. Opens the
## loading screen for a Level and for the Menu, samples every frame (Time.get_ticks_usec frame
## time, animation frame_index, _load_target stage from the temporary _profile_log marks),
## aggregates the worst frames per stage and lists every frame above STALL_MS with the stage
## responsible and how many animation frames were lost.
## Usage (windowed: render and texture upload matter):
##   godot --path . --script res://tests/profile_loading_stall.gd -- [out_dir]
## Writes profile_loading_stall.log to out_dir (default docs/qa/perf/loading_stall).

const THROWAWAY_SAVE := "user://profile_loading_stall_save.json"
const STALL_MS := 50.0
const ANIMATION_FPS := 10.0   # LoadingScreen.FRAME_SECONDS = 0.1
const RUN_TIMEOUT_MS := 120000
const LEVEL := "8"
const MENU_SCENE := "res://scenes/main.tscn"
const LEVEL_SCENE := "res://scenes/level.tscn"
const LOADING_SCENE := "res://scenes/loading.tscn"

var _game: Node
var _log: FileAccess

func _init() -> void:
	call_deferred("_run")

func _emit(line: String) -> void:
	print(line)
	if _log != null:
		_log.store_line(line)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/perf/loading_stall"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_log = FileAccess.open(out_dir + "/profile_loading_stall.log", FileAccess.WRITE)
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node_or_null("Game")
	if _game == null:
		_emit("PROFILE FAIL no Game autoload")
		_finish(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = THROWAWAY_SAVE
	_game.progress = ProgressManager.new()
	LevelLoader.deterministic = true
	_emit("PROFILE window=%s oversample=%.1f renderer=%s method=%s" % [
		str(DisplayServer.window_get_size()), UiHelpers.ui_oversample(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method()])
	await _profile_loading("level", LEVEL_SCENE, "LevelScreen", _launch_level)
	await _frames(10)
	await _profile_loading("menu", MENU_SCENE, "MainMenu", _launch_menu)
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	_emit("PROFILE DONE")
	_finish(0)

func _finish(code: int) -> void:
	if _log != null:
		_log.close()
		_log = null
	quit(code)

func _launch_level() -> void:
	_game.start_level(LEVEL)

func _launch_menu() -> void:
	_game.pending_loading_scene = MENU_SCENE
	_game.pending_loading_is_level = false
	change_scene_to_file(LOADING_SCENE)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

# Marks whose timestamp falls inside the frame (start, end] plus the last one before it, so a
# stage that started and finished inside one long frame is still named.
func _marks_in_window(log: Array, start_abs_ms: float, end_abs_ms: float) -> Array[String]:
	var names: Array[String] = []
	for mark in log:
		var at := float(mark["msec"])
		if at > start_abs_ms and at <= end_abs_ms:
			names.append(str(mark["stage"]))
	return names

func _stage_before(log: Array, at_ms: float) -> String:
	var stage := ""
	for mark in log:
		if float(mark["msec"]) <= at_ms:
			stage = str(mark["stage"])
		else:
			break
	return stage

func _profile_loading(tag: String, target_path: String, target_name: String, launch: Callable) -> void:
	launch.call()
	var started := Time.get_ticks_msec()
	var loading: Node = null
	var frames: Array = []
	var last_usec := Time.get_ticks_usec()
	var first_usec := last_usec
	var last_change_usec := last_usec
	var longest_still_ms := 0.0
	var longest_still_stage := ""
	var frame_changes := 0
	var last_frame_index := -1
	var last_scene := ""
	var seen_loading := false
	var last_log: Array = []
	var last_load_s := 0.0
	var last_prewarm_s := 0.0
	while Time.get_ticks_msec() - started < RUN_TIMEOUT_MS:
		await process_frame
		var now := Time.get_ticks_usec()
		var start_abs := float(last_usec) / 1000.0
		var end_abs := float(now) / 1000.0
		var dt_ms := (end_abs - start_abs)
		last_usec = now
		var scene := current_scene
		if scene != null and scene.name != last_scene:
			last_scene = str(scene.name)
			_emit("SCENE %s -> %s" % [tag, last_scene])
		if loading == null or not is_instance_valid(loading):
			if scene != null and scene.name == "LoadingScreen":
				loading = scene
				seen_loading = true
			elif scene != null and scene.name == target_name:
				break
			elif Time.get_ticks_msec() - started > 10000:
				break
			else:
				continue
		var raw_log = loading.get("_profile_log")
		var log: Array = raw_log if raw_log is Array else []
		last_log = log
		last_load_s = float(loading.get("load_duration_seconds"))
		last_prewarm_s = float(loading.get("prewarm_duration_seconds"))
		var marks := _marks_in_window(log, start_abs, end_abs)
		var stage := _stage_before(log, start_abs)
		if stage == "":
			stage = "scene_change"
		var frame_index := int(loading.get("frame_index"))
		frames.append({
			"t": end_abs, "dt": dt_ms,
			"process": float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0,
			"frame_index": frame_index, "stage": stage, "marks": marks,
		})
		if frame_index != last_frame_index:
			frame_changes += 1
			var still := float(now - last_change_usec) / 1000.0
			if still > longest_still_ms:
				longest_still_ms = still
				longest_still_stage = stage
			last_frame_index = frame_index
			last_change_usec = now
		if scene != null and scene != loading and scene.name == target_name:
			break
	if not seen_loading:
		_emit("PROFILE %s FAIL the loading screen never appeared (last scene %s)" % [tag, last_scene])
		return
	if frames.is_empty():
		_emit("PROFILE %s FAIL no frame sampled" % tag)
		return
	var elapsed_ms := float(last_usec - first_usec) / 1000.0
	var durations: Array[float] = []
	var stages: Dictionary = {}
	var stall_total := 0.0
	for frame in frames:
		var dt := float(frame["dt"])
		durations.append(dt)
		var key := str(frame["stage"])
		if not stages.has(key):
			stages[key] = {"frames": 0, "total": 0.0, "max": 0.0, "over": 0, "over_sum": 0.0}
		var bucket: Dictionary = stages[key]
		bucket["frames"] += 1
		bucket["total"] += dt
		bucket["max"] = maxf(float(bucket["max"]), dt)
		if dt >= STALL_MS:
			bucket["over"] += 1
			bucket["over_sum"] += dt
			stall_total += dt
	durations.sort()
	var count := durations.size()
	var p95 := durations[mini(count - 1, int(floor(float(count) * 0.95)))]
	var worst := durations[count - 1]
	var expected_changes := elapsed_ms / 1000.0 * ANIMATION_FPS
	_emit("PROFILE %s target=%s frames=%d elapsed_ms=%.0f fps_avg=%.1f frame_ms_p95=%.1f frame_ms_max=%.1f stalls_over_%.0fms=%d stall_total_ms=%.0f load_s=%.2f prewarm_s=%.2f" % [
		tag, target_path, count, elapsed_ms, 1000.0 * float(count) / maxf(1.0, elapsed_ms),
		p95, worst, STALL_MS, _count_over(frames), stall_total, last_load_s, last_prewarm_s])
	_emit("ANIM %s frame_changes=%d expected=%.0f ratio=%.2f longest_still_ms=%.0f during=%s" % [
		tag, frame_changes, expected_changes, float(frame_changes) / maxf(0.001, expected_changes),
		longest_still_ms, longest_still_stage])
	var order: Array = stages.keys()
	order.sort_custom(func(a, b): return float(stages[a]["over_sum"]) > float(stages[b]["over_sum"]))
	for key in order:
		var bucket: Dictionary = stages[key]
		_emit("STAGE %s %-18s frames=%3d total_ms=%7.0f max_ms=%7.1f stalls=%3d stall_ms=%7.0f" % [
			tag, key, int(bucket["frames"]), float(bucket["total"]), float(bucket["max"]),
			int(bucket["over"]), float(bucket["over_sum"])])
	for frame in frames:
		if float(frame["dt"]) < STALL_MS:
			continue
		_emit("STALL %s t=%7.0fms dt=%7.1fms process=%6.1fms frame_index=%d marks=%s" % [
			tag, float(frame["t"]) - float(first_usec) / 1000.0, float(frame["dt"]),
			float(frame["process"]), int(frame["frame_index"]), str(frame["marks"])])
	var timeline := []
	for mark in last_log:
		timeline.append("%s@%.0f" % [str(mark["stage"]), float(mark["msec"]) - float(first_usec) / 1000.0])
	_emit("TIMELINE %s %s" % [tag, " ".join(PackedStringArray(timeline))])

func _count_over(frames: Array) -> int:
	var total := 0
	for frame in frames:
		if float(frame["dt"]) >= STALL_MS:
			total += 1
	return total
