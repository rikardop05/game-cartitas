class_name DisplaySettings
extends RefCounted

# W2.10 display options (PC only): window mode, window size, monitor, VSync and FPS limit, saved in
# Game.settings and re-applied at boot. The stretch (canvas_items, 640x360 / 360x640 design size) is
# never touched: a bigger window only draws the same layout sharper.
#
#   display_mode  "windowed" | "borderless" (borderless fullscreen) | "exclusive" (exclusive fullscreen)
#   window_size   [long, short] client px chosen in the list, or absent = the automatic fit
#                 (largest 16:9 / 9:16 that fits the monitor, as before W2.10); the orientation picks
#                 which side is horizontal, so one value serves portrait and landscape
#   monitor       screen index, or absent = the one the window is on
#   vsync         bool (default on)
#   fps_limit     0 = no limit, else one of FPS_OPTIONS (default 60, the project's max_fps)
#
# Android has no option here: the plan's 60/90/120 Hz choice needs the list of refresh rates the
# panel supports, and Godot only reports the current one, so it is not shown (see W2.10 report).
# No autoload is named in this script (Game is passed in): the headless test runner loads it without
# them. Localizer is a class, not an autoload.

const MODES := ["windowed", "borderless", "exclusive"]
const FPS_OPTIONS := [30, 60, 120, 144, 0]
const DEFAULT_FPS := 60
# Window sizes offered in windowed mode (landscape form; portrait swaps them). Only those that fit
# the monitor's usable area are listed.
const WINDOW_SIZES := [
	Vector2i(640, 360), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3200, 1800), Vector2i(3840, 2160),
]
const KEEP_SECONDS := 10

# Tests / captures set it to lay out the phone's Device page on a desktop run.
static var simulate_phone := false

static func is_supported() -> bool:
	return OS.has_feature("pc") and not simulate_phone

static func mode(settings: Dictionary) -> String:
	var value := str(settings.get("display_mode", "windowed"))
	return value if MODES.has(value) else "windowed"

static func vsync(settings: Dictionary) -> bool:
	return bool(settings.get("vsync", true))

static func fps_limit(settings: Dictionary) -> int:
	var value := int(settings.get("fps_limit", DEFAULT_FPS))
	return value if FPS_OPTIONS.has(value) else DEFAULT_FPS

static func monitor(settings: Dictionary) -> int:
	var count := maxi(1, DisplayServer.get_screen_count())
	var value := int(settings.get("monitor", -1))
	return value if value >= 0 and value < count else -1

# The saved size in this orientation (long side horizontal in landscape), or ZERO for automatic.
static func saved_size(settings: Dictionary, landscape: bool) -> Vector2i:
	var raw = settings.get("window_size", [])
	if not (raw is Array) or (raw as Array).size() != 2:
		return Vector2i.ZERO
	var long_side := maxi(int(raw[0]), int(raw[1]))
	var short_side := mini(int(raw[0]), int(raw[1]))
	if short_side <= 0:
		return Vector2i.ZERO
	return Vector2i(long_side, short_side) if landscape else Vector2i(short_side, long_side)

# Sizes that fit `client_area` (the monitor's usable area less the window decorations), in this orientation.
static func window_sizes(client_area: Vector2i, landscape: bool) -> Array[Vector2i]:
	var sizes: Array[Vector2i] = []
	for base in WINDOW_SIZES:
		var size: Vector2i = base if landscape else Vector2i(base.y, base.x)
		if size.x <= client_area.x and size.y <= client_area.y:
			sizes.append(size)
	if sizes.is_empty():
		sizes.append(WINDOW_SIZES[0] if landscape else Vector2i(WINDOW_SIZES[0].y, WINDOW_SIZES[0].x))
	return sizes

# Client size of a windowed window: the saved one when it still fits the monitor (a smaller or
# different monitor falls back to the automatic fit), else the largest 16:9 / 9:16 that fits.
static func window_size_for(settings: Dictionary, client_area: Vector2i, landscape: bool, fitted: Vector2i) -> Vector2i:
	var wanted := saved_size(settings, landscape)
	if wanted != Vector2i.ZERO and wanted.x <= client_area.x and wanted.y <= client_area.y:
		return wanted
	return fitted

static func window_mode_for(value: String) -> int:
	match value:
		"borderless":
			return DisplayServer.WINDOW_MODE_FULLSCREEN
		"exclusive":
			return DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	return DisplayServer.WINDOW_MODE_WINDOWED

# Applies every saved option. `game` is the Game autoload (its apply_orientation sizes and centres
# a windowed window on the chosen monitor).
static func apply(game: Node) -> void:
	if not is_supported():
		return
	var settings: Dictionary = game.settings
	Engine.max_fps = fps_limit(settings)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync(settings) else DisplayServer.VSYNC_DISABLED)
	var screen := monitor(settings)
	var target_mode := window_mode_for(mode(settings))
	if screen >= 0 and screen != DisplayServer.window_get_current_screen():
		# Moving between monitors is only reliable from a windowed window.
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_current_screen(screen)
	if target_mode == DisplayServer.WINDOW_MODE_WINDOWED:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		game.call("apply_orientation")
	elif DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)

# Alt+Enter / F11: windowed <-> fullscreen (the last fullscreen kind, borderless by default). Saved,
# no confirmation (the same keys bring the window back).
static func toggle_fullscreen(game: Node) -> void:
	if not is_supported():
		return
	var settings: Dictionary = game.settings
	if mode(settings) == "windowed":
		settings["display_mode"] = str(settings.get("last_fullscreen_mode", "borderless"))
	else:
		settings["last_fullscreen_mode"] = mode(settings)
		settings["display_mode"] = "windowed"
	apply(game)
	game.call("save_progress")

# The keys a change can touch, so a "Keep these settings?" timeout can restore them exactly.
const SNAPSHOT_KEYS := ["display_mode", "window_size", "monitor", "vsync", "fps_limit", "last_fullscreen_mode"]

static func snapshot(settings: Dictionary) -> Dictionary:
	var shot := {}
	for key in SNAPSHOT_KEYS:
		if settings.has(key):
			shot[key] = settings[key]
	return shot

static func restore(settings: Dictionary, shot: Dictionary) -> void:
	for key in SNAPSHOT_KEYS:
		if shot.has(key):
			settings[key] = shot[key]
		else:
			settings.erase(key)

static func next_in(options: Array, current) -> Variant:
	var index := options.find(current)
	return options[(index + 1) % options.size()] if not options.is_empty() else current

# Usable client area of a monitor (its work area less the window decorations).
static func client_area(screen: int = -1) -> Vector2i:
	if screen < 0:
		screen = DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var decorations := DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()
	return Vector2i(maxi(1, usable.size.x - maxi(0, decorations.x)), maxi(1, usable.size.y - maxi(0, decorations.y)))

# --- Changes from the Display page ---------------------------------------------------------------
# A mode / window size / monitor change asks "Keep these settings?" and goes back by itself after
# KEEP_SECONDS. The state is static (it survives the page being rebuilt) and the clock is a Timer
# under the Game autoload, so it reverts even if the page or the scene goes away. Such a change is
# saved only on Keep; VSync and the FPS limit apply and save at once.
const CONFIRM_KEYS := ["display_mode", "window_size", "monitor"]
static var _pending_has := false
static var _pending_shot: Dictionary = {}
static var _pending_deadline_ms := 0
static var _pending_key := ""  # the row that opened the countdown (the prompt names its new value)

static func pending() -> bool:
	return _pending_has

static func seconds_left() -> int:
	if not _pending_has:
		return 0
	return maxi(0, ceili(float(_pending_deadline_ms - Time.get_ticks_msec()) / 1000.0))

# Sets one option (null = erase it, back to its default), applies it, and either saves it or opens
# the keep countdown.
static func change(game: Node, key: String, value) -> void:
	if locked(key):
		return  # nothing to apply (embedded in the editor / --window): never pretend it changed
	var settings: Dictionary = game.settings
	var before := snapshot(settings)
	if value == null:
		settings.erase(key)
	else:
		settings[key] = value
	if key == "display_mode" and str(value) != "windowed":
		settings["last_fullscreen_mode"] = str(value)
	apply(game)
	if not CONFIRM_KEYS.has(key):
		game.call("save_progress")
		return
	if not _pending_has:
		_pending_shot = before  # a chain of changes reverts to where the first one started
	_pending_has = true
	_pending_key = key
	_pending_deadline_ms = Time.get_ticks_msec() + KEEP_SECONDS * 1000
	_ensure_timer(game)

static func keep(game: Node) -> void:
	if not _pending_has:
		return
	_pending_has = false
	_pending_shot = {}
	game.call("save_progress")

static func revert(game: Node) -> void:
	if not _pending_has:
		return
	restore(game.settings, _pending_shot)
	_pending_has = false
	_pending_shot = {}
	apply(game)

static func _ensure_timer(game: Node) -> void:
	if game.get_node_or_null("DisplayKeepTimer") != null:
		return
	var timer := Timer.new()
	timer.name = "DisplayKeepTimer"
	timer.wait_time = 0.25
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(func():
		if _pending_has and Time.get_ticks_msec() >= _pending_deadline_ms:
			revert(game))
	game.add_child(timer)
	timer.start()

# --- Locked rows: the game cannot change the window here -----------------------------------------
# Run from the Godot editor (4.4+) the game is EMBEDDED in the editor's Game tab: its window cannot be
# resized, put in fullscreen or moved to another monitor, and a --window=WxH dev argument pins the
# window size too. Mode / Resolution / Monitor then say so instead of pretending they changed.
const LOCKABLE_KEYS := ["display_mode", "window_size", "monitor"]
# Tests: -1 = the real environment, 0 = not locked, 1 = embedded in the editor, 2 = --window argument.
static var lock_override := -1

# "" (free), "editor" or "window_arg".
static func locked_reason() -> String:
	if lock_override >= 0:
		return ["", "editor", "window_arg"][lock_override]
	if Engine.is_embedded_in_editor():
		return "editor"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--window="):
			return "window_arg"
	return ""

static func locked(key: String) -> bool:
	return LOCKABLE_KEYS.has(key) and locked_reason() != ""

static func locked_value_text() -> String:
	return Localizer.t("display_locked_" + locked_reason())

# --- The list a row opens ----------------------------------------------------------------------
# Clicking Mode / Resolution / Monitor / FPS limit opens the list of what that row offers (this
# monitor, this orientation); picking one applies it at once and opens the keep countdown.
const PICKER_KEYS := ["display_mode", "window_size", "monitor", "fps_limit"]
static var _picker_key := ""

static func picking() -> bool:
	return _picker_key != ""

static func picker_key() -> String:
	return _picker_key

static func open_picker(key: String) -> void:
	if PICKER_KEYS.has(key) and not locked(key):
		_picker_key = key

static func close_picker() -> void:
	_picker_key = ""

# The list's heading: the row's name, without a value.
static func picker_caption(key: String) -> String:
	match key:
		"display_mode":
			return Localizer.t("display_row_mode")
		"window_size":
			return Localizer.t("display_row_size")
		"monitor":
			return Localizer.t("display_row_monitor")
	return Localizer.t("display_row_fps")

# [{label, value}] for a row; `value` is what change() takes (null = automatic size).
static func picker_options(key: String, landscape: bool) -> Array:
	var options: Array = []
	match key:
		"display_mode":
			for m in MODES:
				options.append({"label": Localizer.t("display_mode_" + m), "value": m})
		"window_size":
			for size in size_options(landscape):
				if size == Vector2i.ZERO:
					options.append({"label": Localizer.t("display_auto"), "value": null})
				else:
					options.append({"label": "%dx%d" % [size.x, size.y], "value": [maxi(size.x, size.y), mini(size.x, size.y)]})
		"monitor":
			for i in maxi(1, DisplayServer.get_screen_count()):
				var screen_size := DisplayServer.screen_get_size(i)
				options.append({"label": "%s  %dx%d" % [Localizer.t("display_monitor") % (i + 1), screen_size.x, screen_size.y], "value": i})
		"fps_limit":
			for limit in FPS_OPTIONS:
				options.append({"label": Localizer.t("display_fps_unlimited") if limit == 0 else str(limit), "value": limit})
	return options

# The value the row has right now, in the same form as the options' `value`.
static func picker_current_value(settings: Dictionary, key: String, landscape: bool):
	match key:
		"display_mode":
			return mode(settings)
		"window_size":
			var size := effective_size(settings, landscape)
			return null if size == Vector2i.ZERO else [maxi(size.x, size.y), mini(size.x, size.y)]
		"monitor":
			var screen := monitor(settings)
			return screen if screen >= 0 else DisplayServer.window_get_current_screen()
	return fps_limit(settings)

static func picker_current_index(settings: Dictionary, key: String, landscape: bool) -> int:
	var current = picker_current_value(settings, key, landscape)
	var options := picker_options(key, landscape)
	for i in options.size():
		if str(options[i]["value"]) == str(current):
			return i
	return 0

# Picks an entry of the open list: closes the list, applies it (the countdown opens for mode / size / monitor).
static func choose(game: Node, key: String, value) -> void:
	close_picker()
	change(game, key, value)

# What the "Keep these settings?" prompt shows as the new value (the row's text), or "".
static func pending_summary(settings: Dictionary, landscape: bool) -> String:
	match _pending_key:
		"display_mode":
			return mode_text(settings)
		"window_size":
			return size_text(settings, landscape)
		"monitor":
			return monitor_text(settings)
	return ""

# --- Row texts and the options each row cycles through ------------------------------------------
static func mode_text(settings: Dictionary) -> String:
	if locked("display_mode"):
		return Localizer.t("display_mode") % locked_value_text()
	return Localizer.t("display_mode") % Localizer.t("display_mode_" + mode(settings))

static func size_options(landscape: bool) -> Array:
	var options: Array = [Vector2i.ZERO]
	options.append_array(window_sizes(client_area(), landscape))
	return options

# The saved size when this monitor offers it, else ZERO (automatic). A size picked on a bigger monitor
# is not applied on a smaller one (window_size_for falls back to the automatic fit), so the row must
# read, and step from, "automatic" too; otherwise the next click would "go to automatic" and change nothing.
static func effective_size(settings: Dictionary, landscape: bool) -> Vector2i:
	var size := saved_size(settings, landscape)
	return size if size_options(landscape).has(size) else Vector2i.ZERO

static func size_text(settings: Dictionary, landscape: bool) -> String:
	if locked("window_size"):
		return Localizer.t("display_window_size") % locked_value_text()
	var size := effective_size(settings, landscape)
	var value: String
	if size != Vector2i.ZERO:
		value = "%dx%d" % [size.x, size.y]
	elif mode(settings) == "windowed" and DisplayServer.window_get_size().x > 0:
		# Automatic: also say which size the automatic fit gave (the window's client size right now).
		var current := DisplayServer.window_get_size()
		value = Localizer.t("display_auto_size") % ("%dx%d" % [current.x, current.y])
	else:
		value = Localizer.t("display_auto")
	return Localizer.t("display_window_size") % value

static func next_size(settings: Dictionary, landscape: bool):
	var next: Vector2i = next_in(size_options(landscape), effective_size(settings, landscape))
	if next == Vector2i.ZERO:
		return null
	return [maxi(next.x, next.y), mini(next.x, next.y)]

static func monitor_text(settings: Dictionary) -> String:
	if locked("monitor"):
		return Localizer.t("display_monitor_text") % locked_value_text()
	var screen := monitor(settings)
	if screen < 0:
		screen = DisplayServer.window_get_current_screen()
	return Localizer.t("display_monitor") % (screen + 1)

static func next_monitor(settings: Dictionary) -> int:
	var screen := monitor(settings)
	if screen < 0:
		screen = DisplayServer.window_get_current_screen()
	return (screen + 1) % maxi(1, DisplayServer.get_screen_count())

static func vsync_text(settings: Dictionary) -> String:
	return Localizer.t("display_vsync") % Localizer.t("option_on" if vsync(settings) else "option_off")

static func fps_text(settings: Dictionary) -> String:
	var limit := fps_limit(settings)
	return Localizer.t("display_fps") % (Localizer.t("display_fps_unlimited") if limit == 0 else str(limit))

# The rows the Display page shows right now (resolution only in windowed mode, monitor only with 2+).
static func row_keys(settings: Dictionary) -> Array:
	var keys := ["display_mode"]
	if mode(settings) == "windowed":
		keys.append("window_size")
	if DisplayServer.get_screen_count() > 1:
		keys.append("monitor")
	keys.append_array(["vsync", "fps_limit"])
	return keys
