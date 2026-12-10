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
	_test_probe_waits_for_a_late_sensor()
	_test_dead_zone_and_smoothing_clamp()
	_test_recentering()
	_test_disabled_and_suspended_sampling()
	_test_slow_sensor_is_interpolated_every_frame()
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

# O-28: the probe is a window of real frames, not 0.5 s from boot. A long first frame (loading) and a
# sensor whose first sample arrives late must not make the device look sensorless.
func _test_probe_waits_for_a_late_sensor() -> void:
	var sample := {"gravity": Vector3.ZERO, "gyroscope": Vector3.ZERO}
	var tilt = DeviceTiltScript.new()
	tilt.set_sensor_provider(func() -> Dictionary: return sample)
	root.add_child(tilt)
	tilt._availability_checked = false  # as on Android at start-up
	tilt._process(2.0)  # a loading stall counts for at most PROBE_MAX_FRAME_SECONDS
	_check(not tilt._availability_checked, "one huge first frame does not end the probe")
	for i in 20:
		tilt._process(0.1)  # ~2.1 s with no sample yet
	_check(not tilt._availability_checked and not tilt.is_available(), "still probing after ~2 s without a sample")
	sample["gravity"] = Vector3(0.0, -9.8, 0.0)  # the first sample finally arrives
	tilt._process(0.016)
	_check(tilt._availability_checked and tilt.is_available(), "a late first sample marks the sensor available")
	tilt.queue_free()
	var none = DeviceTiltScript.new()
	none.set_sensor_provider(func() -> Dictionary: return {"gravity": Vector3.ZERO, "gyroscope": Vector3.ZERO})
	root.add_child(none)
	none._availability_checked = false
	for i in 40:
		none._process(0.1)  # 4 s of frames, no sensor at all
	_check(none._availability_checked and not none.is_available(), "no sample for the whole window means no sensor")
	none.queue_free()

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
	for _i in 6:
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

# A sensor that delivers one new sample every 300 ms must still move the tilt a little on EVERY
# 60 fps frame (no steps), and converge on the held value.
func _test_slow_sensor_is_interpolated_every_frame() -> void:
	var samples := {"gravity": Vector3(0.0, -1.0, 0.0), "gyroscope": Vector3.ZERO}
	var tilt = _new_tilt(samples)
	var dt := 1.0 / 60.0
	tilt._process(dt)
	var targets := [Vector3(-0.5, -0.8, 0.3), Vector3(-0.2, -0.9, -0.3), Vector3(0.3, -0.85, 0.4)]
	var previous: Vector2 = tilt.tilt()
	var frame := 0
	var max_step := 0.0
	var stalled := 0
	for target in targets:
		samples["gravity"] = target
		for _i in 18:  # 300 ms at 60 fps, the sample is held between updates
			tilt._process(dt)
			frame += 1
			var current: Vector2 = tilt.tilt()
			max_step = maxf(max_step, current.distance_to(previous))
			if frame > 24 and current.distance_to(previous) < 0.0005:
				stalled += 1
			previous = current
	_check(max_step < 0.12, "slow sensor: no jump larger than 0.12 per frame (max %.3f)" % max_step)
	_check(stalled <= 2, "slow sensor: the tilt keeps moving between samples (%d still frames)" % stalled)
	for _i in 120:
		tilt._process(dt)
	var settled: Vector2 = tilt.tilt()
	for _i in 10:
		tilt._process(dt)
	_check(tilt.tilt().distance_to(settled) < 0.002, "slow sensor: the tilt converges once the sensor holds still")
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
