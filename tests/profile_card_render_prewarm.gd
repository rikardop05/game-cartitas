extends SceneTree

## Measures per-face static renders and live pool prewarm without changing production code.
## Usage: godot --path . --script res://tests/profile_card_render_prewarm.gd -- [out_dir]

var _renderer: Node
var _start_usec := 0
var _last_face_usec := 0
var _face_rows: Array[Dictionary] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := ProjectSettings.globalize_path(str(args[0]) if not args.is_empty() else "res://docs/qa/perf/loading_stall/masks")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_renderer = root.get_node_or_null("CardRender3D")
	if _renderer == null or not _renderer.call("can_render"):
		printerr("CARD PREWARM PROFILE FAIL: windowed renderer required")
		quit(1)
		return
	_renderer.connect("static_ready", _on_static_ready)
	_start_usec = Time.get_ticks_usec()
	_last_face_usec = _start_usec
	_renderer.call("prewarm_start")
	while not bool(_renderer.call("prewarm_done")):
		await process_frame
	var static_end_usec := Time.get_ticks_usec()
	var pool_start_usec := static_end_usec
	await _renderer.call("prewarm_live_pool")
	var pool_end_usec := Time.get_ticks_usec()
	var report := FileAccess.open(out_dir.path_join("card_face_prewarm.csv"), FileAccess.WRITE)
	if report != null:
		report.store_line("face,elapsed_ms,total_elapsed_ms")
		for row in _face_rows:
			report.store_line("%s,%.3f,%.3f" % [
				str(row["face"]), float(row["elapsed_ms"]), float(row["total_elapsed_ms"])])
		report.store_line("STATIC_TOTAL,%.3f,%.3f" % [float(static_end_usec - _start_usec) / 1000.0, float(static_end_usec - _start_usec) / 1000.0])
		report.store_line("LIVE_POOL,%.3f,%.3f" % [float(pool_end_usec - pool_start_usec) / 1000.0, float(pool_end_usec - _start_usec) / 1000.0])
		report.store_line("TOTAL,%.3f,%.3f" % [float(pool_end_usec - _start_usec) / 1000.0, float(pool_end_usec - _start_usec) / 1000.0])
		report.close()
	print("CARD PREWARM PROFILE static_ms=%.3f pool_ms=%.3f total_ms=%.3f faces=%d" % [
		float(static_end_usec - _start_usec) / 1000.0,
		float(pool_end_usec - pool_start_usec) / 1000.0,
		float(pool_end_usec - _start_usec) / 1000.0,
		_face_rows.size()])
	quit(0)

func _on_static_ready(face: String) -> void:
	var now_usec := Time.get_ticks_usec()
	var elapsed_usec := now_usec - _last_face_usec
	_face_rows.append({
		"face": face,
		"elapsed_ms": float(elapsed_usec) / 1000.0,
		"total_elapsed_ms": float(now_usec - _start_usec) / 1000.0,
	})
	_last_face_usec = now_usec
	print("CARD PREWARM FACE face=%s ms=%.3f total_ms=%.3f" % [
		face, float(elapsed_usec) / 1000.0, float(now_usec - _start_usec) / 1000.0])
