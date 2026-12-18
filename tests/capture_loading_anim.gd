extends SceneTree

## Windowed captures of the loading animation at three moments (frames 1, 3 and 5 of the six
## frame sheet) in 1920x1080 and 1080x1920, to compare the look before/after deriving the frame
## from the elapsed time. Preview only: no scene is loaded and nothing changes screen.
## Usage:
##   godot --path . --script res://tests/capture_loading_anim.gd -- <out_dir>

const VIEWS := [
	{"tag": "1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
]
const MOMENTS := [1, 3, 5]   # frame_index of the six-frame sheet
const FRAME_TIMEOUT_MS := 3000

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_frame(preview: LoadingScreen, wanted: int) -> int:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < FRAME_TIMEOUT_MS:
		if preview.frame_index == wanted:
			return wanted
		await process_frame
	return preview.frame_index

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/perf/loading_stall/anim_fix"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_orientation = game.settings.get("orientation", "portrait")
	LoadingScreen._test_composition = 0
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		var preview := load("res://scenes/loading.tscn").instantiate() as LoadingScreen
		preview.preview_only = true
		root.add_child(preview)
		await _frames(10)
		for wanted in MOMENTS:
			var shown := await _wait_frame(preview, int(wanted))
			await RenderingServer.frame_post_draw
			var path := "%s/loading_anim_%s_f%d.png" % [out, view["tag"], shown]
			root.get_texture().get_image().save_png(path)
			print("SHOT ", path, " frame_index=", shown)
		# Catch-up check: after a stall spanning several frames, one _process must land on the
		# frame the elapsed time says (the old incremental code advanced only one frame).
		var frame_count := preview._frame_textures.size()
		var base := int(preview._elapsed / LoadingScreen.FRAME_SECONDS)
		var target := (base + 4) % frame_count
		preview.set("_elapsed", (base + 4) * LoadingScreen.FRAME_SECONDS + 0.01)
		preview._process(0.0)
		var caught := preview.frame_index == target
		print("CATCHUP %s %s expected=%d got=%d" % [view["tag"], "PASS" if caught else "FAIL", target, preview.frame_index])
		preview.queue_free()
		await process_frame
	game.settings["orientation"] = saved_orientation
	LoadingScreen._test_composition = -1
	print("CAPTURE LOADING ANIM DONE")
	quit(0)
