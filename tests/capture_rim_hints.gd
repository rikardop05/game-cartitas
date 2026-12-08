extends SceneTree

## W2.7 windowed capture of the rim hints (star time left + Level progress) on Level 1: at the start,
## after two picks with the clock pushed past the 3-star threshold, and in an Endless round.
## Usage (short timeout!):
##   godot --path . --script tests/capture_rim_hints.gd -- <out_dir_absolute> <prefix> [pt|en]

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
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/rim_hints"
	var prefix: String = args[1] if args.size() > 1 else "rim"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate(true)
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true
	game.save_path = "user://capture_rim_hints_save.json"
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
			game.current_level_id = "1"
			game.endless_run = EndlessRun.new() if mode == "endless" else null
			var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
			root.add_child(level)
			await _frames(30)
			await create_timer(1.3).timeout
			await _shot("%s/%s_%s_start_%s.png" % [out, prefix, mode, view["tag"]])
			if mode == "level":
				var controller = level.get("controller")
				var picked_types: Array = []
				for card in controller.board.active_cards():
					if picked_types.size() >= 2:
						break
					if controller.board.is_blocked(card) or picked_types.has(card.type):
						continue
					picked_types.append(card.type)
					level.call("_on_card", str(card.id))
					await _frames(20)
				# Past the 3-star threshold: the hint now counts down the 2-star window.
				var three := float(controller.time_thresholds.get("three_stars", 60))
				controller.timer.set_elapsed_seconds(three + 3.0)
				await create_timer(0.8).timeout
				await _shot("%s/%s_%s_later_%s.png" % [out, prefix, mode, view["tag"]])
			level.queue_free()
			await _frames(2)
	game.endless_run = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_rim_hints_save.json"))
	game.progress = saved_progress
	game.settings = saved_settings
	quit(0)
