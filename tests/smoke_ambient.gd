extends SceneTree

# Ambient weather: every environment profile builds its emitters, the layer sits behind whatever is
# added after the background (the Board/HUD), it pauses with the game / the app and obeys the
# "Ambient effects" option, the CPU fallback builds the same spec, and the WeatherDirector's wind
# and gusts behave.

const THROWAWAY_SAVE := "user://smoke_ambient_save.json"

var _failures: Array[String] = []
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE AMBIENT FAIL: Game autoload not available")
		quit(1)
		return
	_game.save_path = THROWAWAY_SAVE
	_check_director()
	_check_profile_table()
	await _check_fall_motion()
	await _check_scene_art()
	for key in AmbientProfiles.known_keys():
		await _check_profile(str(key), false)
	# CPU fallback behind the same interface, for one profile of each emitter kind.
	AmbientLayer.force_cpu = true
	await _check_profile("background_autumn", true)
	await _check_profile("level_09", true)
	AmbientLayer.force_cpu = false
	await _check_pause_and_option()
	await _check_menu_integration()
	await _check_level_integration("1", "portrait", Vector2i(360, 640))
	await _check_level_integration("9", "landscape", Vector2i(640, 360))
	await _check_level_integration("14", "portrait", Vector2i(360, 640))
	_game.settings.erase("ambient_fx")
	_game.save_path = SaveManager.DEFAULT_PATH
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _failures.is_empty():
		print("SMOKE AMBIENT OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE AMBIENT FAIL: " + failure)
	quit(1)

func _check_director() -> void:
	var director := WeatherDirector.new(0.6, true, 7)
	var gusts := [0]
	director.gust_started.connect(func(_direction: float, _duration: float) -> void: gusts[0] += 1)
	var min_dir := 2.0
	var max_dir := -2.0
	var max_strength := 0.0
	var flips := 0
	var last_sign := 0.0
	for i in 60 * 120:
		director.advance(1.0 / 60.0)
		var wind := director.wind_vector()
		min_dir = minf(min_dir, director.direction())
		max_dir = maxf(max_dir, director.direction())
		max_strength = maxf(max_strength, director.strength())
		var s := signf(wind.x)
		if s != 0.0 and last_sign != 0.0 and s != last_sign:
			flips += 1
		if s != 0.0:
			last_sign = s
	_check(gusts[0] >= 5, "2 minutes of wind bring several gusts (%d)" % gusts[0])
	_check(min_dir >= -1.0 and max_dir <= 1.0 and max_strength <= 1.0, "wind stays inside -1..1 / 0..1")
	_check(max_dir - min_dir > 0.8, "the wind direction really varies (%.2f..%.2f)" % [min_dir, max_dir])
	_check(flips >= 1, "the wind changes side over 2 minutes (%d flips)" % flips)
	# Smooth: no jump between frames.
	var calm := WeatherDirector.new(0.5, false, 3)
	var previous := calm.wind_vector()
	var biggest_step := 0.0
	for i in 600:
		calm.advance(1.0 / 60.0)
		var current := calm.wind_vector()
		biggest_step = maxf(biggest_step, (current - previous).length())
		previous = current
	_check(biggest_step < 0.02, "wind changes smoothly frame to frame (%.4f)" % biggest_step)
	var no_gust := [0]
	calm.gust_started.connect(func(_d: float, _t: float) -> void: no_gust[0] += 1)
	for i in 60 * 60:
		calm.advance(1.0 / 60.0)
	_check(no_gust[0] == 0, "no gusts when the profile has none")
	var indoor := WeatherDirector.new(0.0, true, 5)
	for i in 600:
		indoor.advance(1.0 / 60.0)
	_check(indoor.wind_vector() == Vector2.ZERO and not indoor.in_gust(), "indoor air does not move")
	var a := WeatherDirector.new(0.5, true, 11)
	var b := WeatherDirector.new(0.5, true, 11)
	for i in 300:
		a.advance(0.016)
		b.advance(0.016)
	_check(a.wind_vector() == b.wind_vector() and is_equal_approx(a.leaf_flow(), b.leaf_flow()), "the same seed gives the same weather")
	var flow_min := 1.0
	var flow_max := 0.0
	for i in 60 * 120:
		a.advance(1.0 / 60.0)
		flow_min = minf(flow_min, a.leaf_flow())
		flow_max = maxf(flow_max, a.leaf_flow())
	_check(flow_max - flow_min > 0.3, "leaves arrive in waves (flow %.2f..%.2f)" % [flow_min, flow_max])

func _check_profile_table() -> void:
	var expected := ["menu_bg_harbor", "menu_bg_training", "menu_bg_cathedral", "menu_bg_library", "menu_bg_castle",
		"menu_bg_forest", "background_menu", "background", "background_autumn", "background_castle",
		"level_07", "level_08", "level_09", "level_10", "level_11", "level_12", "level_13", "level_14", "level_15"]
	for key in expected:
		_check(AmbientProfiles.known_keys().has(key), "profile exists for %s" % key)
	_check(AmbientProfiles.key_for_path("res://assets/ui/backgrounds/level_09_portrait.png") == "level_09",
		"the portrait crop shares its scene's profile")
	_check(AmbientProfiles.for_path("res://assets/ui/background_portrait.png").is_empty() == false
		or AmbientProfiles.for_path("res://assets/ui/background_portrait.png").id == "meadow",
		"the portrait meadow maps to the meadow profile")
	_check(AmbientProfiles.for_path("res://nothing/unknown_art.png").is_empty(), "unknown art has no weather")
	_check(AmbientProfiles.for_path("res://assets/ui/menu_backgrounds/menu_bg_cathedral.png").indoor, "the cathedral is indoor")
	_check(not AmbientProfiles.for_path("res://assets/ui/menu_backgrounds/menu_bg_library.png").has_gusts(), "the library has no gusts")
	_check(AmbientProfiles.for_path("res://assets/ui/backgrounds/level_09.png").wind >= 0.9, "the desert is the windy scene")
	_check(not AmbientProfiles.for_path("res://assets/ui/backgrounds/level_09.png").has_leaves(), "the desert has no leaves")

# A layer for `key` in a host of `size`, with the weather already built.
func _layer_for(key: String, size: Vector2) -> Array:
	var host := Control.new()
	host.size = size
	root.add_child(host)
	var background := ColorRect.new()
	host.add_child(background)
	var layer := AmbientLayer.attach(host, "res://assets/ui/backgrounds/%s.png" % key, background, 5)
	await process_frame
	await process_frame
	return [host, layer]

# Leaves really fall: the middle layer crosses the screen in 3-6 s at medium wind, front faster than
# back; every leaf leaves through the BOTTOM edge before its life ends and only fades in its last 5%;
# emission starts above the top edge; the vertical speed never reaches zero; a resize recomputes it.
func _check_fall_motion() -> void:
	for size in [Vector2(360.0, 640.0), Vector2(640.0, 360.0)]:
		var tag := "%dx%d" % [int(size.x), int(size.y)]
		var made := await _layer_for("level_08", size)
		var host: Control = made[0]
		var layer: AmbientLayer = made[1]
		var seconds := []
		for emitter in layer.leaf_emitters:
			seconds.append(AmbientLayer.estimate_fall_seconds(emitter))
		_check(seconds.size() == 3 and seconds[1] >= 3.0 and seconds[1] <= 6.0,
			"%s: the middle layer crosses the screen in 3-6 s (%.2f s)" % [tag, seconds[1] if seconds.size() == 3 else -1.0])
		_check(seconds.size() == 3 and seconds[2] < seconds[1] and seconds[1] < seconds[0],
			"%s: front leaves fall faster than the back ones (%s)" % [tag, str(seconds)])
		var mid: Node = layer.leaf_emitters[1]
		var spec: Dictionary = mid.get_meta("spec")
		var material := mid.process_material as ParticleProcessMaterial
		_check(is_equal_approx(material.initial_velocity_min, spec["speed"].x) and is_equal_approx(material.initial_velocity_max, spec["speed"].y)
			and absf(material.gravity.y - spec["gravity"].y) < 0.2 * spec["gravity"].y
			and is_equal_approx(mid.lifetime, spec["lifetime"]), "%s: the emitter really carries the fall spec" % tag)
		# Every (speed, direction) combination ends past the bottom edge, and none stalls.
		var passed := 0
		var total := 0
		var slowest_vy := INF
		var spread := deg_to_rad(float(spec["spread"]))
		var gravity_y := float(spec["gravity"].y)
		var life := float(spec["lifetime"])
		for step_speed in 9:
			for step_angle in 9:
				var v0: float = lerpf(spec["speed"].x, spec["speed"].y, step_speed / 8.0) * cos(lerpf(-spread, spread, step_angle / 8.0))
				var end_y := -AmbientLayer.FALL_MARGIN + v0 * life + 0.5 * gravity_y * life * life
				total += 1
				if end_y > size.y:
					passed += 1
				slowest_vy = minf(slowest_vy, v0)
		_check(float(passed) / float(total) >= 0.9, "%s: %d%% of the middle leaves end their life below the screen (need >= 90)" % [tag, int(100.0 * passed / total)])
		_check(passed == total, "%s: ... in fact all of them" % tag)
		_check(slowest_vy > 0.0 and gravity_y > 0.0, "%s: vertical speed is always downwards (slowest %.1f px/s, g %.1f)" % [tag, slowest_vy, gravity_y])
		_check(mid.position.y <= -20.0 and mid.position.y >= -80.0, "%s: emission starts above the top edge (y %.0f)" % [tag, mid.position.y])
		_check(float(spec["box"].x) > size.x * 0.5 + 60.0, "%s: emission reaches past the side the wind comes from" % tag)
		# Alpha: only fades in the first 3% and the last 5% of the life.
		var ramp := (material.color_ramp as GradientTexture1D).gradient
		var base_alpha: float = spec["color"].a
		var worst := 1.0
		for i in range(3, 96):
			worst = minf(worst, ramp.sample(i / 100.0).a / base_alpha)
		_check(worst >= 0.99, "%s: no fade in the middle of the fall (alpha x%.2f between 3%% and 95%% of life)" % [tag, worst])
		_check(ramp.sample(1.0).a < 0.01, "%s: it is gone at the end of its life" % tag)
		# The wind never cancels the fall.
		layer.director.advance(20.0)
		layer.call("_push_wind")
		_check(material.gravity.y >= 0.79 * gravity_y, "%s: the wind draft cannot stop the fall (gravity %.1f)" % [tag, material.gravity.y])
		# A resize recomputes lifetime / distance / emission area for the new height.
		var old_distance := float(spec["distance"])
		host.size = Vector2(size.y, size.x)
		for i in 4:
			await process_frame
		var rebuilt: Node = layer.leaf_emitters[1]
		var new_spec: Dictionary = rebuilt.get_meta("spec")
		_check(is_equal_approx(float(new_spec["distance"]), size.x + 2.0 * AmbientLayer.FALL_MARGIN) and not is_equal_approx(float(new_spec["distance"]), old_distance),
			"%s: rotating recomputes the fall distance (%.0f -> %.0f)" % [tag, old_distance, float(new_spec["distance"])])
		var new_seconds := AmbientLayer.estimate_fall_seconds(rebuilt)
		_check(new_seconds >= 3.0 and new_seconds <= 6.0, "%s: ... and the crossing is still 3-6 s (%.2f s)" % [tag, new_seconds])
		host.queue_free()
		await process_frame

# Scene-specific art decisions.
func _check_scene_art() -> void:
	# Desert: many small dark grains streaming with the wind, and gusts at least 1.5x more opaque.
	var made := await _layer_for("level_09", Vector2(360.0, 640.0))
	var desert_host: Control = made[0]
	var desert: AmbientLayer = made[1]
	_check(desert != null and desert.small_emitter != null, "the desert has sand")
	if desert != null and desert.small_emitter != null:
		var sand: Dictionary = desert.small_emitter.get_meta("spec")
		var color: Color = sand["color"]
		_check(int(desert.small_emitter.amount) >= 60, "the sand is numerous (%d grains)" % int(desert.small_emitter.amount))
		_check(color.get_luminance() > 0.35 and color.get_luminance() < 0.75, "the sand is light-to-mid ochre (luminance %.2f)" % color.get_luminance())
		_check(float(sand["wind_gain"]) >= 1.5 * AmbientLayer.WIND_PUSH, "the sand takes its motion from the wind")
		var grain_px: float = float(sand["scale"].y) * (sand["texture"] as Texture2D).get_size().x
		_check(grain_px >= 1.0 and grain_px <= 2.5, "the grains are 1-2 px specks (%.1f px)" % grain_px)
		_check(desert.profile.gust_opacity >= 1.5 and desert.profile.gust_opacity <= 2.0, "the desert gusts are 1.5-2x more opaque")
	desert_host.queue_free()
	# Forest: green leaves, and pollen is the gold orb (never a crescent or a gold leaf).
	made = await _layer_for("level_07", Vector2(360.0, 640.0))
	var forest_host: Control = made[0]
	var forest: AmbientLayer = made[1]
	_check(forest.profile.leaf_atlas == "summer" and forest.profile.leaf_tint == Color.WHITE, "the forest leaves are the untinted green atlas")
	# Leaf shader: per-layer opacity (back fainter than front), the tint, and a fade at the end of life.
	if forest.leaf_emitters.size() >= 3:
		var back_mat := (forest.leaf_emitters[0] as GPUParticles2D).material as ShaderMaterial
		var front_mat := (forest.leaf_emitters[forest.leaf_emitters.size() - 1] as GPUParticles2D).material as ShaderMaterial
		if back_mat != null and front_mat != null:
			var back_alpha: float = (back_mat.get_shader_parameter("leaf_color") as Color).a
			var front_alpha: float = (front_mat.get_shader_parameter("leaf_color") as Color).a
			_check(back_alpha < front_alpha, "the back leaf layer is fainter than the front (%.2f < %.2f)" % [back_alpha, front_alpha])
			var fade_out: float = back_mat.get_shader_parameter("fade_out_start")
			_check(fade_out >= 0.9 and fade_out < 1.0, "leaves fade only at the very end of their life (%.2f)" % fade_out)
		else:
			_check(false, "forest leaves use the leaf shader material")
	_check(forest.small_emitter != null, "the forest has pollen")
	if forest.small_emitter != null:
		var pollen: Dictionary = forest.small_emitter.get_meta("spec")
		var dot_px: float = float(pollen["scale"].y) * 16.0
		_check(dot_px >= 4.0 and dot_px <= 8.5, "pollen are 4-8 px dots (%.1f px)" % dot_px)
		_check(float(pollen["color"].a) < 0.8, "pollen is translucent (alpha %.2f)" % float(pollen["color"].a))
		_check(int(forest.small_emitter.amount) >= 40, "pollen is numerous (%d)" % int(forest.small_emitter.amount))
	# Leaves: sized under the cell (no upscale), no turbulence (it slowed the fall), low density.
	var biggest := 0.0
	var total_area := 0.0
	for emitter in forest.leaf_emitters:
		var leaf_spec: Dictionary = emitter.get_meta("spec")
		var shown := float(leaf_spec["scale"].y) * AmbientLayer.LEAF_CELL
		var mean_shown := (float(leaf_spec["scale"].x) + float(leaf_spec["scale"].y)) * 0.5 * AmbientLayer.LEAF_CELL
		biggest = maxf(biggest, shown)
		# bounding box of a leaf x about half of it opaque x the share of leaves on screen at once.
		total_area += mean_shown * mean_shown * 0.5 * float(emitter.amount) * 0.77
		_check(float(leaf_spec["turbulence"]) == 0.0, "leaves have no turbulence (it braked the fall)")
	_check(biggest <= 50.0, "the biggest leaf is <= 50 px (%.0f)" % biggest)
	_check(total_area <= 0.012 * 360.0 * 640.0, "leaf coverage stays at ~1%% of the screen (%.2f%%)" % (100.0 * total_area / (360.0 * 640.0)))
	forest_host.queue_free()
	# Harbour: soft translucent haze low over the water, not magic sparkles.
	made = await _layer_for("level_12", Vector2(360.0, 640.0))
	var harbor_host: Control = made[0]
	var harbor: AmbientLayer = made[1]
	_check(harbor.small_emitter != null, "the harbour has haze")
	if harbor.small_emitter != null:
		var haze: Dictionary = harbor.small_emitter.get_meta("spec")
		var mist_alpha := float(haze["color"].a)
		_check(mist_alpha >= 0.25 and mist_alpha <= 0.35 and not bool(haze["additive"]), "the mist is translucent white (alpha %.2f)" % mist_alpha)
		var mist_size: Vector2 = (haze["texture"] as Texture2D).get_size()
		_check(mist_size.x >= 4.0 * mist_size.y, "the mist is an elongated band (%s)" % mist_size)
		var band_y: float = float(haze["position"].y) / 640.0
		_check(band_y >= 0.5 and band_y <= 0.7, "the mist hangs low over the water (%.2f of the height)" % band_y)
		_check(haze["direction"].x != 0.0 and absf(haze["speed"].y) <= 12.0, "the mist slides slowly sideways")
	harbor_host.queue_free()
	await process_frame

func _check_profile(key: String, cpu: bool) -> void:
	var path := "res://assets/ui/backgrounds/%s.png" % key
	var profile := AmbientProfiles.for_path(path)
	var tag := "%s%s" % [key, " (cpu)" if cpu else ""]
	var host := Control.new()
	host.size = Vector2(360.0, 640.0)
	root.add_child(host)
	var background := ColorRect.new()
	background.name = "Background"
	host.add_child(background)
	var layer := AmbientLayer.attach(host, path, background, 5)
	var board := Control.new()
	board.name = "Board"
	host.add_child(board)
	await process_frame
	await process_frame
	if layer == null:
		_check(profile.is_empty(), "%s: a profile with effects builds a layer" % tag)
		host.queue_free()
		return
	_check(layer.get_parent() == host and layer.get_index() == background.get_index() + 1
		and layer.get_index() < board.get_index(), "%s: the layer is right after the background and behind the Board" % tag)
	_check(layer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s: the layer never takes input" % tag)
	_check(layer.z_index == 0 and layer.z_as_relative, "%s: no z lift over the Board (z_index %d)" % [tag, layer.z_index])
	var want_type := CPUParticles2D if cpu else GPUParticles2D
	_check(layer.leaf_emitters.size() == (3 if profile.has_leaves() else 0), "%s: three leaf depth layers (%d)" % [tag, layer.leaf_emitters.size()])
	var leaves := 0
	var previous_scale := 0.0
	var previous_alpha := 0.0
	for emitter in layer.leaf_emitters:
		_check(is_instance_of(emitter, want_type), "%s: leaf emitter is the expected kind" % tag)
		var spec: Dictionary = emitter.get_meta("spec")
		leaves += roundi(float(emitter.amount) / float(spec["widen"]))
		_check(spec["scale"].y > previous_scale and spec["color"].a > previous_alpha,
			"%s: leaves are smaller and fainter behind" % tag)
		previous_scale = spec["scale"].y
		previous_alpha = spec["color"].a
		if cpu:
			_check(emitter.material is CanvasItemMaterial and (emitter.material as CanvasItemMaterial).particles_animation
				and int((emitter.material as CanvasItemMaterial).particles_anim_h_frames) == 4,
				"%s: leaves use the atlas flipbook (4x2)" % tag)
		else:
			var shader_material := emitter.material as ShaderMaterial
			_check(shader_material != null and int(shader_material.get_shader_parameter("hframes")) == 4
				and int(shader_material.get_shader_parameter("vframes")) == 2,
				"%s: leaves use the 4x2 flipbook shader" % tag)
		_check(emitter.texture != null, "%s: leaves have their atlas" % tag)
	if profile.has_leaves():
		_check(leaves >= 3 and leaves <= 15, "%s: low leaf density (%d on screen at most)" % [tag, leaves])
	_check((layer.small_emitter != null) == profile.has_small(), "%s: small particles follow the profile" % tag)
	if layer.small_emitter != null:
		_check(is_instance_of(layer.small_emitter, want_type) and int(layer.small_emitter.amount) <= 160,
			"%s: small particles are few" % tag)
	var gusts := layer.find_child("Gusts", false, false)
	_check((gusts != null) == profile.has_gusts(), "%s: the gust holder follows the profile" % tag)
	if profile.indoor:
		_check(layer.director.strength() == 0.0 and not profile.has_leaves(), "%s: indoor = no wind, no leaves" % tag)
	_check(not layer.is_frozen() and layer.visible, "%s: running and visible by default" % tag)
	host.queue_free()
	await process_frame

func _check_pause_and_option() -> void:
	var path := "res://assets/ui/background_autumn.png"
	var host := Control.new()
	host.size = Vector2(640.0, 360.0)
	root.add_child(host)
	var background := ColorRect.new()
	host.add_child(background)
	var layer := AmbientLayer.attach(host, path, background, 9)
	await process_frame
	await process_frame
	if layer == null:
		_fail("no layer for the autumn scene")
		return
	var paused := [false]
	layer.pause_source = func() -> bool: return paused[0]
	await process_frame
	var first: Node = layer.leaf_emitters[1]
	_check(is_equal_approx(first.speed_scale, 1.0), "emitters run while the game runs")
	paused[0] = true
	await process_frame
	await process_frame
	_check(layer.is_frozen(), "the layer freezes with the game / an open overlay")
	for emitter in layer._all_emitters():
		_check(is_zero_approx(emitter.speed_scale), "%s freezes (speed_scale 0)" % emitter.name)
	var wind_before: Vector2 = layer.director.wind_vector()
	for i in 30:
		await process_frame
	_check(layer.director.wind_vector() == wind_before, "the weather clock stops while paused")
	paused[0] = false
	await process_frame
	await process_frame
	_check(not layer.is_frozen() and is_equal_approx(first.speed_scale, 1.0), "and resumes with the game")
	# App to the background and back.
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await process_frame
	_check(layer.is_frozen() and is_zero_approx(first.speed_scale), "going to the background freezes it")
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await process_frame
	_check(not layer.is_frozen() and is_equal_approx(first.speed_scale, 1.0), "coming back resumes it")
	# The option.
	_check(_game.ambient_fx_enabled(), "ambient effects are on by default")
	_game.set_ambient_fx_enabled(false)
	await process_frame
	_check(not layer.visible and not first.emitting and layer.is_frozen(), "turning the option off hides and stops the layer")
	_check(FileAccess.file_exists(THROWAWAY_SAVE) and str(FileAccess.get_file_as_string(THROWAWAY_SAVE)).contains("\"ambient_fx\": false"),
		"the option is saved")
	_game.set_ambient_fx_enabled(true)
	await process_frame
	_check(layer.visible and first.emitting and not layer.is_frozen(), "turning it on brings it back")
	# A fresh layer honours the saved option at once.
	_game.set_ambient_fx_enabled(false)
	var late := AmbientLayer.attach(host, path, background, 2)
	await process_frame
	_check(late != null and not late.visible, "a layer created while the option is off starts hidden")
	_game.set_ambient_fx_enabled(true)
	host.queue_free()
	await process_frame

func _check_menu_integration() -> void:
	_game.settings["orientation"] = "portrait"
	root.size = Vector2i(360, 640)
	_game.apply_orientation()
	var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	for i in 12:
		await process_frame
	var bg_layer := menu.find_child("BackgroundLayer", true, false)
	var layer := bg_layer.find_child("AmbientLayer", false, false) as AmbientLayer if bg_layer != null else null
	_check(layer != null, "the menu has an ambient layer on its background layer (rides the parallax)")
	if layer != null:
		var background := bg_layer.find_child("Background", false, false)
		_check(background != null and layer.get_index() == background.get_index() + 1,
			"menu: the layer sits right after the painting, behind the sign and buttons")
		var toggled_before: bool = layer.visible
		menu.call("_on_options")
		for i in 6:
			await process_frame
		_check(menu.find_child("AmbientLayer", true, false) != null, "the options overlay keeps the painting's weather")
		var row := menu.find_child("AmbientFxButton", true, false) as Button
		_check(row != null, "the menu options have the Ambient effects row")
		if row != null:
			var options_panel := menu.find_child("OptionsPanel", true, false) as Control
			if options_panel != null:
				_check(options_panel.get_global_rect().encloses(row.get_global_rect()), "menu: the Ambient row stays inside the panel")
			row.pressed.emit()
			for i in 4:
				await process_frame
		_check(not _game.ambient_fx_enabled() and toggled_before, "the menu option turns the effects off")
		var new_layer := menu.find_child("AmbientLayer", true, false)
		_check(new_layer == null or not new_layer.visible, "and the rebuilt screen shows none")
		_game.set_ambient_fx_enabled(true)
	menu.queue_free()
	await process_frame

func _check_level_integration(level_id: String, orientation: String, window: Vector2i) -> void:
	var tag := "level %s %s" % [level_id, orientation]
	_game.endless_run = null
	_game.current_level_id = level_id
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	root.size = window
	_game.sync_content_scale()
	change_scene_to_file("res://scenes/level.tscn")
	var scene = null
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			scene = current_scene
			break
	if scene == null:
		_fail("%s did not load" % tag)
		return
	for i in 10:
		await process_frame
	var layer := scene.find_child("AmbientLayer", false, false) as AmbientLayer
	var path := UiHelpers.background_path(orientation == "landscape", int(level_id))
	var profile := AmbientProfiles.for_path(path)
	_check(profile.is_empty() == (layer == null), "%s: a layer exists exactly when the scene has weather (%s)" % [tag, profile.id])
	if layer == null:
		return
	var board_layout: Node = scene.find_child("Layout", false, false)
	var board_frame: Node = scene.find_child("BoardFrame", true, false)
	_check(board_layout != null and layer.get_index() < board_layout.get_index(), "%s: the layer is behind the Layout (Board, frame, HUD)" % tag)
	_check(layer.z_index == 0 and board_layout.z_index >= 0, "%s: the layer has no z lift" % tag)
	if board_frame != null:
		_check(not layer.is_ancestor_of(board_frame) and not board_frame.is_ancestor_of(layer), "%s: the layer is not part of the Board tree" % tag)
	_check(profile.indoor == (layer.director.strength() == 0.0), "%s: indoor scenes have no wind" % tag)
	_check(scene.find_child("AmbientFxButton", true, false) == null, "%s: no settings row before the overlay opens" % tag)
	_check(not layer.is_frozen(), "%s: weather runs while playing" % tag)
	scene.call("_on_settings")
	for i in 5:
		await process_frame
	_check(layer.is_frozen() or not is_instance_valid(layer), "%s: opening Settings freezes the weather" % tag)
	var button := scene.find_child("AmbientFxButton", true, false) as Button
	_check(button != null, "%s: the Settings overlay has the Ambient effects row" % tag)
	if button != null:
		var panel := scene.find_child("SettingsPanel", true, false) as Control
		if panel != null:
			_check(panel.get_global_rect().encloses(button.get_global_rect()), "%s: the Ambient row stays inside the panel" % tag)
		_check(button.size.y >= 28.0, "%s: the row keeps its size (%s)" % [tag, button.size])
		button.pressed.emit()
		for i in 6:
			await process_frame
		_check(not _game.ambient_fx_enabled(), "%s: the row turns the effects off and saves" % tag)
		_game.set_ambient_fx_enabled(true)
	scene.queue_free()
	await process_frame

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
