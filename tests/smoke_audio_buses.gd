extends SceneTree

# W2.1 volume per category: General (Game.volume, with its mute) times the Music / Effects /
# Ambient level sets each bus; the pause duck lowers only Music and is never saved; Restore
# defaults brings everything back. Runs against a throwaway save.

const THROWAWAY_SAVE := "user://smoke_audio_buses_save.json"

var _failures: Array[String] = []
var _game: Node
var _audio: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = root.get_node_or_null("Game")
	_audio = root.get_node_or_null("Audio")
	if _game == null or _audio == null:
		_fail("Game or Audio autoload unavailable")
		_finish()
		return
	var saved_path: String = _game.save_path
	var saved_settings: Dictionary = _game.settings.duplicate(true)
	_game.save_path = THROWAWAY_SAVE
	_scenario()
	_audio.call("set_music_duck", 0.0)
	_game.settings = saved_settings
	_game.save_path = saved_path
	_audio.call("_sync_volume")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	_finish()

func _bus_db(bus_name: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus_name))

func _scenario() -> void:
	for bus_name in [AudioManager.MUSIC_BUS, AudioManager.SFX_BUS, AudioManager.AMBIENT_BUS]:
		_check(AudioServer.get_bus_index(bus_name) >= 0, "the %s bus exists" % bus_name)
	# Combo match layer: x1 keeps only the trio, x2..x5 have their own sting, above the cap is x5.
	_check(AudioManager.combo_match_sfx(1) == "", "x1 plays no combo sting")
	for level in range(2, ComboTracker.MAX_MULTIPLIER + 1):
		var combo_path := AudioManager.combo_match_sfx(level)
		_check(combo_path == AudioManager.COMBO_MATCH_SFX[level] and FileAccess.file_exists(combo_path),
			"x%d plays its own combo sting (%s)" % [level, combo_path])
	_check(AudioManager.combo_match_sfx(ComboTracker.MAX_MULTIPLIER + 1)
		== AudioManager.combo_match_sfx(ComboTracker.MAX_MULTIPLIER),
		"above the cap repeats the x5 sting")
	_game.reset_audio_defaults()
	_audio.call("_sync_volume")
	for bus_name in [AudioManager.MUSIC_BUS, AudioManager.SFX_BUS, AudioManager.AMBIENT_BUS]:
		_check(absf(_bus_db(bus_name)) < 0.01, "defaults: %s at unity gain" % bus_name)

	# Each category moves only its own bus; General scales them all.
	_game.set_bus_volume("music", 0.5)
	_audio.call("_sync_volume")
	_check(absf(_bus_db(AudioManager.MUSIC_BUS) - AudioManager.bus_db(0.5, true)) < 0.01, "Music level sets the Music bus")
	_check(absf(_bus_db(AudioManager.SFX_BUS)) < 0.01, "Music level leaves the SFX bus alone")
	_game.set_volume(0.5)
	_audio.call("_sync_volume")
	_check(absf(_bus_db(AudioManager.MUSIC_BUS) - AudioManager.bus_db(0.25, true)) < 0.01, "General x Music = 0.25 on the Music bus")
	_check(absf(_bus_db(AudioManager.SFX_BUS) - AudioManager.bus_db(0.5, true)) < 0.01, "General scales the SFX bus")
	_game.set_bus_volume("ambient", 0.0)
	_audio.call("_sync_volume")
	_check(_bus_db(AudioManager.AMBIENT_BUS) <= AudioManager.SILENT_DB, "Ambient level 0 silences the Ambient bus")

	# Saved and read back.
	var saved: Dictionary = SaveManager.load(THROWAWAY_SAVE).get("settings", {})
	var levels: Dictionary = saved.get("bus_volumes", {})
	_check(is_equal_approx(float(levels.get("music", -1.0)), 0.5) and is_equal_approx(float(levels.get("ambient", -1.0)), 0.0),
		"category levels are saved (%s)" % str(levels))

	# Mute keeps every level; unmute brings them back.
	_game.set_sound(false)
	_audio.call("_sync_volume")
	_check(_bus_db(AudioManager.MUSIC_BUS) <= AudioManager.SILENT_DB and _bus_db(AudioManager.SFX_BUS) <= AudioManager.SILENT_DB, "mute silences every bus")
	_check(is_equal_approx(_game.bus_volume("music"), 0.5), "mute keeps the Music level")
	_game.set_sound(true)
	_audio.call("_sync_volume")
	_check(absf(_bus_db(AudioManager.MUSIC_BUS) - AudioManager.bus_db(0.25, true)) < 0.01, "unmute restores General x Music")

	# The pause duck: Music only, on top of the player's level, never saved.
	_audio.call("set_music_duck", -8.0)
	_check(absf(_bus_db(AudioManager.MUSIC_BUS) - (AudioManager.bus_db(0.25, true) - 8.0)) < 0.01, "the duck lowers Music by 8 dB")
	_check(absf(_bus_db(AudioManager.SFX_BUS) - AudioManager.bus_db(0.5, true)) < 0.01, "the duck leaves SFX alone")
	_check(is_equal_approx(_game.bus_volume("music"), 0.5) and is_equal_approx(_game.volume(), 0.5), "the duck never changes the saved levels")
	_game.set_bus_volume("music", 1.0)
	_audio.call("_sync_volume")
	_check(absf(_bus_db(AudioManager.MUSIC_BUS) - (AudioManager.bus_db(0.5, true) - 8.0)) < 0.01, "a slider change during the duck keeps the duck")
	_audio.call("set_music_duck", 0.0)
	_check(absf(_bus_db(AudioManager.MUSIC_BUS) - AudioManager.bus_db(0.5, true)) < 0.01, "ending the duck restores the player's level")

	_game.reset_audio_defaults()
	_audio.call("_sync_volume")
	_check(is_equal_approx(_game.volume(), 1.0) and is_equal_approx(_game.bus_volume("ambient"), 1.0), "Restore defaults: everything at full")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
	printerr("SMOKE AUDIO BUSES FAIL: %s" % message)

func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE AUDIO BUSES OK")
		quit(0)
	else:
		print("SMOKE AUDIO BUSES FAILED (%d)" % _failures.size())
		quit(1)
