extends SceneTree

## Profiles the generated Card3D forward-tilt mesh cache across Memory, a level, and orientation changes.
## Usage: godot --path . --script res://tests/profile_forward_tilt_cache.gd -- <out_dir> <1920x1080|1080x1920>

const MEMORY_SEED := 20261216
const SAVE_PATH := "user://profile_forward_tilt_cache_save.json"
const MEMORY_FLIPS := 40
const MEMORY_FIRST_PASS_FLIPS := 20

var _out := ""
var _resolution := "1920x1080"
var _window_size := Vector2i(1920, 1080)
var _game: Node
var _renderer: Node
var _log: FileAccess
var _errors: Array[String] = []
var _previous_mesh_ids: Dictionary = {}

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _index in count:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path(str(args[0]) if args.size() > 0 else "res://docs/qa/perf/memory_flip/round2/cache_profile")
	if args.size() > 1:
		_resolution = str(args[1])
	if _resolution == "1080x1920":
		_window_size = Vector2i(1080, 1920)
	else:
		_resolution = "1920x1080"
		_window_size = Vector2i(1920, 1080)
	DirAccess.make_dir_recursive_absolute(_out)
	_log = FileAccess.open(_out.path_join("cache_%s.log" % _resolution), FileAccess.WRITE)
	_game = root.get_node_or_null("Game")
	_renderer = root.get_node_or_null("CardRender3D")
	if _game == null or _renderer == null or not bool(_renderer.call("can_render")):
		printerr("CACHE PROFILE FAIL: windowed Game and CardRender3D are required")
		quit(1)
		return
	_game.save_path = SAVE_PATH
	_game.progress = ProgressManager.new()
	_game.endless_run = null
	LevelLoader.deterministic = true
	Engine.max_fps = 60
	await _set_window(_window_size)
	var load_started_usec := Time.get_ticks_usec()
	await _renderer.call("prewarm_all")
	_write("LOAD prewarm_ms=%.2f window=%s oversample=%.2f" % [
		float(Time.get_ticks_usec() - load_started_usec) / 1000.0,
		str(DisplayServer.window_get_size()), UiHelpers.ui_oversample()])
	_write_cache_stats("after_loading")
	_previous_mesh_ids = _cache_mesh_ids()
	await _profile_memory_flips()
	_write_cache_stats("after_memory_%d_flips" % MEMORY_FLIPS)
	_write_cache_identity_delta("after_memory_%d_flips" % MEMORY_FLIPS)
	await _open_level_and_probe()
	LevelLoader.deterministic = false
	_game.save_path = SaveManager.DEFAULT_PATH
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	if _log != null:
		_log.close()
	if _errors.is_empty():
		print("CACHE PROFILE OK resolution=%s out=%s" % [_resolution, _out])
		quit(0)
		return
	for error in _errors:
		printerr("CACHE PROFILE FAIL: " + error)
	quit(1)

func _set_window(size: Vector2i) -> void:
	_game.settings["orientation"] = "portrait" if size.y > size.x else "landscape"
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	root.size = size
	_game.sync_content_scale()
	await _frames(8)

func _profile_memory_flips() -> void:
	var packed := load("res://scenes/memory.tscn") as PackedScene
	if packed == null:
		_errors.append("Memory scene failed to load")
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	await _frames(5)
	scene.call("start_table", 5, MEMORY_SEED)
	await _frames(12)
	var card_views: Array = scene.get("_card_views")
	if card_views.is_empty():
		_errors.append("Memory card views were not created")
		scene.queue_free()
		return
	for flip_index in MEMORY_FLIPS:
		var view: Dictionary = card_views[flip_index % card_views.size()]
		var show_face := not bool(view.get("shown_face", false))
		scene.call("_set_shown_face", view, show_face, true)
		await _frames(18)
		if flip_index + 1 == MEMORY_FIRST_PASS_FLIPS:
			_write_cache_stats("after_memory_%d_flips" % MEMORY_FIRST_PASS_FLIPS)
			_write_cache_identity_delta("after_memory_%d_flips" % MEMORY_FIRST_PASS_FLIPS)
	scene.queue_free()
	await _frames(3)

func _open_level_and_probe() -> void:
	_game.current_level_id = "8"
	change_scene_to_file("res://scenes/level.tscn")
	var scene: Node = null
	for _index in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			scene = current_scene
			break
	if scene == null:
		_errors.append("Level 8 did not load")
		return
	for _index in 1800:
		await process_frame
		if not bool(scene.call("is_dealing")) and scene.find_child("IntroOverlay", true, false) == null:
			break
	_write_cache_stats("after_level_load")
	_write_cache_identity_delta("after_level_load")
	var board_nodes: Dictionary = scene.get("_board_nodes")
	var controller: Variant = scene.get("controller")
	if board_nodes.is_empty() or controller == null or controller.board.cards.is_empty():
		_errors.append("Level board cards were unavailable for hover/reveal")
		return
	var card: Card = controller.board.cards[0]
	var button := board_nodes.get(str(card.id)) as Button
	if button == null or not is_instance_valid(button):
		_errors.append("Level card button was unavailable for hover/reveal")
		return
	var face := scene.call("_juice_face_of", button) as Control
	var art := scene.call("_juice_art_of", face) as TextureRect if face != null else null
	if art == null:
		_errors.append("Level card art was unavailable for hover")
		return
	scene.call("_juice_begin", button, face, art)
	scene.call("_juice_follow", button, Vector2(button.size.x * 0.9, button.size.y * 0.1))
	await _frames(4)
	scene.call("_juice_release", button)
	await _frames(24)
	_write_cache_stats("after_level_hover")
	_write_cache_identity_delta("after_level_hover")
	var target_face := str(scene.call("_face_kind", str(card.type), false))
	var reveal_started := bool(scene.call("_start_board_flip_live", button, target_face, Callable()))
	if reveal_started:
		await _frames(20)
	else:
		_errors.append("Level reveal did not acquire a live 3D view")
	_write_cache_stats("after_level_reveal")
	_write_cache_identity_delta("after_level_reveal")
	await _set_window(Vector2i(1080, 1920) if _window_size.x > _window_size.y else Vector2i(1920, 1080))
	_write_cache_stats("after_orientation_switch_1")
	_write_cache_identity_delta("after_orientation_switch_1")
	await _set_window(_window_size)
	_write_cache_stats("after_orientation_switch_2")
	_write_cache_identity_delta("after_orientation_switch_2")
	await _set_window(Vector2i(1080, 1920) if _window_size.x > _window_size.y else Vector2i(1920, 1080))
	_write_cache_stats("after_orientation_switch_3")
	_write_cache_identity_delta("after_orientation_switch_3")

func _write_cache_stats(stage: String) -> void:
	var cache: Dictionary = Card3D._forward_tilt_mesh_cache
	var payload_bytes := 0
	for value in cache.values():
		if not value is Mesh:
			continue
		var mesh := value as Mesh
		for surface_index in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface_index)
			for array_value in arrays:
				payload_bytes += _packed_array_bytes(array_value)
	var static_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
	_write("CACHE stage=%s resolution=%s window=%s entries=%d payload_MiB=%.3f engine_static_MiB=%.1f" % [
		stage, _resolution, str(DisplayServer.window_get_size()), cache.size(),
		float(payload_bytes) / 1048576.0, static_mb])

func _cache_mesh_ids() -> Dictionary:
	var result: Dictionary = {}
	for key in Card3D._forward_tilt_mesh_cache:
		var mesh: Variant = Card3D._forward_tilt_mesh_cache[key]
		if mesh is Mesh:
			result[str(key)] = mesh.get_instance_id()
	return result

func _write_cache_identity_delta(stage: String) -> void:
	var current := _cache_mesh_ids()
	var added := 0
	var replaced := 0
	var removed := 0
	for key in current:
		if not _previous_mesh_ids.has(key):
			added += 1
		elif int(_previous_mesh_ids[key]) != int(current[key]):
			replaced += 1
	for key in _previous_mesh_ids:
		if not current.has(key):
			removed += 1
	_write("CACHE_DELTA stage=%s added=%d replaced=%d removed=%d" % [stage, added, replaced, removed])
	_previous_mesh_ids = current

func _packed_array_bytes(value: Variant) -> int:
	if value is PackedVector2Array:
		return (value as PackedVector2Array).size() * 8
	if value is PackedVector3Array:
		return (value as PackedVector3Array).size() * 12
	if value is PackedVector4Array:
		return (value as PackedVector4Array).size() * 16
	if value is PackedFloat32Array:
		return (value as PackedFloat32Array).size() * 4
	if value is PackedFloat64Array:
		return (value as PackedFloat64Array).size() * 8
	if value is PackedInt32Array:
		return (value as PackedInt32Array).size() * 4
	if value is PackedInt64Array:
		return (value as PackedInt64Array).size() * 8
	if value is PackedByteArray:
		return (value as PackedByteArray).size()
	return 0

func _write(line: String) -> void:
	print(line)
	if _log != null:
		_log.store_line(line)
		_log.flush()
