extends SceneTree

# Windowed captures (portrait + landscape, 4 reference resolutions) of the hero bubble showing the
# longest F6b mechanic tutorial text, saved in docs/qa/mechanic_tutorials/. Also asserts the
# longest text fits the bubble (no overflow) inside the screen in all 4 resolutions.
# Usage: godot --path . --script res://tests/capture_mechanic_tutorials.gd [out_dir] [pt|en]

const VIEWS := [
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "portrait_360x800", "orientation": "portrait", "window": Vector2i(540, 1200)},
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "landscape_740x360", "orientation": "landscape", "window": Vector2i(1480, 720)},
]
const TUT_KEYS := [
	"tut_veil_buried", "tut_veil_blind", "tut_joker", "tut_lock_vine", "tut_lock_stone",
	"tut_order", "tut_gust", "tut_invasion", "tut_small_zone",
]
const SAVE := "user://capture_mechanic_tutorials_save.json"

var _failures := 0

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_level():
	for i in 900:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			return current_scene
	return null

func _wait_settled(scene) -> void:
	for i in 900:
		if not bool(scene.call("is_dealing")) and scene.find_child("IntroOverlay", true, false) == null:
			return
		await process_frame

func _ensure_bubble(scene, text: String) -> bool:
	var mascot = scene.get("mascot")
	if mascot == null:
		return false
	for attempt in 3:
		if bool(scene.get("_pause_open")):
			scene.call("_close_pause")
		if bool(scene.get("_pause_pending")):
			scene.set("_pause_pending", false)
		mascot.call("hide_bubble", true)
		mascot.call("say_text", text, 30.0, "instruction")
		await _frames(16)
		if mascot.call("bubble_active") and not bool(scene.get("_pause_open")):
			return true
	return false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/mechanic_tutorials"
	var locale: String = args[1] if args.size() > 1 else "pt"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_path: String = game.save_path
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate()
	game.save_path = SAVE
	LevelLoader.deterministic = true
	game.set_locale(locale)
	var longest_key := "tut_veil_buried"
	for key in TUT_KEYS:
		if Localizer.t(key).length() > Localizer.t(longest_key).length():
			longest_key = key
	var text := Localizer.t(longest_key)
	print("LONGEST %s (%d chars): %s" % [longest_key, text.length(), text])
	for view in VIEWS:
		game.progress = ProgressManager.new()
		game.settings["orientation"] = view["orientation"]
		game.settings["mascot"] = true
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		game.endless_run = null
		game.tutorial_active = false
		game.current_level_id = "1"
		change_scene_to_file("res://scenes/level.tscn")
		var scene = await _wait_level()
		if scene == null:
			print("CAPTURE MECHANIC TUTORIALS FAIL: no LevelScreen for ", view["tag"])
			_failures += 1
			continue
		await _wait_settled(scene)
		var ok := await _ensure_bubble(scene, text)
		var mascot = scene.get("mascot")
		var bubble = mascot.get("_bubble") if mascot != null else null
		var rect: Rect2 = mascot.call("bubble_global_rect") if mascot != null else Rect2()
		var viewport: Rect2 = scene.get_viewport_rect()
		var overflow := bool(bubble.get("overflow")) if bubble != null else true
		var fits := ok and not overflow and rect.has_area() and viewport.grow(1.0).encloses(rect)
		print("BUBBLE %s key=%s fits=%s overflow=%s rect=%s viewport=%s" % [
			str(view["tag"]), longest_key, str(fits), str(overflow), str(rect), str(viewport.size)])
		if not fits:
			_failures += 1
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("%s/mechanic_tutorial_%s_%s.png" % [out, str(view["tag"]), locale])
		print("SHOT mechanic_tutorial_%s_%s %dx%d" % [str(view["tag"]), locale, image.get_width(), image.get_height()])
	LevelLoader.deterministic = false
	game.settings = saved_settings
	game.progress = saved_progress
	game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE MECHANIC TUTORIALS DONE failures=%d" % _failures)
	quit(1 if _failures > 0 else 0)
