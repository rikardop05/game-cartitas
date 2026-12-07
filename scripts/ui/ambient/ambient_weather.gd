class_name WeatherDirector
extends RefCounted

# The wind of one scene: a direction and strength that drift smoothly over time, with occasional
# gusts, plus a slow "flow" that makes leaves arrive in waves instead of a constant drizzle.
# Pure logic (no nodes) so it can be stepped deterministically in tests: advance(delta) each frame.

signal gust_started(direction: float, duration: float)

const GUST_COOLDOWN_MIN := 5.0
const GUST_COOLDOWN_MAX := 11.0
const GUST_DURATION_MIN := 1.0
const GUST_DURATION_MAX := 1.8
const GUST_BOOST := 0.55

var base_wind := 0.3
var gusts_enabled := true
var time := 0.0

var _rng := RandomNumberGenerator.new()
var _phase_dir := 0.0
var _phase_strength := 0.0
var _phase_flow := 0.0
var _bias := 1.0
var _gust_timer := 0.0
var _gust_age := -1.0
var _gust_duration := 0.0
var _gust_dir := 1.0

func _init(wind: float = 0.3, with_gusts: bool = true, seed_value: int = 0) -> void:
	base_wind = clampf(wind, 0.0, 1.0)
	gusts_enabled = with_gusts and base_wind > 0.0
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	_phase_dir = _rng.randf() * TAU
	_phase_strength = _rng.randf() * TAU
	_phase_flow = _rng.randf() * TAU
	_bias = -1.0 if _rng.randf() < 0.5 else 1.0
	_gust_timer = _rng.randf_range(GUST_COOLDOWN_MIN * 0.4, GUST_COOLDOWN_MAX * 0.7)

func advance(delta: float) -> void:
	time += delta
	if _gust_age >= 0.0:
		_gust_age += delta
		if _gust_age >= _gust_duration:
			_gust_age = -1.0
	if gusts_enabled and _gust_age < 0.0:
		_gust_timer -= delta
		if _gust_timer <= 0.0:
			_start_gust()

func _start_gust() -> void:
	_gust_duration = _rng.randf_range(GUST_DURATION_MIN, GUST_DURATION_MAX)
	_gust_age = 0.0
	_gust_dir = signf(wind_vector().x)
	if _gust_dir == 0.0:
		_gust_dir = _bias
	_gust_timer = _rng.randf_range(GUST_COOLDOWN_MIN, GUST_COOLDOWN_MAX) / maxf(0.35, base_wind + 0.4)
	gust_started.emit(_gust_dir, _gust_duration)

func in_gust() -> bool:
	return _gust_age >= 0.0

# 0..1..0 bell over the life of the current gust, 0 outside one.
func gust_envelope() -> float:
	if _gust_age < 0.0:
		return 0.0
	return sin(PI * clampf(_gust_age / _gust_duration, 0.0, 1.0))

# Wind direction -1 (blows left) .. 1 (blows right); it swings slowly and changes sign now and then.
func direction() -> float:
	if base_wind <= 0.0:
		return 0.0
	var swing := sin(time * 0.083 + _phase_dir) * 0.75 + sin(time * 0.031 + _phase_dir * 1.7) * 0.4
	return clampf(_bias * 0.35 + swing, -1.0, 1.0)

# 0..1 strength: the scene's base wind breathing +-35%, boosted while a gust blows.
func strength() -> float:
	if base_wind <= 0.0:
		return 0.0
	var breath := 1.0 + sin(time * 0.21 + _phase_strength) * 0.22 + sin(time * 0.067 + _phase_strength * 2.3) * 0.13
	return clampf(base_wind * breath + gust_envelope() * GUST_BOOST, 0.0, 1.0)

# Wind as a unit-ish vector scaled by strength: x pushes sideways, y is a faint up/down draft.
func wind_vector() -> Vector2:
	var s := strength()
	return Vector2(direction() * s, sin(time * 0.13 + _phase_dir) * 0.08 * s)

# 0..1 leaf supply: slow waves (a rush of leaves, then a lull) so the air is not constantly full.
func leaf_flow() -> float:
	var wave := 0.5 + 0.5 * sin(time * 0.17 + _phase_flow) * sin(time * 0.053 + _phase_flow * 1.9 + 1.0)
	var bump := 0.5 + 0.5 * sin(time * 0.11 + _phase_flow * 0.6)
	return clampf(0.4 + 0.45 * wave + 0.25 * bump + gust_envelope() * 0.3, 0.4, 1.0)
