extends SceneTree

# W2.10 display options (PC only): the saved values and their defaults, the Display page rows in the
# menu Options (resolution only in windowed mode), VSync / FPS saved at once, and a mode / size
# change that asks "Keep these settings?" and reverts on Revert, on timeout and when the page is left.
# Runs against a throwaway save. Headless: the window calls are no-ops, the settings logic is real.

const THROWAWAY_SAVE := "user://smoke_display_settings_save.json"

var _failures: Array[String] = []
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		_fail("Game autoload unavailable")
		_finish()
		return
	var saved_path: String = _game.save_path
	var saved_settings: Dictionary = _game.settings.duplicate(true)
	var saved_fps := Engine.max_fps
	_game.save_path = THROWAWAY_SAVE
	_game.settings = {"locale": "pt", "orientation": "landscape"}
	_pure_checks()
	await _menu_checks()
	await _phone_checks()
	_game.settings = saved_settings
	_game.save_path = saved_path
	Engine.max_fps = saved_fps
	DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	_finish()

func _saved() -> Dictionary:
	return SaveManager.load(THROWAWAY_SAVE).get("settings", {})

func _pure_checks() -> void:
	var s := {}
	_check(DisplaySettings.mode(s) == "windowed" and DisplaySettings.vsync(s) and DisplaySettings.fps_limit(s) == 60,
		"defaults: windowed, VSync on, 60 FPS")
	_check(DisplaySettings.mode({"display_mode": "bogus"}) == "windowed", "an unknown mode falls back to windowed")
	_check(DisplaySettings.fps_limit({"fps_limit": 75}) == 60, "an unknown FPS limit falls back to 60")
	_check(DisplaySettings.saved_size({"window_size": [1280, 720]}, false) == Vector2i(720, 1280),
		"one saved size serves both orientations (portrait swaps it)")
	var sizes := DisplaySettings.window_sizes(Vector2i(1920, 1040), true)
	_check(sizes.has(Vector2i(1600, 900)) and not sizes.has(Vector2i(1920, 1080)),
		"only sizes that fit the monitor's client area are offered")
	_check(DisplaySettings.window_size_for({"window_size": [2560, 1440]}, Vector2i(1920, 1040), true, Vector2i(1849, 1040)) == Vector2i(1849, 1040),
		"a saved size bigger than this monitor falls back to the automatic fit")
	_check(DisplaySettings.next_in(DisplaySettings.FPS_OPTIONS, 0) == 30, "the FPS limit cycles back to 30 after Unlimited")
	_check(DisplaySettings.row_keys({"display_mode": "borderless"}).find("window_size") == -1,
		"the window size row is hidden in fullscreen")
	# VSync and FPS: applied and saved at once, no confirmation.
	DisplaySettings.change(_game, "fps_limit", 144)
	_check(Engine.max_fps == 144 and int(_saved().get("fps_limit", -1)) == 144 and not DisplaySettings.pending(),
		"the FPS limit applies and saves without asking")
	DisplaySettings.change(_game, "vsync", false)
	_check(_saved().get("vsync", true) == false and not DisplaySettings.pending(), "VSync saves without asking")
	# A mode change asks; Revert restores the previous value and nothing was saved.
	DisplaySettings.change(_game, "display_mode", "borderless")
	_check(DisplaySettings.pending() and DisplaySettings.seconds_left() == DisplaySettings.KEEP_SECONDS,
		"a mode change opens the 10 s keep countdown")
	_check(not _saved().has("display_mode"), "an unconfirmed mode change is not saved")
	DisplaySettings.change(_game, "display_mode", "exclusive")
	DisplaySettings.revert(_game)
	_check(DisplaySettings.mode(_game.settings) == "windowed" and not DisplaySettings.pending(),
		"Revert after two changes goes back to where the first one started")
	# Keep saves it.
	DisplaySettings.change(_game, "window_size", [1600, 900])
	DisplaySettings.keep(_game)
	var kept: Array = _saved().get("window_size", [])
	_check(kept.size() == 2 and int(kept[0]) == 1600 and int(kept[1]) == 900 and not DisplaySettings.pending(), "Keep saves the change")
	DisplaySettings.change(_game, "window_size", null)
	DisplaySettings.keep(_game)
	_check(not _game.settings.has("window_size"), "Automatic erases the saved size")

# A Display row opens the list of its options; this picks one entry of it (the row's list, entry `index`).
func _pick(menu: Node, row_name: String, index: int) -> void:
	var row := menu.find_child(row_name, true, false) as Button
	row.pressed.emit()
	await _frames(4)
	var choice := menu.find_child("DisplayChoice%d" % index, true, false) as Button
	_check(choice != null, "%s opens a list with entry %d" % [row_name, index])
	if choice != null:
		choice.pressed.emit()
	await _frames(4)

func _menu_checks() -> void:
	var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(6)
	menu.call("_on_options")
	await _frames(4)
	var display_row := menu.find_child("DisplayPageButton", true, false) as Button
	_check(display_row != null, "Options has a Display row on PC")
	if display_row == null:
		menu.queue_free()
		return
	display_row.pressed.emit()
	await _frames(4)
	_check(menu.find_child("DisplayModeButton", true, false) != null and menu.find_child("DisplaySizeButton", true, false) != null
		and menu.find_child("DisplayVsyncButton", true, false) != null and menu.find_child("DisplayFpsButton", true, false) != null,
		"the Display page lists mode, window size, VSync and FPS")
	var before := DisplaySettings.fps_limit(_game.settings)
	var wanted_index := (DisplaySettings.FPS_OPTIONS.find(before) + 1) % DisplaySettings.FPS_OPTIONS.size()
	await _pick(menu, "DisplayFpsButton", wanted_index)
	_check(DisplaySettings.fps_limit(_game.settings) == DisplaySettings.FPS_OPTIONS[wanted_index],
		"the FPS row opens its list and picking applies the limit")
	await _pick(menu, "DisplayModeButton", 1)  # Borderless
	_check(menu.find_child("DisplayKeepPrompt", true, false) != null and menu.find_child("DisplayKeepButton", true, false) != null
		and menu.find_child("DisplayRevertButton", true, false) != null, "a mode change shows Keep these settings? with Keep / Revert")
	(menu.find_child("DisplayRevertButton", true, false) as Button).pressed.emit()
	await _frames(4)
	_check(DisplaySettings.mode(_game.settings) == "windowed" and menu.find_child("DisplayModeButton", true, false) != null,
		"Revert restores the mode and shows the rows again")
	# Timeout: the countdown reverts by itself.
	await _pick(menu, "DisplayModeButton", 1)
	DisplaySettings._pending_deadline_ms = Time.get_ticks_msec()
	var deadline := Time.get_ticks_msec() + 3000
	while DisplaySettings.pending() and Time.get_ticks_msec() < deadline:
		await process_frame
	deadline = Time.get_ticks_msec() + 2000  # the page's countdown ticks every 0.2 s
	while menu.find_child("DisplayModeButton", true, false) == null and Time.get_ticks_msec() < deadline:
		await process_frame
	await _frames(2)
	_check(not DisplaySettings.pending() and DisplaySettings.mode(_game.settings) == "windowed", "the countdown reverts on timeout")
	_check(menu.find_child("DisplayModeButton", true, false) != null, "after the timeout the page shows its rows again")
	# While the question is open only Keep / Revert answer it; Esc / back (= close) is Revert and the
	# page stays; a second close goes back to the main rows.
	await _pick(menu, "DisplayModeButton", 1)
	_check(menu.find_child("OptionsConfirm", true, false) == null and menu.find_child("OptionsClose", true, false) == null,
		"the keep question hides the panel's check and X")
	menu.call("_on_options_close")
	await _frames(2)
	_check(not DisplaySettings.pending() and DisplaySettings.mode(_game.settings) == "windowed"
		and menu.find_child("DisplayModeButton", true, false) != null, "Esc / back on the keep question reverts and stays on the page")
	menu.call("_on_options_close")
	await _frames(2)
	_check(menu.find_child("LanguageButton", true, false) != null, "closing the Display page goes back to the main rows")
	menu.queue_free()
	await _frames(2)

# W2.9: on a phone (simulated) the extra page is Device: gyroscope (moved off the main page) and
# Vibration, which saves and gives a short buzz when turned on.
func _phone_checks() -> void:
	var tilt = root.get_node_or_null("DeviceTiltService")
	DisplaySettings.simulate_phone = true
	if tilt != null:
		tilt.set_availability_for_testing(true)
	_game.haptics_force = true
	_game.settings["haptics"] = false
	var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await _frames(6)
	menu.call("_on_options")
	await _frames(4)
	var page := menu.find_child("DisplayPageButton", true, false) as Button
	_check(page != null and page.text == Localizer.t("device_label"), "on a phone the extra row is Device")
	_check(menu.find_child("GyroParallaxButton", true, false) == null, "on a phone the gyroscope row leaves the main page")
	if page != null:
		page.pressed.emit()
		await _frames(4)
		_check(menu.find_child("DisplayModeButton", true, false) == null, "the Device page has no display rows")
		_check(tilt == null or menu.find_child("GyroParallaxButton", true, false) != null, "the Device page has the gyroscope row")
		var haptics := menu.find_child("HapticsButton", true, false) as Button
		_check(haptics != null and haptics.text == Localizer.t("settings_haptics") % Localizer.t("option_off"), "Vibration row shows its state")
		var calls: int = _game.haptic_calls
		if haptics != null:
			haptics.pressed.emit()
			await _frames(3)
		_check(_game.haptics_enabled() and bool(_saved().get("haptics", false)), "Vibration turns on and saves")
		_check(_game.haptic_calls == calls + 1, "turning Vibration on gives one short buzz")
	menu.queue_free()
	await _frames(2)
	_game.haptics_force = false
	DisplaySettings.simulate_phone = false
	if tilt != null:
		tilt.clear_availability_override_for_testing()

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
	printerr("SMOKE DISPLAY SETTINGS FAIL: %s" % message)

func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE DISPLAY SETTINGS OK")
		quit(0)
	else:
		print("SMOKE DISPLAY SETTINGS FAILED (%d)" % _failures.size())
		quit(1)
