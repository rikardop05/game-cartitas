extends SceneTree

## W2.10 Video page with REAL mouse events (press + release at the centre of each control, scaled to window
## pixels like the OS does), in the main menu Options and in the Level gear panel, landscape and portrait:
##  - Mode / Resolution / FPS limit (and Monitor when there are 2+ screens) open a LIST of what the row
##    offers; VSync still toggles. Picking an entry applies it, and for mode / resolution / monitor opens
##    "Keep these settings?" naming the new value; Revert goes back, Keep saves.
##  - The check / X on an open list close the list without changing anything.
##  - Embedded in the editor / --window: Mode, Resolution and Monitor say so, are disabled, and do nothing.
##  - Texts: the size row is "Resolution" and shows the automatic size; a size saved on a bigger monitor
##    does not leave the row stuck on "automatic -> automatic".

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check(ok: bool, message: String) -> bool:
	if ok:
		print("PASS " + message)
	else:
		_failures.append(message)
		printerr("FAIL " + message)
	return ok

func _click(c: Control) -> void:
	var pos := c.get_global_rect().get_center()
	# Window pixels per design pixel (the canvas_items stretch); root.size also works headless.
	var scale := Vector2(root.size) / root.get_visible_rect().size
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos * scale
		e.global_position = pos * scale
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(e)
		await _frames(2)

func _open_page(host: Node, kind: String) -> void:
	DisplaySettings.close_picker()
	if kind == "level":
		host.call("_on_settings")
		await _frames(8)
		host.call("_on_settings_display_page")
	else:
		host.call("_on_options")
		await _frames(8)
		host.call("_on_open_display_page")
	await _frames(10)

func _find(host: Node, node_name: String) -> Control:
	return host.find_child(node_name, true, false) as Control

# Open the list of a row, pick the first entry that is not the current one (among the visible four), and
# return the picked value.
func _pick_other(host: Node, row_name: String, key: String, landscape: bool, tag: String):
	var row := _find(host, row_name) as Button
	if not _check(row != null and not row.disabled, "%s: %s is on the page and enabled" % [tag, row_name]):
		return null
	await _click(row)
	var scroll := _find(host, "DisplayChoiceScroll")
	if not _check(scroll != null and DisplaySettings.picking() and DisplaySettings.picker_key() == key,
			"%s: a real click on %s opens its list" % [tag, row_name]):
		return null
	var options := DisplaySettings.picker_options(key, landscape)
	_check(host.find_children("DisplayChoice*", "Button", true, false).size() == options.size(),
		"%s: the %s list has one plate per option (%d)" % [tag, key, options.size()])
	_check(_find(host, "DisplayPickCaption") != null, "%s: the list has a heading" % tag)
	var current := DisplaySettings.picker_current_index(root.get_node("Game").settings, key, landscape)
	var chosen := -1
	for i in mini(options.size(), 4):
		if i != current:
			chosen = i
			break
	if not _check(chosen >= 0, "%s: the %s list offers something other than the current value" % [tag, key]):
		return null
	var plate := _find(host, "DisplayChoice%d" % chosen) as Button
	await _click(plate)
	_check(not DisplaySettings.picking(), "%s: picking from the %s list closes it" % [tag, key])
	return options[chosen]["value"]

func _run() -> void:
	if not DisplaySettings.is_supported():
		print("SMOKE DISPLAY CLICK SKIPPED (not a PC build)")
		quit(0)
		return
	var game = root.get_node("Game")
	game.save_path = "user://smoke_display_click_save.json"
	var saved_settings: Dictionary = game.settings.duplicate(true)
	var saved_fps := Engine.max_fps
	var saved_vsync := DisplayServer.window_get_vsync_mode()
	DisplaySettings.lock_override = 0  # the real environment may itself be the editor

	# Texts (no clicks needed).
	game.settings.erase("window_size")
	game.settings.erase("display_mode")
	Localizer.current = "pt"
	_check(DisplaySettings.size_text(game.settings, true).begins_with("Resolução: Auto"),
		"PT size row reads 'Resolução: Auto...' when automatic (%s)" % DisplaySettings.size_text(game.settings, true))
	game.settings["window_size"] = [640, 360]
	_check(DisplaySettings.size_text(game.settings, true) == "Resolução: 640x360", "PT size row shows the chosen size")
	Localizer.current = "en"
	_check(DisplaySettings.size_text(game.settings, true) == "Resolution: 640x360", "EN size row is 'Resolution: 640x360'")
	Localizer.current = "pt"
	game.settings["window_size"] = [99999, 56250]  # picked on a bigger monitor
	_check(DisplaySettings.next_size(game.settings, true) != null, "a size this monitor cannot show steps on to a real size")
	_check(DisplaySettings.size_text(game.settings, true).begins_with("Resolução: Auto"), "a size this monitor cannot show reads as automatic")
	game.settings.erase("window_size")

	# Locked rows (editor / --window): text, disabled, no change.
	for reason in [1, 2]:
		DisplaySettings.lock_override = reason
		_check(DisplaySettings.mode_text(game.settings).contains(DisplaySettings.locked_value_text()), "locked %d: Mode row says why" % reason)
		_check(DisplaySettings.size_text(game.settings, true).contains(DisplaySettings.locked_value_text()), "locked %d: Resolution row says why" % reason)
		_check(DisplaySettings.monitor_text(game.settings).contains(DisplaySettings.locked_value_text()), "locked %d: Monitor row says why" % reason)
		DisplaySettings.change(game, "display_mode", "borderless")
		_check(not DisplaySettings.pending() and DisplaySettings.mode(game.settings) == "windowed", "locked %d: a mode change is refused, no countdown" % reason)
	DisplaySettings.lock_override = 1
	Localizer.current = "en"
	_check(DisplaySettings.size_text(game.settings, true) == "Resolution: not in the editor", "EN lock text is short ('%s')" % DisplaySettings.size_text(game.settings, true))
	Localizer.current = "pt"
	DisplaySettings.lock_override = 0

	for kind in ["menu", "level"]:
		for orient in ["landscape", "portrait"]:
			var landscape: bool = orient == "landscape"
			game.settings["orientation"] = orient
			game.apply_orientation()
			await _frames(4)
			var host: Node
			if kind == "level":
				game.current_level_id = "1"
				game.endless_run = null
				host = (load("res://scenes/level.tscn") as PackedScene).instantiate()
			else:
				host = (load("res://scenes/main.tscn") as PackedScene).instantiate()
			root.add_child(host)
			await _frames(30)
			var tag := "%s/%s" % [kind, orient]
			# The screen decides its own layout from the viewport shape (the headless viewport is square).
			landscape = bool(host.call("_landscape")) if kind == "menu" else bool(host.get("_is_landscape"))

			# VSync toggles in place.
			await _open_page(host, kind)
			var vsync := _find(host, "DisplayVsyncButton") as Button
			var vsync_before := vsync.text
			await _click(vsync)
			_check((_find(host, "DisplayVsyncButton") as Button).text != vsync_before, "%s: a real click on VSync toggles it" % tag)

			# FPS limit (applies at once, no countdown), then the list scrolls.
			var fps_value = await _pick_other(host, "DisplayFpsButton", "fps_limit", landscape, tag)
			_check(fps_value != null and not DisplaySettings.pending() and DisplaySettings.fps_limit(game.settings) == int(fps_value),
				"%s: picking an FPS limit applies it with no countdown" % tag)
			var fps_row := _find(host, "DisplayFpsButton") as Button
			await _click(fps_row)
			var scroll := _find(host, "DisplayChoiceScroll") as ScrollContainer
			if _check(scroll != null, "%s: the FPS list opens again" % tag):
				await _frames(3)
				_check(scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page,
					"%s: a list longer than four plates scrolls (5 FPS options)" % tag)
				# The check closes the list and changes nothing.
				var fps_now := DisplaySettings.fps_limit(game.settings)
				await _click(_find(host, "OptionsConfirm" if kind == "menu" else "SettingsClose"))
				_check(not DisplaySettings.picking() and _find(host, "DisplayModeButton") != null,
					"%s: the check closes the list, back onto the rows" % tag)
				_check(DisplaySettings.fps_limit(game.settings) == fps_now and not DisplaySettings.pending(),
					"%s: closing the list changed nothing" % tag)

			# Resolution and Mode: pick, see the new value in the countdown, Revert / Keep.
			for spec in [["DisplaySizeButton", "window_size"], ["DisplayModeButton", "display_mode"]]:
				var before := DisplaySettings.snapshot(game.settings)
				var value = await _pick_other(host, spec[0], spec[1], landscape, tag)
				if value == null:
					continue
				_check(DisplaySettings.pending(), "%s: picking %s opens 'Keep these settings?'" % [tag, spec[1]])
				var change := _find(host, "DisplayKeepChange") as Label
				_check(change != null and change.text == DisplaySettings.pending_summary(game.settings, landscape) and change.text != "",
					"%s: the countdown names the new value ('%s')" % [tag, change.text if change != null else "-"])
				await _click(_find(host, "DisplayRevertButton"))
				_check(not DisplaySettings.pending() and str(DisplaySettings.snapshot(game.settings)) == str(before),
					"%s: Revert after %s restores the old settings" % [tag, spec[1]])
				await _frames(4)
			# Keep: one size pick, kept.
			var kept = await _pick_other(host, "DisplaySizeButton", "window_size", landscape, tag)
			if kept != null:
				await _click(_find(host, "DisplayKeepButton"))
				_check(not DisplaySettings.pending() and DisplaySettings.saved_size(game.settings, landscape) != Vector2i.ZERO,
					"%s: Keep saves the chosen resolution" % tag)
				game.settings.erase("window_size")

			# Locked (embedded in the editor): rows disabled with the notice, a click opens nothing.
			DisplaySettings.lock_override = 1
			await _open_page(host, kind)
			for name in ["DisplaySizeButton", "DisplayModeButton"]:
				var locked_row := _find(host, name) as Button
				if _check(locked_row != null and locked_row.disabled and locked_row.text.contains(DisplaySettings.locked_value_text()),
						"%s: %s is disabled and says '%s'" % [tag, name, DisplaySettings.locked_value_text()]):
					await _click(locked_row)
					_check(not DisplaySettings.picking() and not DisplaySettings.pending(), "%s: clicking locked %s does nothing" % [tag, name])
			DisplaySettings.lock_override = 0
			DisplaySettings.close_picker()
			host.queue_free()
			await _frames(3)

	game.settings = saved_settings
	Engine.max_fps = saved_fps
	DisplayServer.window_set_vsync_mode(saved_vsync)
	DisplaySettings.lock_override = -1
	if _failures.is_empty():
		print("SMOKE DISPLAY CLICK OK")
		quit(0)
	else:
		printerr("SMOKE DISPLAY CLICK FAIL: %d" % _failures.size())
		quit(1)
