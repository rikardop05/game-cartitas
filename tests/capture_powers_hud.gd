extends SceneTree

## W2.2 windowed capture of the Level HUD powers (name and stock), with one power at 0: the plain
## HUD, then (after) a tap on the empty power to show why it is off. Campaign Level 1 and an
## Endless round. Usage (short timeout!):
##   godot --path . --script tests/capture_powers_hud.gd -- <out_dir_absolute> <prefix> [pt|en]

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "landscape_740x360", "orientation": "landscape", "window": Vector2i(1480, 720)},
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(720, 1280)},
	{"tag": "portrait_360x800", "orientation": "portrait", "window": Vector2i(720, 1600)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/powers_hud"
	var prefix: String = args[1] if args.size() > 1 else "powers"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate(true)
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true  # the first-run tutorial owns Ace's bubble
	game.save_path = "user://capture_powers_hud_save.json"
	if args.size() > 2:
		game.set_locale(args[2])
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		for mode in ["level", "endless"]:
			game.progress.inventory = {"hold": 3, "undo": 0, "refresh": 2}
			game.current_level_id = "1"
			if mode == "endless":
				game.endless_run = EndlessRun.new()
				game.endless_run.power_stock = {"hold": 1, "undo": 0, "refresh": 2}
			else:
				game.endless_run = null
			var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
			root.add_child(level)
			await _frames(60)
			await _shot("%s/%s_%s_hud_%s.png" % [out, prefix, mode, view["tag"]])
			var empty := level.find_child("Power_undo", true, false) as Button
			if empty != null:
				# A real tap on the empty power (a disabled button would swallow it).
				# push_input takes window pixels; the HUD lives in the stretched 640x360 / 360x640 canvas.
				var to_window := Vector2(root.size) / root.get_visible_rect().size
				var centre := empty.get_global_rect().get_center() * to_window
				for pressed in [true, false]:
					var e := InputEventMouseButton.new()
					e.button_index = MOUSE_BUTTON_LEFT
					e.pressed = pressed
					e.position = centre
					e.global_position = centre
					root.push_input(e)
					await _frames(2)
				await _frames(10)
				await _shot("%s/%s_%s_empty_tap_%s.png" % [out, prefix, mode, view["tag"]])
			level.queue_free()
			await _frames(2)
	game.endless_run = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_powers_hud_save.json"))
	game.progress = saved_progress
	game.settings = saved_settings
	quit(0)
