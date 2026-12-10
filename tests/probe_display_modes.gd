extends SceneTree

## W2.10 windowed probe (not headless): applies each window mode for real and reverts, checks the
## saved window size and the Alt+Enter / F11 toggle. Throwaway save; restores windowed at the end.
##   godot --path . --script tests/probe_display_modes.gd

const THROWAWAY_SAVE := "user://probe_display_modes_save.json"

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _report(label: String) -> void:
	print("PROBE %s: mode=%d size=%s screen=%d max_fps=%d vsync=%d" % [label, DisplayServer.window_get_mode(),
		str(DisplayServer.window_get_size()), DisplayServer.window_get_current_screen(), Engine.max_fps,
		DisplayServer.window_get_vsync_mode()])

func _run() -> void:
	var game = root.get_node("Game")
	var saved_settings: Dictionary = game.settings.duplicate(true)
	var saved_path: String = game.save_path
	game.save_path = THROWAWAY_SAVE
	game.settings = {"locale": "pt", "orientation": "landscape"}
	game.apply_orientation()
	await _frames(10)
	_report("start")
	print("PROBE client_area=%s screens=%d sizes=%s" % [str(DisplaySettings.client_area()), DisplayServer.get_screen_count(),
		str(DisplaySettings.window_sizes(DisplaySettings.client_area(), true))])
	DisplaySettings.change(game, "window_size", [960, 540])
	await _frames(10)
	_report("size 960x540 (pending=%s)" % DisplaySettings.pending())
	DisplaySettings.keep(game)
	DisplaySettings.change(game, "display_mode", "borderless")
	await _frames(20)
	_report("borderless")
	DisplaySettings.change(game, "display_mode", "exclusive")
	await _frames(20)
	_report("exclusive")
	DisplaySettings.revert(game)
	await _frames(20)
	_report("reverted")
	var key := InputEventKey.new()
	key.keycode = KEY_F11
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(20)
	_report("after F11 (saved mode=%s)" % DisplaySettings.mode(game.settings))
	var alt_enter := InputEventKey.new()
	alt_enter.keycode = KEY_ENTER
	alt_enter.alt_pressed = true
	alt_enter.pressed = true
	Input.parse_input_event(alt_enter)
	await _frames(20)
	_report("after Alt+Enter (saved mode=%s)" % DisplaySettings.mode(game.settings))
	DisplaySettings.change(game, "fps_limit", 30)
	DisplaySettings.change(game, "vsync", false)
	await _frames(4)
	_report("fps 30 vsync off")
	game.settings = saved_settings
	game.save_path = saved_path
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	quit(0)
