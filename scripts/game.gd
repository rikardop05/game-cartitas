extends Node

# Emitted whenever the player changes the sound volume/mute (Options slider, HUD button,
# set_sound). AudioManager listens to it instead of polling the mix every frame.
signal volume_changed(volume: float, enabled: bool)
# Emitted when the "Ambient effects" option (falling leaves, wind, small particles) is toggled.
signal ambient_fx_changed(enabled: bool)

var progress: ProgressManager
var settings: Dictionary = {"locale": "pt", "orientation": "portrait", "gyro_parallax": true}
var current_level_id: String = ""
var pending_loading_scene := "res://scenes/main.tscn"
var pending_loading_is_level := false
var last_loading_resource_seconds := 0.0
var last_loading_prewarm_seconds := 0.0
var last_loading_total_seconds := 0.0
# The active Endless run, or null during campaign play. The level scene reads it to
# decide between a campaign Level and an Endless round.
var endless_run: EndlessRun = null
# Where progress and settings are saved. Tests that drive the real scenes point this
# at a throwaway file so they never touch the player's save.
var save_path: String = SaveManager.DEFAULT_PATH

# One line picker for the whole session, so Ace's no-repeat memory survives scene
# reloads (every Endless round, retry, orientation rebuild and end panel).
var _mascot_lines: MascotLines

func _ready() -> void:
	progress = ProgressManager.new()
	dev_window_size = parse_window_arg(OS.get_cmdline_user_args())
	get_tree().root.size_changed.connect(sync_content_scale)
	TouchTooltips.install(get_tree())  # no tooltips on touch devices (see TouchTooltips)
	load_save()
	var tilt_service = get_node_or_null("/root/DeviceTiltService")
	if tilt_service != null:
		tilt_service.set_enabled(gyro_parallax_enabled())

func load_save() -> void:
	var data: Dictionary = SaveManager.load(save_path)
	if not data.is_empty():
		if data.has("progress"):
			progress.from_dict(data["progress"])
			progress.migrate_collection(LevelLoader.hero_cards_by_level())
			progress.migrate_medals(LevelLoader.hero_cards_by_level())   # O-7: 3-star Levels from older saves
		var saved_settings: Dictionary = data.get("settings", {})
		settings = {"locale": "pt", "orientation": "portrait", "gyro_parallax": true}
		settings.merge(saved_settings, true)
		Localizer.current = str(settings.get("locale", "pt"))
	# Old profiles may still contain the removed Mascot On/Off preference.
	settings.erase("mascot")
	apply_orientation()
	# W2.10: saved window mode / size / monitor / VSync / FPS (PC only; a --window dev size wins).
	if dev_window_size == Vector2i.ZERO and not is_handheld():
		DisplaySettings.apply(self)

# W2.10: Alt+Enter / F11 (input action toggle_fullscreen) switch windowed <-> fullscreen anywhere.
# _input, so a focused button never eats Alt+Enter as ui_accept first.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen", false, true) and DisplaySettings.is_supported() \
			and dev_window_size == Vector2i.ZERO:
		get_viewport().set_input_as_handled()
		DisplaySettings.toggle_fullscreen(self)

# True while a Level is on screen on a handheld: the screen is then fixed to the orientation the
# Level was generated for (the Board geometry depends on it). Outside a Level it follows the sensor.
var orientation_locked := false

## DisplayServer screen mode for the chosen orientation: fixed while a Level is on screen, sensor otherwise.
static func screen_orientation_mode(landscape: bool, locked: bool) -> int:
	if landscape:
		return DisplayServer.SCREEN_LANDSCAPE if locked else DisplayServer.SCREEN_SENSOR_LANDSCAPE
	return DisplayServer.SCREEN_PORTRAIT if locked else DisplayServer.SCREEN_SENSOR_PORTRAIT

## Called by the Level screen on entering a Level: freeze the screen in the current orientation.
func lock_orientation() -> void:
	orientation_locked = true
	_apply_screen_orientation()

## Called when leaving a Level: back to the sensor-driven setting. Waits two frames so a retry,
## a next Level or an Endless round (another LevelScreen) never flickers through the sensor mode.
func unlock_orientation_when_idle() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var scene := get_tree().current_scene
	if scene != null and scene.name == "LevelScreen":
		return
	orientation_locked = false
	_apply_screen_orientation()

func _apply_screen_orientation() -> void:
	# Only a real device has a screen to rotate (the test override must not touch the desktop one).
	if not OS.has_feature("mobile"):
		return
	var landscape: bool = str(settings.get("orientation", "portrait")) == "landscape"
	DisplayServer.screen_set_orientation(screen_orientation_mode(landscape, orientation_locked))

## Tests set this to 1/0 to force the handheld/desktop code path headless (-1 = ask the OS).
var handheld_override := -1

func is_handheld() -> bool:
	if handheld_override >= 0:
		return handheld_override == 1
	return OS.has_feature("mobile")

## Orientation of the window as it is RIGHT NOW (on a device the rotation is asynchronous: it lags
## behind DisplayServer.screen_set_orientation by a few frames).
func window_is_landscape() -> bool:
	var size := get_tree().root.size
	return size.x >= size.y

func requested_landscape() -> bool:
	return str(settings.get("orientation", "portrait")) == "landscape"

## True once the window has the orientation the settings ask for (always true on desktop, where the
## window is resized synchronously).
func orientation_settled() -> bool:
	return not is_handheld() or window_is_landscape() == requested_landscape()

## Waits (a few frames, with a safety timeout) for a handheld to finish rotating. Rebuilding the
## menu or the Level before this would lay them out against the OLD viewport.
func await_orientation_settled(timeout_seconds := 1.5) -> void:
	var deadline := Time.get_ticks_msec() + int(timeout_seconds * 1000.0)
	while not orientation_settled() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await get_tree().process_frame

## The design size follows the orientation the window really has on a handheld (so the stretch never
## sees a landscape design size on a still-portrait window, which made the viewport 640x1400 and
## stretched the layout), and the requested orientation on desktop, where the window is resized here.
func sync_content_scale() -> void:
	var landscape := window_is_landscape() if is_handheld() else requested_landscape()
	var wanted := Vector2i(640, 360) if landscape else Vector2i(360, 640)
	var root := get_tree().root
	if root.content_scale_size != wanted:
		root.content_scale_size = wanted

## Developer option: `-- --window=WxH` (exact client-area px) or `--window=<preset>[@ppi][:land]`
## simulates a phone/tablet screen on the desktop at its PHYSICAL size. A preset is a device
## diagonal (inches) and aspect (w:h); the PORTRAIT client size at a monitor density of `ppi` is
##   width  = diagonal * ppi * w / sqrt(w^2 + h^2)
##   height = diagonal * ppi * h / sqrt(w^2 + h^2)
## At the default 96 ppi: phone20x9 (6.5") 256x569, phone19_5x9 (6.1") 245x532,
## phone16x9 (5.5") 259x460, tablet4x3 (10") 576x768. ":land" swaps W and H. The density comes from
## `--ppi=N` or `--window=<preset>@N`: use the monitor's real one, sqrt(w_px^2 + h_px^2) / diagonal_in
## (27" 2560x1440 = 109). The size is in PHYSICAL pixels (display/window/dpi/allow_hidpi is on), so
## the Windows display scale (125%/150%) does not change it and needs no correction.
const DEV_DEFAULT_PPI := 96.0
const DEV_WINDOW_PRESETS := {
	"phone16x9": {"diagonal": 5.5, "w": 9.0, "h": 16.0},
	"phone19_5x9": {"diagonal": 6.1, "w": 9.0, "h": 19.5},
	"phone20x9": {"diagonal": 6.5, "w": 9.0, "h": 20.0},
	"tablet4x3": {"diagonal": 10.0, "w": 3.0, "h": 4.0},
}

## Portrait client size of a preset at the given monitor density.
static func preset_size(preset: String, ppi: float) -> Vector2i:
	if not DEV_WINDOW_PRESETS.has(preset) or ppi <= 0.0:
		return Vector2i.ZERO
	var spec: Dictionary = DEV_WINDOW_PRESETS[preset]
	var w: float = spec["w"]
	var h: float = spec["h"]
	var norm := sqrt(w * w + h * h)
	var unit: float = float(spec["diagonal"]) * ppi / norm
	return Vector2i(roundi(unit * w), roundi(unit * h))

## Parses the --window argument (and --ppi) out of a list of user args. Returns Vector2i.ZERO when
## absent/invalid.
static func parse_window_arg(args: PackedStringArray) -> Vector2i:
	var global_ppi := DEV_DEFAULT_PPI
	for arg in args:
		if arg.begins_with("--ppi=") and arg.substr(6).is_valid_float():
			global_ppi = float(arg.substr(6))
	for arg in args:
		if not arg.begins_with("--window="):
			continue
		var value := arg.substr("--window=".length()).strip_edges().to_lower()
		var swap_to := ""
		if ":" in value:
			var parts := value.split(":")
			value = parts[0]
			swap_to = parts[1]
		var ppi := global_ppi
		if "@" in value:
			var at := value.split("@")
			value = at[0]
			ppi = float(at[1]) if at[1].is_valid_float() else 0.0
		var size := Vector2i.ZERO
		if DEV_WINDOW_PRESETS.has(value):
			size = preset_size(value, ppi)
			if swap_to.begins_with("l"):
				size = Vector2i(size.y, size.x)
		elif "x" in value:
			var dims := value.split("x")
			if dims.size() == 2 and dims[0].is_valid_int() and dims[1].is_valid_int():
				size = Vector2i(int(dims[0]), int(dims[1]))
		if size.x > 0 and size.y > 0:
			return size
	return Vector2i.ZERO

## Exact client size requested on the command line (ZERO = none; the automatic fit applies).
var dev_window_size := Vector2i.ZERO
var _dev_orientation_seeded := false

## The developer window for an orientation: same two sides, long side horizontal for landscape.
func dev_window_for(landscape: bool) -> Vector2i:
	var long_side := maxi(dev_window_size.x, dev_window_size.y)
	var short_side := mini(dev_window_size.x, dev_window_size.y)
	return Vector2i(long_side, short_side) if landscape else Vector2i(short_side, long_side)

func _apply_dev_window() -> void:
	if not _dev_orientation_seeded:
		# The orientation comes from the argument (W > H = landscape) on the first apply only, so the
		# menu's orientation button can still swap W and H afterwards.
		_dev_orientation_seeded = true
		settings["orientation"] = "landscape" if dev_window_size.x > dev_window_size.y else "portrait"
	var window := get_window()
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	# Small phone sizes must not be clamped by a minimum window size.
	window.min_size = Vector2i.ZERO
	window.size = dev_window_for(requested_landscape())
	sync_content_scale()

func apply_orientation() -> void:
	if dev_window_size != Vector2i.ZERO and not is_handheld():
		_apply_dev_window()
		return
	var landscape: bool = requested_landscape()
	sync_content_scale()
	# The handheld ProjectSettings value is only read at startup; on a device the screen must be
	# rotated through the DisplayServer. No desktop window override on a handheld.
	if is_handheld():
		_apply_screen_orientation()
		return
	# Keep the window's orientation ratio, but never request a desktop window taller or
	# wider than the usable monitor area. Window mode and mobile rotation belong to the OS.
	var window_mode := DisplayServer.window_get_mode()
	if window_mode in [
		DisplayServer.WINDOW_MODE_MAXIMIZED,
		DisplayServer.WINDOW_MODE_FULLSCREEN,
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
	]:
		return
	var window := get_window()
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	if usable.size.x <= 0 or usable.size.y <= 0:
		return
	var decorations := DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()
	decorations = Vector2i(maxi(0, decorations.x), maxi(0, decorations.y))
	var client_area := Vector2i(
		maxi(1, usable.size.x - decorations.x),
		maxi(1, usable.size.y - decorations.y))
	# W2.10: the size chosen on the Display page when it still fits this monitor, else the automatic fit.
	var fitted := DisplaySettings.window_size_for(settings, client_area, landscape, fit_window(client_area, landscape))
	window.size = fitted
	var decorated_size := fitted + decorations
	window.position = usable.position + Vector2i(
		floori(float(usable.size.x - decorated_size.x) * 0.5),
		floori(float(usable.size.y - decorated_size.y) * 0.5))

## Largest 9:16 or 16:9 client size that fits inside the supplied work-area bounds.
static func fit_window(usable: Vector2i, landscape: bool) -> Vector2i:
	var width := maxi(1, usable.x)
	var height := maxi(1, usable.y)
	if landscape:
		var width_from_height := floori(float(height) * 16.0 / 9.0)
		if width_from_height <= width:
			return Vector2i(maxi(1, width_from_height), height)
		return Vector2i(width, maxi(1, floori(float(width) * 9.0 / 16.0)))
	var width_from_height := floori(float(height) * 9.0 / 16.0)
	if width_from_height <= width:
		return Vector2i(maxi(1, width_from_height), height)
	return Vector2i(width, maxi(1, floori(float(width) * 16.0 / 9.0)))

func set_orientation(landscape: bool) -> void:
	settings["orientation"] = "landscape" if landscape else "portrait"
	save_progress()
	apply_orientation()

## In-Level orientation change: the Board geometry depends on the orientation, so the Level
## restarts (a fresh Board generated for the new envelope). Endless keeps its run and replays the Round.
## On a handheld the reload waits for the window to finish rotating, so the Level is generated and
## laid out for the NEW viewport (not the old one).
func change_orientation_and_restart(landscape: bool) -> void:
	set_orientation(landscape)
	await await_orientation_settled()
	restart_level()

func mascot_enabled() -> bool:
	return true

func gyro_parallax_enabled() -> bool:
	return bool(settings.get("gyro_parallax", true))

func set_gyro_parallax_enabled(enabled: bool) -> void:
	settings["gyro_parallax"] = enabled
	var tilt_service = get_node_or_null("/root/DeviceTiltService")
	if tilt_service != null:
		tilt_service.set_enabled(enabled)
	save_progress()

# Ambient weather layers (AmbientLayer). On by default; saves from before the option have no key.
func ambient_fx_enabled() -> bool:
	return bool(settings.get("ambient_fx", true))

func set_ambient_fx_enabled(enabled: bool) -> void:
	settings["ambient_fx"] = enabled
	ambient_fx_changed.emit(enabled)
	save_progress()

# --- Haptics (W2.9) --------------------------------------------------------------------------------
# A light vibration on a trio (longer on a combo from x3). Only handhelds vibrate: on PC the option
# is hidden and vibrate() does nothing. On by default; saves from before the option have no key.
const HAPTIC_TRIO_MS := 35
const HAPTIC_COMBO_MS := 60
# Calls of vibrate() that reached the device (or would have, with `haptics_force` in tests).
var haptic_calls := 0
# Tests set it to count vibrations on a desktop run (nothing is sent to the OS there).
var haptics_force := false

func haptics_supported() -> bool:
	return OS.has_feature("mobile")

func haptics_enabled() -> bool:
	return bool(settings.get("haptics", true))

func set_haptics_enabled(enabled: bool) -> void:
	settings["haptics"] = enabled
	save_progress()

func vibrate(duration_ms: int) -> void:
	if not haptics_enabled() or duration_ms <= 0:
		return
	if haptics_supported():
		Input.vibrate_handheld(duration_ms)
		haptic_calls += 1
	elif haptics_force:
		haptic_calls += 1

# Sound effects volume, 0..1. Saves from before the slider only had settings["sound"].
func volume() -> float:
	var fallback := 1.0 if bool(settings.get("sound", true)) else 0.0
	return clampf(float(settings.get("volume", fallback)), 0.0, 1.0)

# `persist` is false while a slider is being dragged, so only the release writes the save.
func set_volume(value: float, persist: bool = true) -> void:
	value = clampf(value, 0.0, 1.0)
	settings["volume"] = value
	settings["sound"] = value > 0.0
	if value > 0.0:
		settings["last_volume"] = value
	if persist:
		save_progress()
	volume_changed.emit(volume(), sound_enabled())

func sound_enabled() -> bool:
	return volume() > 0.0

# Mute keeps the last volume, so unmuting brings the slider back where it was.
func set_sound(enabled: bool) -> void:
	set_volume(float(settings.get("last_volume", 1.0)) if enabled else 0.0)

# W2.1 volume per category. volume() above is the General (Master) level and keeps its mute; each
# category below scales its own bus on top of it, so muting never loses these values.
# "ambient" has a bus and a saved value but no slider until the game has ambient sound.
const AUDIO_CATEGORIES := ["music", "sfx", "ambient"]

func bus_volume(category: String) -> float:
	var levels: Dictionary = settings.get("bus_volumes", {})
	return clampf(float(levels.get(category, 1.0)), 0.0, 1.0)

func set_bus_volume(category: String, value: float, persist: bool = true) -> void:
	if not AUDIO_CATEGORIES.has(category):
		return
	var levels: Dictionary = settings.get("bus_volumes", {})
	levels[category] = clampf(value, 0.0, 1.0)
	settings["bus_volumes"] = levels
	if persist:
		save_progress()
	volume_changed.emit(volume(), sound_enabled())

# "Restore defaults" of the Sound page: everything back to full, sound on.
func reset_audio_defaults() -> void:
	settings["bus_volumes"] = {}
	settings["last_volume"] = 1.0
	set_volume(1.0)

func mascot_lines() -> MascotLines:
	if _mascot_lines == null:
		_mascot_lines = MascotLines.new()
	return _mascot_lines

func save_progress() -> void:
	SaveManager.save({"progress": progress.to_dict(), "settings": settings}, save_path)

func set_locale(locale: String) -> void:
	settings["locale"] = locale
	Localizer.current = locale
	save_progress()

func start_level(level_id, with_loading: bool = true) -> void:
	endless_run = null
	tutorial_active = false
	current_level_id = str(level_id)
	if with_loading:
		_show_loading("res://scenes/level.tscn", true)
	else:
		_change_scene("res://scenes/level.tscn")

func start_endless(with_loading: bool = true) -> void:
	endless_run = EndlessRun.new()
	tutorial_active = false
	if with_loading:
		_show_loading("res://scenes/level.tscn", true)
	else:
		_change_scene("res://scenes/level.tscn")

func _show_loading(target_scene: String, is_level: bool) -> void:
	pending_loading_scene = target_scene
	pending_loading_is_level = is_level
	_change_scene("res://scenes/loading.tscn")

# The one way Game changes screens: drops the texture caches of the screen being left (W3.1
# retention fix, docs/qa/memory-baseline-2026-12.md), then swaps the scene. The loading screen
# builds the Level inside itself, so the Level warms the caches again while the loading shows.
func _change_scene(path: String) -> void:
	UiHelpers.clear_screen_caches()
	get_tree().change_scene_to_file(path)

# Collection screen hand-off: which card to highlight and where "back" goes
# ("menu" or "levels"). Read by collection_screen.gd.
var collection_highlight := ""
var collection_return := "menu"

func open_collection(highlight_id: String = "", return_to: String = "menu") -> void:
	endless_run = null
	collection_highlight = highlight_id
	collection_return = return_to
	_change_scene("res://scenes/collection.tscn")

# Modo Memoria (docs/spec-levels-16-30-memory.md §5): dedicated gallery of 5 tables.
func open_memory() -> void:
	endless_run = null
	tutorial_active = false
	_change_scene("res://scenes/memory.tscn")

func restart_level() -> void:
	get_tree().reload_current_scene()

func go_to_menu() -> void:
	endless_run = null
	tutorial_active = false
	_change_scene("res://scenes/main.tscn")

# --- First-run tutorial (W4.1, docs/spec-tutorial.md) ----------------------------------------------
# The tutorial board (LevelLoader.TUTORIAL_PATH) plays on the Level screen while tutorial_active is
# true. `tutorial_replay` is true when it was reopened from the menu Help (it then goes back to the
# menu); on the first run it goes on to the Level named by the data file's "next".
var tutorial_active := false
var tutorial_replay := false

# True when "Play" must open the tutorial first (fresh profile that never finished or skipped it).
func tutorial_pending() -> bool:
	return not progress.tutorial_done

func start_tutorial(replay: bool = false, with_loading: bool = true) -> void:
	endless_run = null
	tutorial_active = true
	tutorial_replay = replay
	current_level_id = "tutorial"
	if with_loading:
		_show_loading("res://scenes/level.tscn", true)
	else:
		_change_scene("res://scenes/level.tscn")

# Finished or skipped: saves tutorial_done and makes the ONE scene change (the pause menu's
# skip_action calls this and changes nothing itself). `exit_to_menu` = the pause menu's Quit.
func finish_tutorial(next_level: String, exit_to_menu: bool = false) -> void:
	progress.tutorial_done = true
	save_progress()
	var replay := tutorial_replay
	tutorial_active = false
	tutorial_replay = false
	if exit_to_menu or replay or next_level == "" or not LevelLoader.level_exists(next_level):
		go_to_menu()
	else:
		start_level(next_level)

# "Quit" on the end-of-Level screens (defeat, victory, Endless) returns to the world map, where the
# player picks the next Level or the Endless node.
func go_to_map() -> void:
	endless_run = null
	_change_scene("res://scenes/level_select.tscn")

# Hero Card won by the last complete_level call ({"id","hero","art","level"}), or {} when
# none was granted. The reveal overlay reads it; Endless never calls complete_level.
var last_hero_card: Dictionary = {}

# The medal won by the last complete_level call (a 3-star win on a Level with a Hero Card, the first win
# included: O-7), the final art it unlocked ({} when none, or when its file does not exist yet) and the
# numbers the result panel shows ({seconds, combo, bonuses, new_record, medal, medal_owned, medal_count,
# medal_total}). Endless never calls complete_level.
var last_medal := false
var last_final_art: Dictionary = {}
var last_result: Dictionary = {}
const REWARDS_PATH := "res://data/rewards.json"

# `result` (optional, from the Level screen): {seconds, combo, powers_used, zone_peak, zone_capacity}.
func complete_level(stars: int, rewards: Array, result: Dictionary = {}) -> Array:
	var level_id := current_level_id
	var card := LevelLoader.hero_card_for_level(level_id)
	var attempts_before := progress.attempts(level_id)
	var previous_best := progress.best_time(level_id)
	var granted := progress.record_victory(level_id, stars, rewards)
	last_hero_card = progress.grant_hero_card(level_id, stars, card)
	last_medal = progress.grant_medal(level_id, stars, card)
	last_result = {}
	if not result.is_empty():
		var seconds := float(result.get("seconds", 0.0))
		var combo := maxi(1, int(result.get("combo", 1)))
		var earned := ResultSummary.bonuses(int(result.get("powers_used", 0)), attempts_before,
			int(result.get("zone_peak", 0)), int(result.get("zone_capacity", 7)))
		progress.record_result(level_id, seconds, combo, earned)
		last_result = {
			"seconds": seconds, "combo": combo, "bonuses": earned,
			"new_record": ResultSummary.is_new_record(previous_best, seconds),
			"medal": last_medal, "medal_owned": progress.has_medal(level_id),
			"medal_count": progress.medal_count(), "medal_total": _medal_total(),
		}
	last_final_art = pending_final_art()
	save_progress()
	return granted

# Levels that can give a medal (the ones with a Hero Card): the denominator of "N/15".
func _medal_total() -> int:
	return LevelLoader.hero_cards_by_level().size()

# The final art rule of data/rewards.json ({"id", "medals_required", "art"}), {} when there is none or its
# file does not exist yet.
func final_art_rule() -> Dictionary:
	if not FileAccess.file_exists(REWARDS_PATH):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH))
	if not (data is Dictionary) or not ((data as Dictionary).get("final_art") is Dictionary):
		return {}
	var rule: Dictionary = (data as Dictionary)["final_art"]
	if str(rule.get("id", "")) == "" or not ResourceLoader.exists(str(rule.get("art", ""))):
		return {}
	return rule.duplicate()

# Earned = the medal total reached the threshold (or its reveal was already shown). The Collection unlocks
# the art from this alone: the reveal animation is only the presentation.
func final_art_earned() -> bool:
	var rule := final_art_rule()
	return not rule.is_empty() and progress.final_art_earned(rule, _medal_total())

# The final art when it is earned and its reveal was not shown yet ({} otherwise). Pending covers the win
# whose reveal was skipped (Collection from the Hero Card reveal, app closed) and saves whose medals came
# from the silent migration: the menu, the map and the Collection show it at their next opening.
# The id is marked shown only when the reveal is actually displayed (FinalArtReveal.revealed).
func pending_final_art() -> Dictionary:
	if tutorial_active:
		return {}
	var rule := final_art_rule()
	if rule.is_empty() or not progress.final_art_ready(rule, _medal_total()):
		return {}
	return rule
