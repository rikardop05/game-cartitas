extends SceneTree

const DeviceTiltScript := preload("res://scripts/core/device_tilt.gd")
const EPSILON := 0.0001
const THROWAWAY_SAVE := "user://test_device_tilt_save.json"

var _assertions := 0
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	_assertions += 1
	if not condition:
		_failures.append(message)

func _new_tilt(samples: Dictionary):
	var tilt = DeviceTiltScript.new()
	tilt.set_sensor_provider(func() -> Dictionary: return samples)
	tilt.set_availability_for_testing(true)
	root.add_child(tilt)
	return tilt

func _run() -> void:
	_test_desktop_availability_is_false()
	_test_dead_zone_and_smoothing_clamp()
	_test_recentering()
	_test_disabled_and_suspended_sampling()
	_test_game_setting_persistence()
	for failure in _failures:
		push_error("DEVICE TILT TEST FAIL: " + failure)
	if _failures.is_empty():
		print("DEVICE TILT TEST OK (%d assertions)" % _assertions)
		quit(0)
	else:
		quit(1)

func _test_desktop_availability_is_false() -> void:
	var tilt = DeviceTiltScript.new()
	root.add_child(tilt)
	if OS.get_name() != "Android":
		_check(not tilt.is_available(), "sensor feature stays unavailable off Android")
		_check(not tilt.is_processing(), "desktop does not poll sensors")
	tilt.queue_free()

func _test_dead_zone_and_smoothing_clamp() -> void:
	var samples := {"gravity": Vector3(0.0, -1.0, 0.0), "gyroscope": Vector3.ZERO}
	var tilt = _new_tilt(samples)
	tilt._process(1.0 / 60.0)
	_check(tilt.tilt().is_zero_approx(), "the first gravity sample establishes neutral")
	samples["gravity"] = Vector3(-0.01, -1.0, 0.01)
	for _i in 30:
		tilt._process(1.0 / 60.0)
	_check(tilt.tilt().length() < EPSILON, "small sensor noise is removed by the dead zone")
	samples["gravity"] = Vector3(-0.7, -0.1, 0.7)
	tilt._process(1.0 / 60.0)
	_check(tilt.tilt().length() > 0.0 and tilt.tilt().length() < 1.0,
		"tilt ramps through the low-pass smoothing instead of jumping immediately")
	for _i in 120:
		tilt._process(1.0 / 60.0)
	_check(tilt.tilt().length() <= 1.0, "tilt output is clamped to the unit circle")
	tilt.queue_free()

func _test_recentering() -> void:
	var samples := {"gravity": Vector3(0.0, -1.0, 0.0), "gyroscope": Vector3.ZERO}
	var tilt = _new_tilt(samples)
	tilt._process(1.0 / 60.0)
	samples["gravity"] = Vector3(-0.035, -1.0, 0.02)
	for _i in 180:
		tilt._process(1.0 / 60.0)
	var before_return := tilt.tilt().length()
	samples["gravity"] = Vector3(0.0, -1.0, 0.0)
	for _i in 180:
		tilt._process(1.0 / 60.0)
	_check(tilt.tilt().length() < before_return, "returning the device near neutral recentres the baseline")
	tilt.queue_free()

func _test_disabled_and_suspended_sampling() -> void:
	var samples := {"gravity": Vector3(0.0, -1.0, 0.0), "gyroscope": Vector3.ZERO}
	var tilt = _new_tilt(samples)
	_check(tilt.is_processing(), "available and enabled device tilt samples")
	tilt.set_enabled(false)
	_check(not tilt.is_processing(), "disabling gyro parallax stops processing")
	_check(tilt.tilt().is_zero_approx(), "disabling clears the applied tilt")
	tilt.set_enabled(true)
	tilt._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(not tilt.is_processing(), "background pause stops sampling")
	tilt._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check(tilt.is_processing(), "resuming restarts sampling when enabled and available")
	tilt.queue_free()

func _test_game_setting_persistence() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		_check(false, "Game autoload exists for setting persistence")
		return
	var old_path: String = game.save_path
	var old_settings: Dictionary = game.settings.duplicate(true)
	var old_progress = game.progress
	game.save_path = THROWAWAY_SAVE
	var seeded_save := {
		"progress": old_progress.to_dict(),
		"settings": {"locale": "pt", "orientation": "portrait"},
	}
	_check(SaveManager.save(seeded_save, THROWAWAY_SAVE), "throwaway profile is seeded")
	game.load_save()
	_check(game.gyro_parallax_enabled(), "gyro parallax defaults to on for a profile without the setting")
	game.set_gyro_parallax_enabled(false)
	var saved := SaveManager.load(THROWAWAY_SAVE)
	_check(not bool(saved.get("settings", {}).get("gyro_parallax", true)), "off setting persists to the throwaway profile")
	game.load_save()
	_check(not game.gyro_parallax_enabled(), "off setting reloads from the throwaway profile")
	game.settings = old_settings
	game.progress = old_progress
	game.save_path = old_path
	var tilt_service = root.get_node_or_null("DeviceTiltService")
	if tilt_service != null:
		tilt_service.set_enabled(bool(old_settings.get("gyro_parallax", true)))
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
