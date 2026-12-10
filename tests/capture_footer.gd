extends SceneTree

## W2.4 windowed capture of the Level footer: the Clearing Zone at the start of Level 1 (empty), with
## two cards in it, and (portrait) the Reserve drawer opened. Usage (short timeout!):
##   godot --path . --script tests/capture_footer.gd -- <out_dir_absolute> <prefix> [pt|en]

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "landscape_740x360", "orientation": "landscape", "window": Vector2i(1480, 720)},
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(720, 1280)},
	{"tag": "portrait_360x740", "orientation": "portrait", "window": Vector2i(720, 1480)},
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
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/footer"
	var prefix: String = args[1] if args.size() > 1 else "footer"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate(true)
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true
	game.save_path = "user://capture_footer_save.json"
	if args.size() > 2:
		game.set_locale(args[2])
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		game.current_level_id = "1"
		game.endless_run = null
		var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
		root.add_child(level)
		await _frames(30)
		# After the opening plaque (real time) so Ace's how-to line is the one on screen.
		await create_timer(1.3).timeout
		await _shot("%s/%s_start_%s.png" % [out, prefix, view["tag"]])
		# Two picks from the Board (the first available cards), then the shot with the zone part-filled.
		var controller = level.get("controller")
		if controller != null:
			var picked_types: Array = []
			for card in controller.board.active_cards():
				if picked_types.size() >= 2:
					break
				if controller.board.is_blocked(card) or picked_types.has(card.type):
					continue
				picked_types.append(card.type)
				level.call("_on_card", str(card.id))
				await _frames(20)
			await create_timer(0.6).timeout
			await _shot("%s/%s_zone_%s.png" % [out, prefix, view["tag"]])
		if view["orientation"] == "portrait" and level.has_method("_set_reserve_open"):
			level.call("_set_reserve_open", true, false)
			await _frames(6)
			await _shot("%s/%s_reserve_open_%s.png" % [out, prefix, view["tag"]])
		level.queue_free()
		await _frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_footer_save.json"))
	game.progress = saved_progress
	game.settings = saved_settings
	quit(0)
