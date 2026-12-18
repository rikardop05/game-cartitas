extends SceneTree

# Ambient of the new block scenes (Levels 16-30, one painting per block of five) and of the Memory
# table: the profiles exist (the portrait crop shares the scene's), the small field combines several
# kinds, each scene builds the emitters its profile promises, the storm's lightning stays subtle and
# the rain uses the delivered 4x2 atlas.

const THROWAWAY_SAVE := "user://smoke_ambient_scenes_save.json"

var _failures: Array[String] = []
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE AMBIENT SCENES FAIL: Game autoload not available")
		quit(1)
		return
	_game.save_path = THROWAWAY_SAVE
	_check_table()
	await _check_layers()
	await _check_cpu_fallback()
	_game.save_path = SaveManager.DEFAULT_PATH
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _failures.is_empty():
		print("SMOKE AMBIENT SCENES OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE AMBIENT SCENES FAIL: " + failure)
	quit(1)

func _check_table() -> void:
	for key in ["level_16", "level_21", "level_26", "memory_table"]:
		_check(AmbientProfiles.known_keys().has(key), "profile exists for %s" % key)
	_check(AmbientProfiles.key_for_path("res://assets/ui/backgrounds/level_21_portrait.png") == "level_21",
		"the portrait crop shares its scene's profile")
	var swamp := AmbientProfiles.for_path("res://assets/ui/backgrounds/level_16.png")
	_check(swamp.id == "swamp" and swamp.has_leaves() and swamp.has_small(), "the swamp has leaves and small particles")
	_check(swamp.small_kinds() == PackedStringArray(["fireflies_glow", "spores", "swamp_mist"]),
		"the swamp combines glowing fireflies, spores and low mist (%s)" % str(swamp.small_kinds()))
	_check(swamp.wind > 0.0 and swamp.wind < 0.5 and swamp.has_gusts(), "the swamp keeps a light breeze")
	var dungeon := AmbientProfiles.for_path("res://assets/ui/backgrounds/level_21.png")
	_check(dungeon.indoor and not dungeon.has_gusts() and not dungeon.has_leaves(), "the dungeon is a closed room")
	_check(dungeon.small_kinds() == PackedStringArray(["embers_rise", "dust"]), "the dungeon has rising embers and dust")
	var storm := AmbientProfiles.for_path("res://assets/ui/backgrounds/level_26.png")
	_check(storm.wind >= 0.9 and storm.has_gusts(), "the storm blows hard")
	_check(storm.lightning, "the storm has lightning")
	_check(storm.small_kinds() == PackedStringArray(["spray", "rain"]), "the storm has sea spray and rain")
	var tavern := AmbientProfiles.for_path("res://assets/ui/backgrounds/memory_table.png")
	_check(tavern.indoor and tavern.wind == 0.0 and not tavern.has_leaves(), "the tavern is a closed, windless room")
	_check(tavern.small_kinds() == PackedStringArray(["candle_motes"]), "the tavern has candle motes")
	_check(AmbientProfiles.for_path("res://assets/ui/backgrounds/memory_table_portrait.png").id == "tavern",
		"the portrait table shares the tavern profile")
	var probe := AmbientProfile.new()
	probe.small = " dust, ,spores,dust "
	_check(probe.small_kinds() == PackedStringArray(["dust", "spores"]),
		"small kinds are trimmed, ordered and unique (%s)" % str(probe.small_kinds()))
	_check(not probe.has_small() or probe.small_density > 0.0, "a density of 0 still means no small particles")

func _layer_for(key: String, size: Vector2) -> Array:
	var host := Control.new()
	host.size = size
	root.add_child(host)
	var background := ColorRect.new()
	background.name = "Background"
	host.add_child(background)
	var layer := AmbientLayer.attach(host, "res://assets/ui/backgrounds/%s.png" % key, background, 7)
	var board := Control.new()
	board.name = "Board"
	host.add_child(board)
	await process_frame
	await process_frame
	return [host, layer]

func _check_layers() -> void:
	for key in ["level_16", "level_21", "level_26", "memory_table"]:
		for size in [Vector2(360.0, 640.0), Vector2(640.0, 360.0)]:
			var tag := "%s %dx%d" % [key, int(size.x), int(size.y)]
			var made := await _layer_for(key, size)
			var host: Control = made[0]
			var layer: AmbientLayer = made[1]
			var profile := AmbientProfiles.for_path("res://assets/ui/backgrounds/%s.png" % key)
			_check(layer != null, "%s: a layer is built" % tag)
			if layer == null:
				host.queue_free()
				await process_frame
				continue
			var background := host.find_child("Background", false, false)
			var board := host.find_child("Board", false, false)
			_check(layer.get_index() == background.get_index() + 1 and layer.get_index() < board.get_index(),
				"%s: the layer sits right after the background and behind the Board" % tag)
			_check(layer.small_emitters.size() == profile.small_kinds().size(),
				"%s: one small emitter per kind (%d)" % [tag, layer.small_emitters.size()])
			_check(layer.small_emitter == (layer.small_emitters[0] if not layer.small_emitters.is_empty() else null),
				"%s: small_emitter is the first one" % tag)
			for emitter in layer.small_emitters:
				_check(emitter.get_parent() == layer and emitter.emitting,
					"%s: %s runs under the layer" % [tag, emitter.name])
			_check((layer.find_child("Gusts", false, false) != null) == profile.has_gusts(),
				"%s: gusts follow the profile" % tag)
			_check((layer.find_child("Lightning", false, false) != null) == profile.lightning,
				"%s: lightning follows the profile" % tag)
			if profile.indoor:
				_check(layer.director.strength() == 0.0, "%s: a closed room has no wind" % tag)
			if key == "level_26":
				var rain: Node = null
				for emitter in layer.small_emitters:
					if emitter.get_meta("spec")["grid"] == AmbientLayer.RAIN_GRID:
						rain = emitter
				_check(rain != null, "%s: the rain emitter uses the 4x2 rain atlas" % tag)
				if rain != null:
					_check(rain.texture.get_size() == Vector2(256, 512), "%s: the rain atlas is 256x512" % tag)
					_check(float(rain.get_meta("spec")["wind_gain"]) > AmbientLayer.WIND_PUSH,
						"%s: the wind really pushes the rain" % tag)
				_check(AmbientLayer.LIGHTNING_PEAK_ALPHA <= 0.1 and AmbientLayer.LIGHTNING_GAP_MIN >= 8.0,
					"%s: the lightning is subtle and at most one every 8 s" % tag)
				var flash := layer.find_child("Lightning", false, false) as ColorRect
				_check(flash != null and is_zero_approx(flash.color.a), "%s: no flash on the first frame" % tag)
				if flash != null:
					layer.call("_play_lightning")
					_check(layer.get("_lightning_wait") >= AmbientLayer.LIGHTNING_GAP_MIN
						and layer.get("_lightning_wait") <= AmbientLayer.LIGHTNING_GAP_MAX,
						"%s: after a flash the next one waits 8-15 s" % tag)
					var flash_tween: Tween = layer.get("_lightning_tween")
					_check(flash_tween != null and flash_tween.is_valid(), "%s: the flash is tweened" % tag)
					await process_frame
					await process_frame
					_check(flash.color.a <= AmbientLayer.LIGHTNING_PEAK_ALPHA + 0.001,
						"%s: the flash never goes above the cap (%.3f)" % [tag, flash.color.a])
			host.queue_free()
			await process_frame

func _check_cpu_fallback() -> void:
	AmbientLayer.force_cpu = true
	var made := await _layer_for("level_16", Vector2(360.0, 640.0))
	var host: Control = made[0]
	var layer: AmbientLayer = made[1]
	_check(layer != null and layer.small_emitters.size() == 3 and layer.small_emitters[0] is CPUParticles2D,
		"the CPU fallback builds the same several small emitters")
	if layer != null and layer.small_emitters.size() == 3:
		_check(layer.small_emitters[2].get_meta("spec")["grid"] == AmbientLayer.MIST_GRID,
			"the swamp mist reuses the painted mist sheet on the CPU path")
	AmbientLayer.force_cpu = false
	host.queue_free()
	await process_frame

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)
