class_name DeviceTilt
extends Node

signal availability_changed(available: bool)

# The sensors deliver their first sample some time after the app starts (heavy first frames, the OS
# registering the listeners): wait this long for one before concluding there is no sensor. A long frame
# counts at most PROBE_MAX_FRAME_SECONDS, so a loading stall cannot use the window up (O-28: the old
# 0.5 s probe expired on the Note9 and hid the Tilt row for good).
const AVAILABILITY_PROBE_SECONDS := 3.0
const PROBE_MAX_FRAME_SECONDS := 0.1
const DEAD_ZONE := 0.06
const RECENTER_TILT_LIMIT := 0.28
const RECENTER_RATE := 0.015
const TILT_SENSITIVITY := 2.4
const SMOOTHING_RATE := 9.0
const SENSOR_EPSILON_SQUARED := 0.0001
const MIN_SAMPLE_INTERVAL := 0.016
const MAX_SAMPLE_INTERVAL := 0.5

var _sensor_provider: Callable
var _forced_availability: Variant = null
var _available := false
var _availability_checked := false
var _enabled := true
var _application_suspended := false
var _probe_elapsed := 0.0
var _has_neutral_gravity := false
var _neutral_gravity := Vector3.ZERO
var _filtered_gravity := Vector3.ZERO
var _tilt := Vector2.ZERO
var _has_sample := false
var _last_sample := Vector3.ZERO
var _interp_from := Vector3.ZERO
var _interp_to := Vector3.ZERO
var _sample_age := 0.0
var _sample_interval := 0.05

func _ready() -> void:
	_availability_checked = OS.get_name() != "Android"
	_sync_processing()

func _process(delta: float) -> void:
	if _application_suspended:
		return
	if not _availability_checked:
		_probe_elapsed += minf(delta, PROBE_MAX_FRAME_SECONDS)
	var sample := _read_sensor_sample()
	var gyro: Vector3 = sample.get("gyroscope", Vector3.ZERO)
	var gravity: Vector3 = sample.get("gravity", Vector3.ZERO)
	if not _availability_checked:
		if gyro.length_squared() > SENSOR_EPSILON_SQUARED or gravity.length_squared() > 0.1:
			_availability_checked = true
			_set_availability(true)
			_sync_processing()
		elif _probe_elapsed >= AVAILABILITY_PROBE_SECONDS:
			_availability_checked = true
			_set_availability(false)
			_sync_processing()
			return
	if not _available or not _enabled:
		_sync_processing()
		return
	_update_tilt(gravity, delta)

func is_available() -> bool:
	if _forced_availability != null:
		return bool(_forced_availability)
	return _available

func tilt() -> Vector2:
	return _tilt

func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		_tilt = Vector2.ZERO
	_sync_processing()

func set_sensor_provider(provider: Callable) -> void:
	_sensor_provider = provider

# Test hook: permits desktop smokes to exercise the available-device UI and sensor path.
func set_availability_for_testing(available: bool) -> void:
	_forced_availability = available
	_availability_checked = true
	_set_availability(available)
	_sync_processing()

func clear_availability_override_for_testing() -> void:
	_forced_availability = null
	_available = false
	_availability_checked = OS.get_name() != "Android"
	_probe_elapsed = 0.0
	_tilt = Vector2.ZERO
	_sync_processing()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_application_suspended = true
		_tilt = Vector2.ZERO
		_sync_processing()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_application_suspended = false
		_has_sample = false
		# A sensor that did not answer in the first window gets another chance when the app returns.
		if OS.get_name() == "Android" and _forced_availability == null and not _available:
			_availability_checked = false
			_probe_elapsed = 0.0
		_sync_processing()

func _sync_processing() -> void:
	var probing := OS.get_name() == "Android" and not _availability_checked
	set_process(not _application_suspended and (probing or (_enabled and _available)))

func _read_sensor_sample() -> Dictionary:
	if _sensor_provider.is_valid():
		var provided: Variant = _sensor_provider.call()
		return provided if provided is Dictionary else {}
	if OS.get_name() != "Android":
		return {}
	return {
		"gyroscope": Input.get_gyroscope(),
		"gravity": Input.get_gravity(),
	}

func _set_availability(available: bool) -> void:
	if _available == available:
		return
	_available = available
	if not available:
		_tilt = Vector2.ZERO
	availability_changed.emit(available)

func _update_tilt(gravity: Vector3, delta: float) -> void:
	if gravity.length_squared() <= 0.1:
		return
	var measured := _interpolated_gravity(gravity.normalized(), delta)
	var alpha := 1.0 - exp(-SMOOTHING_RATE * maxf(delta, 0.0))
	if not _has_neutral_gravity:
		_neutral_gravity = measured
		_filtered_gravity = measured
		_has_neutral_gravity = true
		return
	_filtered_gravity = _filtered_gravity.lerp(measured, alpha).normalized()
	var difference := Vector2(
		_neutral_gravity.x - _filtered_gravity.x,
		_filtered_gravity.z - _neutral_gravity.z)
	var raw_tilt := _apply_dead_zone(difference * TILT_SENSITIVITY)
	if raw_tilt.length() < RECENTER_TILT_LIMIT:
		_neutral_gravity = _neutral_gravity.lerp(_filtered_gravity, RECENTER_RATE * maxf(delta, 0.0)).normalized()
	_tilt = _tilt.lerp(raw_tilt, alpha).limit_length(1.0)

# The phone's sensor may hand over a new sample only every 50-300 ms (Android sensor delay /
# throttling) while the menu renders at 60 fps. Using the raw value (or only exp-smoothing it)
# moves the parallax in steps. Instead, each new sample is reached by a linear ramp that lasts as
# long as the measured sample interval (one sample of latency), so every frame moves a little.
func _interpolated_gravity(sample: Vector3, delta: float) -> Vector3:
	_sample_age += maxf(delta, 0.0)
	if not _has_sample:
		_has_sample = true
		_interp_from = sample
		_interp_to = sample
		_last_sample = sample
		_sample_age = 0.0
		return sample
	if not sample.is_equal_approx(_last_sample):
		var interval := clampf(_sample_age, MIN_SAMPLE_INTERVAL, MAX_SAMPLE_INTERVAL)
		_sample_interval = lerpf(_sample_interval, interval, 0.5)
		_interp_from = _interp_value()
		_interp_to = sample
		_last_sample = sample
		_sample_age = maxf(delta, 0.0)  # this frame already counts: the ramp starts moving at once
	return _interp_value()

func _interp_value() -> Vector3:
	var progress := clampf(_sample_age / maxf(_sample_interval, MIN_SAMPLE_INTERVAL), 0.0, 1.0)
	return _interp_from.lerp(_interp_to, progress)

func _apply_dead_zone(value: Vector2) -> Vector2:
	var magnitude := value.length()
	if magnitude <= DEAD_ZONE:
		return Vector2.ZERO
	var scaled_magnitude := minf((magnitude - DEAD_ZONE) / (1.0 - DEAD_ZONE), 1.0)
	return value.normalized() * scaled_magnitude
