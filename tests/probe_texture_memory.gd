extends SceneTree

## W3.1 / retention probe. Windowed (GPU) only, NOT part of the battery.
## Replays the Note9 memory-baseline sequence (menu -> map -> Level 5 -> menu -> Collection) and,
## on each screen, prints the texture memory the renderer reports plus every imported image still in
## the resource cache (ResourceLoader.has_cached), so textures retained across screens can be traced.
## Usage: godot --path . --script res://tests/probe_texture_memory.gd [-- <width>x<height>]
##   default window 720x1480 (Note9 aspect, half size). Output lines start with "PROBE".

const SAVE := "user://probe_texture_memory_save.json"

var _game: Node
var _image_paths: Array[String] = []

func _collect_images(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_collect_images(dir_path.path_join(sub))
	for file in dir.get_files():
		var ext := file.get_extension().to_lower()
		if ext in ["png", "webp", "jpg", "jpeg"] and FileAccess.file_exists(dir_path.path_join(file) + ".import"):
			_image_paths.append(dir_path.path_join(file))

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _mb(bytes: float) -> String:
	return "%.1f" % (bytes / 1048576.0)

func _report(label: String) -> void:
	await _frames(30)
	await RenderingServer.frame_post_draw
	print("PROBE SCREEN %s texture_mem=%s MB video_mem=%s MB static_mem=%s MB objects=%d resources=%d" % [
		label,
		_mb(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		_mb(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		_mb(Performance.get_monitor(Performance.MEMORY_STATIC)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
	])
	# Every imported image still in the resource cache (something keeps a reference to it).
	var total := 0.0
	for path in _image_paths:
		if ResourceLoader.has_cached(path):
			var tex := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE) as Texture2D
			var bytes := float(tex.get_width() * tex.get_height() * 4) if tex != null else 0.0
			total += bytes
			print("PROBE CACHED %s %s %dx%d rgba=%s MB" % [label, path, tex.get_width() if tex else 0, tex.get_height() if tex else 0, _mb(bytes)])
	print("PROBE CACHED_TOTAL %s rgba_equivalent=%s MB" % [label, _mb(total)])

func _wait_scene(scene_name: String, frames: int = 600) -> bool:
	for i in frames:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			return true
	return false

func _run() -> void:
	var size := Vector2i(720, 1480)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and "x" in args[0]:
		var parts := args[0].split("x")
		size = Vector2i(int(parts[0]), int(parts[1]))
	_collect_images("res://assets")
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = SAVE
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	# Same progress as the Note9 used for the baseline: Levels 1-4 done, pin on Level 5.
	var p := ProgressManager.new()
	for l in range(1, 5):
		p.record_victory(str(l), 3, [])
		p.grant_hero_card(str(l), 3, LevelLoader.hero_card_for_level(str(l)))
	_game.progress = p
	_game.settings["orientation"] = "portrait"
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	root.size = size
	await _frames(10)

	_game.go_to_menu()
	await _wait_scene("MainMenu")
	await _report("menu_cold")
	change_scene_to_file("res://scenes/level_select.tscn")
	await _wait_scene("LevelSelectMap")
	await _frames(20)
	await _report("map")
	_game.start_level("5")
	var in_level := await _wait_scene("LevelScreen", 1200)
	await _frames(120)  # let the ambient layer and the intro settle
	await _report("level5" if in_level else "level5_NOT_REACHED")
	_game.go_to_menu()
	await _wait_scene("MainMenu")
	await _report("menu_after_level")
	if "--flush" in OS.get_cmdline_user_args():
		# Retention experiment: drop the static caches that outlive a screen, then measure again.
		UiHelpers._card_texture_cache.clear()
		UiHelpers._card_texture_cache_lru.clear()
		UiHelpers._frame_cache.clear()
		UiHelpers._frame_cache_lru.clear()
		UiHelpers._shadow_cache.clear()
		UiHelpers._shadow_cache_lru.clear()
		UiHelpers._rotated_cache.clear()
		var level_script := load("res://scripts/ui/level_screen.gd")
		level_script.set("_back_arrow_cache", null)
		await _report("menu_after_level_flushed")
	_game.open_collection("", "menu")
	await _frames(20)
	await _report("collection_end")

	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	for suffix in ["", ".bak", ".corrupt"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	print("PROBE TEXTURE MEMORY DONE")
	quit(0)
