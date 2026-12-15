class_name AmbientLayer
extends Control

# Ambient weather for one scene: falling leaves (3 depth layers), small drifting particles and
# occasional wind gusts, all driven by one WeatherDirector. A self-contained node: the Level and the
# menu only instantiate it (AmbientLayer.attach) right after their background, so it always draws
# BEHIND the Board/frame/HUD, and it never takes input. It pauses by itself when the app goes to the
# background and, through `pause_source`, with the game; Game.ambient_fx_changed turns it off.
#
# Renderer: GPUParticles2D works on gl_compatibility (no collision/attractors are used). If a
# platform cannot run them, set use_cpu (or AmbientLayer.force_cpu) and the same spec is built with
# CPUParticles2D behind the same interface (the leaf sway is the only thing the CPU path drops).

const ATLAS_DIR := "res://assets/fx/ambient/"
const WIND_SHEET := ATLAS_DIR + "wind.png"
const GUST_SHADER := preload("res://scripts/ui/ambient/gust_reveal.gdshader")
# Atlas grids (hframes, vframes); the atlas files ship no metadata into the APK, so they live here.
const LEAF_GRIDS := {
	"summer": Vector2i(4, 2),
	"autumn": Vector2i(4, 2),
	"spring": Vector2i(4, 2),
	"winter": Vector2i(4, 2),
	"fantasy": Vector2i(4, 2),
}
# Last valid anim_offset of each leaf atlas (winter/fantasy have 7 frames: the 8th cell is empty).
const LEAF_OFFSET_MAX := {"summer": 0.9999, "autumn": 0.8749, "spring": 0.9999, "winter": 0.8749, "fantasy": 0.9999}
# Leaf atlas cell (px) of the painted art: scales below are tuned so a leaf keeps its on-screen size.
const LEAF_CELL := 256.0
# Painted mist (3x2 cells of 1024x192) and sand gusts (3x2 cells of 768x256).
const MIST_SHEET := ATLAS_DIR + "mist.png"
const MIST_GRID := Vector2i(3, 2)
const SAND_GUST_SHEET := ATLAS_DIR + "sand_gust.png"
const SAND_GUST_GRID := Vector2i(3, 2)
const SAND_GUST_CELL := Vector2(768.0, 256.0)
# wind.png: 4x2 cells of 396x192, all 8 are gust streaks.
const WIND_GRID := Vector2i(4, 2)
const WIND_GUST_FRAMES := 8
# Cells of wind.png that are horizontal streaks (0, 1, 3, 5, 7); 2, 4 and 6 are spirals/tornado.
const WIND_STREAK_FRAMES := [0, 1, 3, 5, 7]
const WIND_CELL := Vector2(396.0, 192.0)
# particles_small.png: 8x11 cells of 64x64, 82 used; each kind is a range of the flipbook
# (anim_offset min..max straight from the sheet's metadata, which does not ship in the APK).
const SMALL_SHEET := ATLAS_DIR + "particles_small.png"
const SMALL_GRID := Vector2i(8, 11)
# rain.png: 4x2 cells of 64x256, 8 slanted streaks (one per cell).
const RAIN_SHEET := ATLAS_DIR + "rain.png"
const RAIN_GRID := Vector2i(4, 2)
const SMALL_KINDS := {
	"petals": Vector2(0.25, 0.3522),     # spring_petals
	"pollen": Vector2(0.3523, 0.409),    # gold_bits
	"motes": Vector2(0.4091, 0.5226),    # sparkles
	"sand": Vector2(0.7727, 0.8067),
	"dust": Vector2(0.8068, 0.8408),
	"embers": Vector2(0.8409, 0.8749),
	"fireflies": Vector2(0.875, 0.8976),
	"spray": Vector2(0.8977, 0.9317),    # glints
}
# Leaves: back / middle / front. amount at density 1.0 = 12 leaves on screen in total.
const LEAF_LAYERS := [
	# "cross" = seconds the slowest / fastest leaf of the layer takes to cross the whole screen.
	# scale x the 256 px atlas cell = displayed size: back ~18-24 px, mid ~26-35, front ~37-48 (design px;
	# never above the cell at the 2x oversample). Low density: about 5 leaves on screen at once.
	{"name": "Back", "amount": 3, "scale": Vector2(0.069, 0.095), "alpha": 0.55, "cross": Vector2(6.2, 4.6), "wind": 0.7},
	{"name": "Mid", "amount": 2, "scale": Vector2(0.103, 0.138), "alpha": 0.75, "cross": Vector2(5.1, 3.4), "wind": 1.0},
	{"name": "Front", "amount": 2, "scale": Vector2(0.146, 0.189), "alpha": 0.85, "cross": Vector2(4.5, 3.2), "wind": 1.35},
]
const WIND_PUSH := 70.0          # px/s^2 of sideways acceleration at full wind
const GUST_ALPHA := 0.5
const GUST_MAX_ACTIVE := 2
# Lightning: a soft glow behind the weather. The peak alpha is capped low (no full-screen
# blink), flashes are at most one every 8-15 s and none plays while the layer is frozen.
const LIGHTNING_PEAK_ALPHA := 0.10
const LIGHTNING_FIRST_MIN := 4.0
const LIGHTNING_FIRST_MAX := 9.0
const LIGHTNING_GAP_MIN := 8.0
const LIGHTNING_GAP_MAX := 15.0
# Falling things start FALL_MARGIN px above the top edge and live long enough to leave past the
# bottom edge (LIFETIME_SLACK x the slowest crossing), fading only over the last 5% of their life.
const FALL_MARGIN := 40.0
const LIFETIME_SLACK := 1.3
const FADE_IN_END := 0.03
const FADE_OUT_START := 0.95
# Leaves dim while they pass behind the top button row (design px from the top edge).
const TOP_BAND_PX := 56.0
const TOP_BAND_ALPHA := 0.3
const LEAF_SHADER := preload("res://scripts/ui/ambient/leaf_flipbook.gdshader")

# Motion of something that falls the whole `distance` (px): initial speed (v_min, v_max), gravity
# and lifetime so that the slowest piece needs t_slow seconds and the fastest t_fast. Gravity gives
# 40% of the fall at the mean time, so the vertical speed only ever grows (never zero or upwards).
static func fall_motion(distance: float, t_slow: float, t_fast: float) -> Dictionary:
	var t_mid := (t_slow + t_fast) * 0.5
	var g := 0.8 * distance / (t_mid * t_mid)
	return {
		"gravity": g,
		"v_min": (distance - 0.5 * g * t_slow * t_slow) / t_slow,
		"v_max": (distance - 0.5 * g * t_fast * t_fast) / t_fast,
		"lifetime": t_slow * LIFETIME_SLACK,
	}

# Seconds to cover `distance` starting at v0 with constant acceleration g (both along the fall).
static func travel_time(distance: float, v0: float, g: float) -> float:
	if g <= 0.0001:
		return distance / maxf(v0, 0.001)
	return (-v0 + sqrt(v0 * v0 + 2.0 * g * distance)) / g

# Seconds a typical (mean-speed) piece of this fall emitter takes to cross the screen, from its spec.
static func estimate_fall_seconds(emitter: Node) -> float:
	var spec: Dictionary = emitter.get_meta("spec")
	var speed: Vector2 = spec["speed"]
	var gravity: Vector2 = spec["gravity"]
	return travel_time(float(spec["distance"]), (speed.x + speed.y) * 0.5, gravity.y)

static var force_cpu := false

var profile: AmbientProfile
var director: WeatherDirector
var use_cpu := false
# Optional Callable() -> bool: true while the game is paused / an overlay is open.
var pause_source := Callable()

var leaf_emitters: Array = []    # back .. front
var small_emitters: Array = []   # one per kind listed in profile.small
var small_emitter: Node          # first of small_emitters (kept for older callers), or null
var _gust_parent: Node2D
var _gusts_active: Array = []
var _glow_texture: Texture2D
var _mist_texture: Texture2D
var _dot_texture: Texture2D
var _lightning_rect: ColorRect
var _lightning_tween: Tween
var _lightning_wait := 0.0
var _lightning_rng := RandomNumberGenerator.new()
var _app_paused := false
var _fx_enabled := true
var _frozen := false
var _wind := Vector2.ZERO
var _viewport_size := Vector2(360.0, 640.0)

# Adds the weather of `background_path` to `parent`, directly after `after` (the background node)
# so it sits behind everything added later. Returns the layer, or null when that art has no weather.
static func attach(parent: Node, background_path: String, after: Node = null, seed_value: int = 0) -> AmbientLayer:
	var profile := AmbientProfiles.for_path(background_path)
	if profile.is_empty():
		return null
	var layer := AmbientLayer.new()
	layer.name = "AmbientLayer"
	layer.setup(profile, seed_value)
	parent.add_child(layer)
	if after != null and after.get_parent() == parent:
		parent.move_child(layer, after.get_index() + 1)
	return layer

func setup(new_profile: AmbientProfile, seed_value: int = 0) -> void:
	profile = new_profile
	use_cpu = force_cpu
	director = WeatherDirector.new(profile.wind, profile.has_gusts(), seed_value)
	director.gust_started.connect(_on_gust_started)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	_fx_enabled = _read_fx_enabled()
	var game := get_node_or_null("/root/Game")
	if game != null and game.has_signal("ambient_fx_changed"):
		game.connect("ambient_fx_changed", _on_fx_setting_changed)
	resized.connect(_rebuild_emitters)
	_viewport_size = size if size.x > 1.0 else get_viewport_rect().size
	_build()
	_apply_state()

func _exit_tree() -> void:
	for gust in _gusts_active:
		if is_instance_valid(gust):
			gust.queue_free()
	_gusts_active.clear()
	if _lightning_tween != null and _lightning_tween.is_valid():
		_lightning_tween.kill()

func _read_fx_enabled() -> bool:
	var game := get_node_or_null("/root/Game")
	return game == null or not game.has_method("ambient_fx_enabled") or bool(game.call("ambient_fx_enabled"))

func _on_fx_setting_changed(enabled: bool) -> void:
	_fx_enabled = enabled
	_apply_state()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_app_paused = true
			_apply_state()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_app_paused = false
			_apply_state()

func _wants_frozen() -> bool:
	if _app_paused:
		return true
	return pause_source.is_valid() and bool(pause_source.call())

func is_frozen() -> bool:
	return _frozen

func is_fx_enabled() -> bool:
	return _fx_enabled

# --- building --------------------------------------------------------------------------------

func _rebuild_emitters() -> void:
	if size.x < 1.0 or size.y < 1.0 or size.is_equal_approx(_viewport_size):
		return
	_viewport_size = size
	for emitter in leaf_emitters:
		if is_instance_valid(emitter):
			emitter.queue_free()
	leaf_emitters.clear()
	for emitter in small_emitters:
		if is_instance_valid(emitter):
			emitter.queue_free()
	small_emitters.clear()
	small_emitter = null
	_build()
	_apply_state()

func _build() -> void:
	if profile.lightning:
		_build_lightning()
	if profile.has_leaves():
		_build_leaves()
	if profile.has_small():
		_build_small()
	if profile.has_gusts() and _gust_parent == null:
		_gust_parent = Node2D.new()
		_gust_parent.name = "Gusts"
		add_child(_gust_parent)

# Soft lightning glow, behind everything else in the layer. Built once per layer.
func _build_lightning() -> void:
	if _lightning_rect != null:
		return
	_lightning_rng.randomize()
	_lightning_rect = ColorRect.new()
	_lightning_rect.name = "Lightning"
	_lightning_rect.color = Color(0.82, 0.88, 1.0, 0.0)
	_lightning_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lightning_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_lightning_rect)
	move_child(_lightning_rect, 0)
	_lightning_wait = _lightning_rng.randf_range(LIGHTNING_FIRST_MIN, LIGHTNING_FIRST_MAX)

func _build_leaves() -> void:
	var texture := load(ATLAS_DIR + "leaves_%s.png" % profile.leaf_atlas) as Texture2D
	if texture == null:
		return
	var grid: Vector2i = LEAF_GRIDS.get(profile.leaf_atlas, Vector2i(4, 2))
	var distance := _viewport_size.y + 2.0 * FALL_MARGIN
	# The strongest wind this scene can blow (base + gust) decides how far a leaf can drift sideways.
	var peak_wind := minf(1.0, profile.wind + WeatherDirector.GUST_BOOST)
	for layer in LEAF_LAYERS:
		var cross: Vector2 = layer["cross"]
		var motion := fall_motion(distance, cross.x, cross.y)
		var scale_range: Vector2 = layer["scale"]
		var wind_gain := float(layer["wind"]) * WIND_PUSH
		# Emission starts above the top edge and, widened by the sideways drift the wind can cause in
		# one fall, also reaches past the side the wind comes from: a leaf is never born mid-screen.
		var fall_seconds := (cross.x + cross.y) * 0.5
		var drift := minf(0.5 * wind_gain * peak_wind * fall_seconds * fall_seconds, _viewport_size.x * 0.3)
		var half_width := _viewport_size.x * 0.5 + 60.0 + drift
		var widen := clampf(half_width / (_viewport_size.x * 0.5 + 60.0), 1.0, 1.7)
		var amount := maxi(1, roundi(float(layer["amount"]) * profile.leaf_density * widen))
		var tint := profile.leaf_tint
		tint.a = float(layer["alpha"])
		var spec := {
			"name": "Leaves" + str(layer["name"]),
			"amount": amount,
			"lifetime": float(motion["lifetime"]),
			"distance": distance,
			"texture": texture,
			"grid": grid,
			"anim_offset": Vector2(0.0, float(LEAF_OFFSET_MAX.get(profile.leaf_atlas, 0.9999))),
			"speed": Vector2(float(motion["v_min"]), float(motion["v_max"])),
			"scale": scale_range,
			"angular": 70.0,
			"spread": 22.0,
			"gravity": Vector2(0.0, float(motion["gravity"])),
			"wind_gain": wind_gain,
			# No turbulence: it blends the velocity toward noise and slowed a falling leaf to ~10% of
			# its speed (measured with tests/probe_leaf_track.gd), so leaves died mid-screen.
			"turbulence": 0.0,
			"color": tint,
			"additive": false,
			"box": Vector2(half_width, 4.0),
			"position": Vector2(_viewport_size.x * 0.5, -FALL_MARGIN),
			"ramp": Vector2(FADE_IN_END, FADE_OUT_START),
			"leaf_shader": true,
			"widen": widen,
		}
		var emitter := _make_emitter(spec)
		add_child(emitter)
		leaf_emitters.append(emitter)

func _build_small() -> void:
	for kind in profile.small_kinds():
		var spec := _small_spec(kind)
		if spec.is_empty():
			continue
		spec["amount"] = maxi(2, roundi(float(spec["amount"]) * profile.small_density))
		var emitter := _make_emitter(spec)
		emitter.name = "Small" + kind.capitalize()
		add_child(emitter)
		small_emitters.append(emitter)
	small_emitter = small_emitters[0] if not small_emitters.is_empty() else null

func _glow() -> Texture2D:
	if _glow_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = gradient
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		_glow_texture = tex
	return _glow_texture

# A small round dot with a solid core and a 1-2 px soft rim (pollen): reads at 4-8 px, unlike _glow().
func _dot() -> Texture2D:
	if _dot_texture == null:
		var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var d := Vector2(float(x) + 0.5 - 8.0, float(y) + 0.5 - 8.0).length() / 8.0
				image.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - d) / 0.35, 0.0, 1.0)))
		_dot_texture = ImageTexture.create_from_image(image)
	return _dot_texture

# A soft horizontal band (128x24, elliptical falloff): one piece of low mist.
func _mist() -> Texture2D:
	if _mist_texture == null:
		var image := Image.create(128, 24, false, Image.FORMAT_RGBA8)
		for y in 24:
			for x in 128:
				var dx := (float(x) + 0.5) / 64.0 - 1.0
				var dy := (float(y) + 0.5) / 12.0 - 1.0
				var d := clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
				image.set_pixel(x, y, Color(1, 1, 1, d * d * (3.0 - 2.0 * d)))
		_mist_texture = ImageTexture.create_from_image(image)
	return _mist_texture

# Spec of each small-particle kind (see AmbientProfile.small).
func _small_spec(kind: String) -> Dictionary:
	var w := _viewport_size.x
	var h := _viewport_size.y
	match kind:
		"rain":
			return _rain_spec(w, h)
		"swamp_mist":
			return _swamp_mist_spec(w, h)
		"spores":
			return _spores_spec(w, h)
		"candle_motes":
			return _candle_motes_spec(w, h)
		"fireflies_glow":
			return _fireflies_glow_spec(w, h)
		"embers_rise":
			return _embers_rise_spec(w, h)
	if not SMALL_KINDS.has(kind):
		return {}
	var sheet := load(SMALL_SHEET) as Texture2D
	var base := {
		"name": "Small", "amount": 14, "lifetime": 9.0, "texture": sheet if sheet != null else _glow(),
		"grid": SMALL_GRID if sheet != null else Vector2i(1, 1),
		"anim_offset": SMALL_KINDS[kind] if sheet != null else Vector2.ZERO,
		"speed": Vector2(6.0, 16.0), "scale": Vector2(0.3, 0.55),
		"angular": 0.0, "spread": 180.0, "gravity": Vector2(0.0, -3.0), "wind_gain": 0.5 * WIND_PUSH,
		"turbulence": 4.0, "color": Color(1, 1, 1, 0.85), "additive": false,
		"box": Vector2(w * 0.5, h * 0.5), "position": Vector2(w * 0.5, h * 0.5), "fade": true,
	}
	match kind:
		"dust":
			base.merge({"amount": 24, "scale": Vector2(0.28, 0.5), "color": Color(1.0, 0.95, 0.8, 0.8),
				"gravity": Vector2(0.0, 1.0), "lifetime": 11.0}, true)
		"motes":
			base.merge({"amount": 24, "scale": Vector2(0.45, 0.9), "color": Color(1.0, 0.92, 1.0, 0.95), "additive": true,
				"gravity": Vector2(0.0, -6.0), "speed": Vector2(4.0, 12.0), "lifetime": 10.0, "wind_gain": 0.0,
				"angular": 40.0}, true)
		"pollen":
			# Pollen is the gold orb of gold_bits (frame 34): the other cells of that range are gold
			# leaves and crescents, which read as moons or bananas.
			# Pollen: many tiny (4-8 px) translucent soft dots, not opaque coins.
			base.merge({"amount": 100, "texture": _dot(), "grid": Vector2i(1, 1), "anim_offset": Vector2.ZERO,
				"scale": Vector2(0.3, 0.5), "color": Color(1.0, 0.9, 0.5, 0.7),
				"gravity": Vector2(0.0, -1.0), "lifetime": 10.0, "angular": 0.0}, true)
		"fireflies":
			base.merge({"amount": 10, "scale": Vector2(0.5, 0.85), "color": Color(1.0, 1.0, 0.8, 1.0), "additive": true,
				"gravity": Vector2(0.0, -2.0), "speed": Vector2(4.0, 10.0), "lifetime": 8.0}, true)
		"embers":
			# Rise from the bottom edge for about 70% of the screen, then fade out (never to the icons).
			var rise := 0.7 * h
			base.merge({"amount": 24, "scale": Vector2(0.4, 0.8), "color": Color(1.0, 0.85, 0.6, 1.0), "additive": true,
				"gravity": Vector2(0.0, -14.0), "speed": Vector2(8.0, 20.0),
				"lifetime": travel_time(rise, 14.0, 14.0),
				"box": Vector2(w * 0.5, 8.0), "position": Vector2(w * 0.5, h + 10.0), "spread": 40.0,
				"direction": Vector2(0.0, -1.0)}, true)
		"sand":
			# Wind-blown grains: many small, dark ochre dots (contrast on the pale dunes) that get all
			# their motion from the wind, so they stream in horizontal bands along it and reverse with it.
			# Grains are 1-2 px specks (the 16 px dot at 0.08-0.14), light-to-mid ochre, never blurry discs.
			base.merge({"amount": 160, "texture": _dot(), "grid": Vector2i(1, 1), "anim_offset": Vector2.ZERO,
				"scale": Vector2(0.08, 0.14), "color": Color(0.82, 0.62, 0.32, 0.95),
				"gravity": Vector2(0.0, 1.5), "speed": Vector2(2.0, 14.0), "lifetime": 3.2,
				"wind_gain": 2.4 * WIND_PUSH, "spread": 180.0, "turbulence": 2.0,
				"box": Vector2(w * 0.5, h * 0.38), "position": Vector2(w * 0.5, h * 0.55)}, true)
		"spray":
			# Harbour mist: long low translucent bands over the water (y ~ 53-67% of the height),
			# alpha ~0.3, sliding slowly sideways with the wind.
			# The painted mist sheet (6 bands of 1024x192); the procedural band is the fallback.
			var mist_sheet := load(MIST_SHEET) as Texture2D
			base.merge({"amount": 8, "texture": mist_sheet if mist_sheet != null else _mist(),
				"grid": MIST_GRID if mist_sheet != null else Vector2i(1, 1), "anim_offset": Vector2(0.0, 0.9999),
				"scale": Vector2(0.11, 0.2) if mist_sheet != null else Vector2(0.9, 1.6),
				"color": Color(0.96, 0.98, 1.0, 0.35),
				"gravity": Vector2(0.0, 0.0), "speed": Vector2(3.0, 9.0), "spread": 20.0,
				"direction": Vector2(1.0, 0.0), "lifetime": 16.0, "wind_gain": 0.12 * WIND_PUSH, "angular": 0.0,
				"turbulence": 0.0, "box": Vector2(w * 0.5 + 60.0, h * 0.06), "position": Vector2(w * 0.5, h * 0.6)}, true)
		"petals":
			# Petals fall like leaves (a little slower), from above the top edge to past the bottom one.
			var petal_distance := h + 2.0 * FALL_MARGIN
			var petal_motion := fall_motion(petal_distance, 7.0, 5.0)
			base.merge({"amount": 8, "scale": Vector2(0.28, 0.46), "color": Color(1, 1, 1, 0.95),
				"distance": petal_distance, "ramp": Vector2(FADE_IN_END, FADE_OUT_START),
				"gravity": Vector2(0.0, float(petal_motion["gravity"])),
				"speed": Vector2(float(petal_motion["v_min"]), float(petal_motion["v_max"])), "angular": 120.0,
				"spread": 22.0, "direction": Vector2(0.0, 1.0), "box": Vector2(w * 0.5 + 100.0, 4.0),
				"position": Vector2(w * 0.5, -FALL_MARGIN), "lifetime": float(petal_motion["lifetime"])}, true)
	return base

# Rain: fast slanted streaks falling from above the top edge, pushed sideways by the wind.
func _rain_spec(w: float, h: float) -> Dictionary:
	var sheet := load(RAIN_SHEET) as Texture2D
	if sheet == null:
		return {}
	var distance := h + 2.0 * FALL_MARGIN
	var motion := fall_motion(distance, 1.15, 0.85)
	return {
		"name": "Rain", "amount": 110, "lifetime": float(motion["lifetime"]),
		"texture": sheet, "grid": RAIN_GRID, "anim_offset": Vector2(0.0, 0.9999),
		"distance": distance, "ramp": Vector2(0.02, 0.95),
		"speed": Vector2(float(motion["v_min"]), float(motion["v_max"])),
		"scale": Vector2(0.35, 0.55), "angular": 0.0, "spread": 4.0,
		"gravity": Vector2(0.0, float(motion["gravity"])),
		"wind_gain": 1.5 * WIND_PUSH, "turbulence": 0.0,
		"color": Color(0.78, 0.86, 1.0, 0.62), "additive": false,
		"box": Vector2(w * 0.55, 4.0), "position": Vector2(w * 0.5, -FALL_MARGIN),
		"direction": Vector2(0.0, 1.0),
	}

# Low mist over swamp water: the painted mist bands, wide, slow and low on the screen. Several
# bands so the lower half really reads as fog in a still frame.
func _swamp_mist_spec(w: float, h: float) -> Dictionary:
	var sheet := load(MIST_SHEET) as Texture2D
	return {
		"name": "SwampMist", "amount": 15, "lifetime": 20.0,
		"texture": sheet if sheet != null else _mist(),
		"grid": MIST_GRID if sheet != null else Vector2i(1, 1), "anim_offset": Vector2(0.0, 0.9999),
		"scale": Vector2(0.2, 0.3) if sheet != null else Vector2(1.4, 2.4),
		"speed": Vector2(2.0, 5.0), "angular": 0.0, "spread": 10.0,
		"gravity": Vector2(0.0, 0.0), "wind_gain": 0.1 * WIND_PUSH, "turbulence": 0.0,
		"color": Color(0.82, 0.95, 0.86, 0.42), "additive": false, "fade": true,
		"box": Vector2(w * 0.6, h * 0.06), "position": Vector2(w * 0.5, h * 0.76),
		"direction": Vector2(1.0, 0.0),
	}

# Floating spores: green-gold dots drifting up through the air (the 16 px dot at this size).
func _spores_spec(w: float, h: float) -> Dictionary:
	return {
		"name": "Spores", "amount": 60, "lifetime": 10.0,
		"texture": _dot(), "grid": Vector2i(1, 1), "anim_offset": Vector2.ZERO,
		"speed": Vector2(3.0, 9.0), "scale": Vector2(0.3, 0.5), "angular": 0.0, "spread": 180.0,
		"gravity": Vector2(0.0, -1.5), "wind_gain": 0.35 * WIND_PUSH, "turbulence": 3.0,
		"color": Color(0.85, 1.0, 0.55, 0.8), "additive": false, "fade": true,
		"box": Vector2(w * 0.5, h * 0.45), "position": Vector2(w * 0.5, h * 0.6),
	}

# Swamp fireflies: soft warm-green glows (additive dot), drifting slowly up out of the reeds.
func _fireflies_glow_spec(w: float, h: float) -> Dictionary:
	return {
		"name": "FirefliesGlow", "amount": 28, "lifetime": 11.0,
		"texture": _dot(), "grid": Vector2i(1, 1), "anim_offset": Vector2.ZERO,
		"speed": Vector2(3.0, 8.0), "scale": Vector2(0.55, 1.0), "angular": 0.0, "spread": 180.0,
		"gravity": Vector2(0.0, -2.0), "wind_gain": 0.3 * WIND_PUSH, "turbulence": 5.0,
		"color": Color(0.82, 1.0, 0.5, 0.95), "additive": true, "fade": true,
		"box": Vector2(w * 0.6, h * 0.5), "position": Vector2(w * 0.5, h * 0.68),
	}

# Dungeon embers: warm sparks rising off the floor (additive dot), fading before the top band.
func _embers_rise_spec(w: float, h: float) -> Dictionary:
	var rise := 0.6 * h
	return {
		"name": "EmbersRise", "amount": 36, "lifetime": travel_time(rise, 12.0, 16.0),
		"texture": _dot(), "grid": Vector2i(1, 1), "anim_offset": Vector2.ZERO,
		"speed": Vector2(10.0, 26.0), "scale": Vector2(0.45, 0.9), "angular": 0.0, "spread": 30.0,
		"gravity": Vector2(0.0, -16.0), "wind_gain": 0.0, "turbulence": 2.5,
		"color": Color(1.0, 0.72, 0.35, 0.95), "additive": true, "fade": true,
		"box": Vector2(w * 0.34, 10.0), "position": Vector2(w * 0.5, h + 8.0),
		"direction": Vector2(0.0, -1.0),
	}

# Candle-lit tavern: warm gold sparkles floating slowly in the light, no wind.
func _candle_motes_spec(w: float, h: float) -> Dictionary:
	var sheet := load(SMALL_SHEET) as Texture2D
	return {
		"name": "CandleMotes", "amount": 22, "lifetime": 11.0,
		"texture": sheet if sheet != null else _glow(),
		"grid": SMALL_GRID if sheet != null else Vector2i(1, 1),
		"anim_offset": Vector2(0.4091, 0.5226) if sheet != null else Vector2.ZERO,
		"speed": Vector2(3.0, 8.0), "scale": Vector2(0.5, 0.8), "angular": 20.0, "spread": 180.0,
		"gravity": Vector2(0.0, -2.0), "wind_gain": 0.0, "turbulence": 4.0,
		"color": Color(1.0, 0.82, 0.42, 0.95), "additive": true, "fade": true,
		"box": Vector2(w * 0.35, h * 0.3), "position": Vector2(w * 0.5, h * 0.55),
	}

# One emitter built from a spec, as GPUParticles2D or (use_cpu) CPUParticles2D.
func _make_emitter(spec: Dictionary) -> Node:
	var material: Material
	var grid: Vector2i = spec["grid"]
	if bool(spec.get("leaf_shader", false)) and not use_cpu:
		# Leaves: the same flipbook, drawn by leaf_flipbook.gdshader, which also dims them behind the
		# top button row (CanvasItemMaterial cannot do that). The CPU fallback keeps the plain material.
		var leaf_material := ShaderMaterial.new()
		leaf_material.shader = LEAF_SHADER
		leaf_material.set_shader_parameter("hframes", grid.x)
		leaf_material.set_shader_parameter("vframes", grid.y)
		leaf_material.set_shader_parameter("leaf_color", spec["color"])
		leaf_material.set_shader_parameter("fade_in_end", FADE_IN_END)
		leaf_material.set_shader_parameter("fade_out_start", FADE_OUT_START)
		leaf_material.set_shader_parameter("band_end", TOP_BAND_PX / maxf(_viewport_size.y, 1.0))
		leaf_material.set_shader_parameter("band_alpha", TOP_BAND_ALPHA)
		material = leaf_material
	else:
		var canvas_material := CanvasItemMaterial.new()
		if grid != Vector2i(1, 1):
			canvas_material.particles_animation = true
			canvas_material.particles_anim_h_frames = grid.x
			canvas_material.particles_anim_v_frames = grid.y
			canvas_material.particles_anim_loop = false
		if bool(spec["additive"]):
			canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = canvas_material
	var direction: Vector2 = spec.get("direction", Vector2(0.0, 1.0))
	var speed: Vector2 = spec["speed"]
	var scale_range: Vector2 = spec["scale"]
	var offset_range: Vector2 = spec["anim_offset"]
	var angular := float(spec["angular"])
	var ramp := Gradient.new()
	var color: Color = spec["color"]
	var clear := Color(color.r, color.g, color.b, 0.0)
	# Alpha over the particle's life: in over the first part, out over the last (leaves: 3% / 5%).
	var ramp_range := Vector2(0.2, 0.8) if bool(spec.get("fade", false)) else Vector2(0.08, 0.9)
	if spec.has("ramp"):
		ramp_range = spec["ramp"]
	ramp.offsets = PackedFloat32Array([0.0, ramp_range.x, ramp_range.y, 1.0])
	ramp.colors = PackedColorArray([clear, color, color, clear])
	var emitter: Node
	if use_cpu:
		var cpu := CPUParticles2D.new()
		cpu.amount = int(spec["amount"])
		cpu.lifetime = float(spec["lifetime"])
		cpu.preprocess = cpu.lifetime
		cpu.texture = spec["texture"]
		cpu.material = material
		cpu.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		cpu.emission_rect_extents = spec["box"]
		cpu.direction = direction
		cpu.spread = float(spec["spread"])
		cpu.gravity = spec["gravity"]
		cpu.initial_velocity_min = speed.x
		cpu.initial_velocity_max = speed.y
		cpu.angular_velocity_min = -angular
		cpu.angular_velocity_max = angular
		cpu.scale_amount_min = scale_range.x
		cpu.scale_amount_max = scale_range.y
		cpu.anim_offset_min = offset_range.x
		cpu.anim_offset_max = offset_range.y
		cpu.color_ramp = ramp
		emitter = cpu
	else:
		var gpu := GPUParticles2D.new()
		gpu.amount = int(spec["amount"])
		gpu.lifetime = float(spec["lifetime"])
		gpu.preprocess = gpu.lifetime
		gpu.texture = spec["texture"]
		gpu.material = material
		var process := ParticleProcessMaterial.new()
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		var box: Vector2 = spec["box"]
		process.emission_box_extents = Vector3(box.x, box.y, 1.0)
		process.direction = Vector3(direction.x, direction.y, 0.0)
		process.spread = float(spec["spread"])
		process.gravity = Vector3(spec["gravity"].x, spec["gravity"].y, 0.0)
		process.initial_velocity_min = speed.x
		process.initial_velocity_max = speed.y
		process.angular_velocity_min = -angular
		process.angular_velocity_max = angular
		process.scale_min = scale_range.x
		process.scale_max = scale_range.y
		process.anim_offset_min = offset_range.x
		process.anim_offset_max = offset_range.y
		process.anim_speed_min = 0.0
		process.anim_speed_max = 0.0
		var ramp_texture := GradientTexture1D.new()
		ramp_texture.gradient = ramp
		process.color_ramp = ramp_texture
		var turbulence := float(spec["turbulence"])
		if turbulence > 0.0:
			process.turbulence_enabled = true
			process.turbulence_noise_strength = turbulence * 0.1
			process.turbulence_noise_scale = 6.0
			process.turbulence_influence_min = 0.02
			process.turbulence_influence_max = 0.12
		gpu.process_material = process
		# Local to the emitter: covers the whole screen (plus a margin) so it is never culled.
		gpu.visibility_rect = Rect2(-spec["position"] - Vector2(130.0, 130.0), _viewport_size + Vector2(260.0, 260.0))
		emitter = gpu
	emitter.name = str(spec["name"])
	emitter.position = spec["position"]
	emitter.set_meta("spec", spec)
	return emitter

# --- state -------------------------------------------------------------------------------------

func _apply_state() -> void:
	var enabled := _fx_enabled
	visible = enabled
	_frozen = (not enabled) or _wants_frozen()
	var speed := 0.0 if _frozen else 1.0
	for emitter in _all_emitters():
		emitter.speed_scale = speed
		emitter.emitting = enabled
	for gust in _gusts_active:
		if is_instance_valid(gust) and gust.has_meta("tween"):
			var tween := gust.get_meta("tween") as Tween
			if tween != null and tween.is_valid():
				if _frozen:
					tween.pause()
				else:
					tween.play()
	if _lightning_tween != null and _lightning_tween.is_valid():
		if _frozen:
			_lightning_tween.pause()
		else:
			_lightning_tween.play()
	set_process(enabled)

func _all_emitters() -> Array:
	var result: Array = []
	for emitter in leaf_emitters:
		if is_instance_valid(emitter):
			result.append(emitter)
	for emitter in small_emitters:
		if is_instance_valid(emitter):
			result.append(emitter)
	return result

func _process(delta: float) -> void:
	if director == null:
		return
	var frozen := _wants_frozen() or not _fx_enabled
	if frozen != _frozen:
		_apply_state()
	if _frozen:
		return
	director.advance(delta)
	_wind = director.wind_vector()
	_push_wind()
	_advance_lightning(delta)

# Waits a random 8-15 s (4-9 s the first time) and then plays one soft flash.
func _advance_lightning(delta: float) -> void:
	if _lightning_rect == null:
		return
	_lightning_wait -= delta
	if _lightning_wait <= 0.0:
		_play_lightning()

# Two soft pulses (a bigger then a smaller one), never a rapid strobe: the peak alpha is
# LIGHTNING_PEAK_ALPHA and the whole flash takes about 1.7 s.
func _play_lightning() -> void:
	if _lightning_rect == null:
		return
	_lightning_wait = _lightning_rng.randf_range(LIGHTNING_GAP_MIN, LIGHTNING_GAP_MAX)
	if _lightning_tween != null and _lightning_tween.is_valid():
		_lightning_tween.kill()
	_lightning_rect.color = Color(0.82, 0.88, 1.0, 0.0)
	_lightning_tween = create_tween()
	_lightning_tween.tween_property(_lightning_rect, "color:a", LIGHTNING_PEAK_ALPHA, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lightning_tween.tween_property(_lightning_rect, "color:a", 0.03, 0.40).set_trans(Tween.TRANS_SINE)
	_lightning_tween.tween_property(_lightning_rect, "color:a", 0.05, 0.20).set_trans(Tween.TRANS_SINE)
	_lightning_tween.tween_property(_lightning_rect, "color:a", 0.0, 0.90).set_trans(Tween.TRANS_SINE)

# Wind -> particles: sideways acceleration on every emitter (more on the front layers), and the
# leaf supply swells and ebbs in waves (amount_ratio, cheap and smooth on GPUParticles2D).
func _push_wind() -> void:
	var flow := director.leaf_flow()
	for emitter in _all_emitters():
		var spec: Dictionary = emitter.get_meta("spec")
		var gain := float(spec["wind_gain"])
		var gravity: Vector2 = spec["gravity"]
		var accel := Vector2(_wind.x * gain, gravity.y + _wind.y * gain * 0.5)
		# A falling emitter never loses its fall: the draft can only nudge gravity, not cancel it.
		if spec.has("distance"):
			accel.y = maxf(accel.y, gravity.y * 0.8)
		if emitter is GPUParticles2D:
			# amount_ratio stays 1: changing it live makes in-flight GPU particles pop out mid-fall.
			(emitter.process_material as ParticleProcessMaterial).gravity = Vector3(accel.x, accel.y, 0.0)
		else:
			emitter.gravity = accel

# --- gusts -----------------------------------------------------------------------------------

func _on_gust_started(direction: float, duration: float) -> void:
	if _frozen or _gust_parent == null or _gusts_active.size() >= GUST_MAX_ACTIVE:
		return
	var sand := profile.gust_art == "sand"
	var sheet := load(SAND_GUST_SHEET if sand else WIND_SHEET) as Texture2D
	if sheet == null:
		return
	var grid := SAND_GUST_GRID if sand else WIND_GRID
	var cell := SAND_GUST_CELL if sand else WIND_CELL
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var sprite := Sprite2D.new()
	sprite.name = "Gust"
	sprite.texture = sheet
	sprite.hframes = grid.x
	sprite.vframes = grid.y
	# Horizontal streaks only: the tornado and spiral cells of the blue sheet are never drawn
	# (every cell of the sand sheet is a horizontal gust).
	if sand:
		sprite.frame = rng.randi_range(0, grid.x * grid.y - 1)
	else:
		sprite.frame = WIND_STREAK_FRAMES[rng.randi_range(0, WIND_STREAK_FRAMES.size() - 1)]
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shader_material := ShaderMaterial.new()
	shader_material.shader = GUST_SHADER
	shader_material.set_shader_parameter("cell_size", cell)
	shader_material.set_shader_parameter("tint", profile.gust_tint)
	shader_material.set_shader_parameter("progress", 0.0)
	shader_material.set_shader_parameter("alpha", 0.0)
	sprite.material = shader_material
	# Same on-screen size as the blue streaks (~140-240 px wide): the sand cells are 768 px wide.
	var scale_factor := rng.randf_range(0.3, 0.45) if sand else rng.randf_range(0.35, 0.6)
	var facing := 1.0 if direction >= 0.0 else -1.0
	sprite.scale = Vector2(scale_factor * facing, scale_factor)
	var travel := 150.0 * facing
	var y := rng.randf_range(TOP_BAND_PX + 40.0, maxf(TOP_BAND_PX + 80.0, _viewport_size.y * 0.7))
	# The sand gusts start nearer the middle so most of the sweep is on screen (and they are wide).
	var edge := 0.25 if sand else 0.1
	var start_x := _viewport_size.x * (edge if facing > 0.0 else 1.0 - edge) + rng.randf_range(-40.0, 40.0)
	sprite.position = Vector2(start_x, y)
	_gust_parent.add_child(sprite)
	_gusts_active.append(sprite)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(sprite, "position:x", start_x + travel, duration).set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(value: float) -> void: shader_material.set_shader_parameter("progress", value), 0.0, 1.0, duration)
	tween.tween_method(func(value: float) -> void:
		shader_material.set_shader_parameter("alpha", minf(1.0, sin(PI * value) * GUST_ALPHA * profile.gust_opacity)), 0.0, 1.0, duration)
	tween.chain().tween_callback(_finish_gust.bind(sprite))
	sprite.set_meta("tween", tween)

func _finish_gust(sprite: Node) -> void:
	_gusts_active.erase(sprite)
	if is_instance_valid(sprite):
		sprite.queue_free()
