extends SceneTree

## Windowed frame-rate probe of the ambient weather: the same scene with the effects off and on,
## vsync disabled so the frame time is the real cost. Usage (short timeout, <= 30 s):
##   godot --path . --script tests/probe_ambient_fps.gd
## Prints PROBE lines: <scene> fx=off|on fps=<avg> frame_ms=<avg> max_ms=<worst>.

const SECONDS := 1.6

func _init() -> void:
	call_deferred("_run")

func _measure(label: String, fx_on: bool, game: Node) -> void:
	game.set_ambient_fx_enabled(fx_on)
	for i in 20:
		await process_frame
	var frames := 0
	var worst := 0.0
	var started := Time.get_ticks_usec()
	var last := started
	while float(Time.get_ticks_usec() - started) < SECONDS * 1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, float(now - last) / 1000.0)
		last = now
		frames += 1
	var total := float(last - started) / 1000000.0
	print("PROBE %s fx=%s fps=%.0f frame_ms=%.2f max_ms=%.1f" % [label, "on" if fx_on else "off", frames / total, 1000.0 * total / frames, worst])

func _run() -> void:
	var game = root.get_node("Game")
	game.save_path = "user://probe_ambient_save.json"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	for view in [{"tag": "portrait", "win": Vector2i(540, 960)}, {"tag": "landscape", "win": Vector2i(960, 540)}]:
		game.settings["orientation"] = view["tag"]
		DisplayServer.window_set_size(view["win"])
		root.size = view["win"]
		game.sync_content_scale()
		await process_frame
		var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(menu)
		for i in 15:
			await process_frame
		await _measure("menu_%s" % view["tag"], false, game)
		await _measure("menu_%s" % view["tag"], true, game)
		menu.queue_free()
		await process_frame
		# Autumn (leaves + embers + gusts) is the heaviest scene: level 5 uses background_autumn.
		game.current_level_id = "5"
		game.endless_run = null
		var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
		root.add_child(level)
		for i in 40:
			await process_frame
		await _measure("level5_%s" % view["tag"], false, game)
		await _measure("level5_%s" % view["tag"], true, game)
		level.queue_free()
		await process_frame
	game.set_ambient_fx_enabled(true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://probe_ambient_save.json"))
	quit(0)
