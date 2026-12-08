extends SceneTree

## Windowed probe (short!): launches with `-- --window=...` and prints the real window size next to the
## monitor's DPI and scale, to check that the requested client size is in PHYSICAL pixels.
##   godot --path . --script tests/probe_dev_window_dpi.gd -- --window=phone20x9@109

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	for i in 12:
		await process_frame
	var game = root.get_node("Game")
	var screen := DisplayServer.window_get_current_screen()
	print("PROBE args=", OS.get_cmdline_user_args())
	print("PROBE dev_window_size=", game.dev_window_size)
	print("PROBE root.size=", root.size, " window_get_size=", DisplayServer.window_get_size(),
		" with_decorations=", DisplayServer.window_get_size_with_decorations())
	print("PROBE screen_size=", DisplayServer.screen_get_size(screen), " usable=", DisplayServer.screen_get_usable_rect(screen).size)
	print("PROBE screen_dpi=", DisplayServer.screen_get_dpi(screen), " screen_scale=", DisplayServer.screen_get_scale(screen),
		" content_scale_factor=", root.content_scale_factor)
	print("PROBE allow_hidpi=", ProjectSettings.get_setting("display/window/dpi/allow_hidpi", true))
	quit(0)
