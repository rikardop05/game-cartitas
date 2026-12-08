extends SceneTree

## Windowed capture of every loading composition (preview, no scene change): landscape 640x360
## (3 compositions) and portrait 360x640 (2), each shown at 1.5x. Usage:
##   godot --path . --script tests/capture_loading.gd -- <out_dir_absolute> <prefix> [pt|en]

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(960, 540), "count": 3},
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(540, 960), "count": 2},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/loading"
	var prefix: String = args[1] if args.size() > 1 else "loading"
	var saved_language := Localizer.current
	if args.size() > 2:
		Localizer.current = str(args[2])  # optional language ("pt" / "en") of the lettering
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		for index in int(view["count"]):
			LoadingScreen._test_composition = index
			var preview := load("res://scenes/loading.tscn").instantiate() as LoadingScreen
			preview.preview_only = true
			root.add_child(preview)
			await _frames(20)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s_c%d.png" % [out, prefix, view["tag"], index + 1])
			preview.queue_free()
			await process_frame
	LoadingScreen._test_composition = -1
	Localizer.current = saved_language
	quit(0)
