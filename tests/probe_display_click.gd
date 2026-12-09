extends SceneTree

## Windowed probe (NOT headless) of the Video page with REAL mouse events: clicks each row at its
## centre and prints what changed. Env: SCREEN=menu|level, ORIENT=landscape|portrait.
## Usage (short timeout):
##   godot --path . --script tests/probe_display_click.gd -- <out_dir_absolute>

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _click(pos: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		# Window (OS) coordinates: the canvas_items stretch scales the design size up to the window.
		var scale := Vector2(DisplayServer.window_get_size()) / root.get_visible_rect().size
		e.position = pos * scale
		e.global_position = pos * scale
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(e)
		await _frames(2)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/display_click"
	var screen_kind := OS.get_environment("SCREEN") if OS.get_environment("SCREEN") != "" else "menu"
	var orient := OS.get_environment("ORIENT") if OS.get_environment("ORIENT") != "" else "portrait"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.save_path = "user://probe_display_click_save.json"
	game.settings["orientation"] = orient
	game.apply_orientation()
	await _frames(6)
	print("PROBE screens=", DisplayServer.get_screen_count(), " current=", DisplayServer.window_get_current_screen(),
		" client=", DisplaySettings.client_area(), " win=", DisplayServer.window_get_size(), " ", screen_kind, "/", orient)
	game.sync_content_scale()
	var host: Node
	if screen_kind == "level":
		game.current_level_id = "1"
		game.endless_run = null
		host = (load("res://scenes/level.tscn") as PackedScene).instantiate()
		root.add_child(host)
		await _frames(40)
		host.call("_on_settings")
		await _frames(8)
		host.call("_on_settings_display_page")
	else:
		host = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(host)
		await _frames(20)
		host.call("_on_options")
		await _frames(10)
		host.call("_on_open_display_page")
	await _frames(12)
	await _shot(out + "/probe_%s_%s_0.png" % [screen_kind, orient])
	for name in ["DisplaySizeButton", "DisplayMonitorButton", "DisplayModeButton", "DisplayVsyncButton", "DisplayFpsButton"]:
		var button := host.find_child(name, true, false) as Button
		if button == null:
			print("PROBE ", name, " missing")
			continue
		var before := button.text
		await _click(button.get_global_rect().get_center())
		var again := host.find_child(name, true, false) as Button
		print("PROBE ", name, " '", before, "' -> '", again.text if again != null else "<keep prompt>", "' pending=", DisplaySettings.pending(),
			" win=", DisplayServer.window_get_size(), " screen=", DisplayServer.window_get_current_screen())
		await _shot(out + "/probe_%s_%s_%s.png" % [screen_kind, orient, name])
		if DisplaySettings.pending():
			var revert := host.find_child("DisplayRevertButton", true, false) as Button
			if revert != null:
				await _click(revert.get_global_rect().get_center())
		await _frames(6)
	quit(0)
