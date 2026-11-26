extends SceneTree

## Windowed visual evidence for PHASE U. Requires a GPU renderer.

const OUT_DIR := "res://docs/visual-reference/phase_u"
const LANDSCAPE := Vector2i(1280, 720)
const PORTRAIT := Vector2i(720, 1280)
const THROWAWAY_SAVE := "user://phase_u_capture_save.json"
const BACKGROUNDS := {
	"tavern": "res://assets/ui/loading/loading_bg_tavern.png",
	"council": "res://assets/ui/loading/loading_bg_council.png",
}

var _game: Node
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_game = root.get_node_or_null("Game")
	if _game == null:
		_failures.append("Game autoload unavailable")
		_finish()
		return
	_game.save_path = THROWAWAY_SAVE
	_remove_throwaway_save()
	LevelLoader.deterministic = true
	await _capture_loading("landscape", "tavern", LANDSCAPE)
	await _capture_loading("landscape", "council", LANDSCAPE)
	await _capture_loading("portrait", "tavern", PORTRAIT)
	await _capture_frog_qa()
	await _capture_first_level_frame()
	_finish()

func _capture_loading(orientation: String, background_key: String, window_size: Vector2i) -> void:
	_set_window(orientation, window_size)
	var preview := preload("res://scenes/loading.tscn").instantiate() as LoadingScreen
	preview.preview_only = true
	root.add_child(preview)
	await _frames(3)
	var path: String = BACKGROUNDS[background_key]
	preview.chosen_background_path = path
	var background := preview.find_child("LoadingBackground", true, false) as TextureRect
	background.texture = load(path) as Texture2D
	background.set_meta("source_path", path)
	await _shot("loading_%s_%s_%dx%d" % [background_key, orientation, window_size.x, window_size.y])
	preview.queue_free()
	await process_frame

func _capture_frog_qa() -> void:
	var preview := preload("res://scenes/loading.tscn").instantiate() as LoadingScreen
	preview.preview_only = true
	root.add_child(preview)
	await _frames(2)
	var frame_size: Vector2i = preview.frog_frame_size
	for background in [Color("#f2ead7"), Color("#26232c")]:
		var image := Image.create(frame_size.x * preview._frame_textures.size(), frame_size.y, false, Image.FORMAT_RGBA8)
		image.fill(background)
		for index in preview._frame_textures.size():
			var frame_image: Image = preview._frame_textures[index].get_image()
			image.blend_rect(frame_image, Rect2i(Vector2i.ZERO, frame_size), Vector2i(index * frame_size.x, 0))
		var tag := "light" if background.r > 0.5 else "dark"
		var path := "%s/frog_frames_%s.png" % [OUT_DIR, tag]
		if image.save_png(path) != OK:
			_failures.append("could not save %s" % path)
	preview.queue_free()
	await process_frame

func _capture_first_level_frame() -> void:
	_set_window("landscape", LANDSCAPE)
	_game.start_level("1")
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 30000:
		await process_frame
		var scene := current_scene
		if scene != null and scene.name == "LevelScreen" and scene.get("controller") != null and scene.deal_started:
			await RenderingServer.frame_post_draw
			await _shot("level_first_frame_after_loading")
			print("PHASE U TIMING resource=%.3fs prewarm=%.3fs loading=%.3fs level_visible=%.3fs clock=%.3fs" % [
				_game.last_loading_resource_seconds,
				_game.last_loading_prewarm_seconds,
				_game.last_loading_total_seconds,
				float(Time.get_ticks_msec() - started) / 1000.0,
				scene.controller.timer.elapsed_seconds(),
			])
			var direct_started := Time.get_ticks_msec()
			_game.start_level("1", false)
			var direct_scene_started := direct_started
			while Time.get_ticks_msec() - direct_started < 20000:
				await process_frame
				if current_scene != null and current_scene != scene and current_scene.name == "LevelScreen":
					direct_scene_started = Time.get_ticks_msec()
					break
			var direct_scene = current_scene
			var direct_built := false
			while Time.get_ticks_msec() - direct_started < 20000:
				if direct_scene != null and direct_scene.get("controller") != null and direct_scene.deal_started:
					direct_built = true
					break
				await process_frame
			print("PHASE U DIRECT BASELINE scene_visible=%.3fs scene_ready=%.3fs" % [
				float(direct_scene_started - direct_started) / 1000.0,
				float(Time.get_ticks_msec() - direct_started) / 1000.0 if direct_built else -1.0,
			])
			return
	_failures.append("level did not become visible during capture")

func _set_window(orientation: String, window_size: Vector2i) -> void:
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(window_size)
	root.size = window_size
	await _frames(3)

func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	if image.save_png(path) != OK:
		_failures.append("could not save %s" % path)
	else:
		print("PHASE U SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

func _frames(count: int) -> void:
	for _index in count:
		await process_frame

func _remove_throwaway_save() -> void:
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _finish() -> void:
	_game.save_path = SaveManager.DEFAULT_PATH
	LevelLoader.deterministic = false
	_remove_throwaway_save()
	if _failures.is_empty():
		print("PHASE U CAPTURES OK dir=%s" % ProjectSettings.globalize_path(OUT_DIR))
		quit(0)
		return
	for failure in _failures:
		printerr("PHASE U CAPTURE FAIL: " + failure)
	quit(1)
