extends SceneTree

## Windowed captures of the ambient weather in the real menu and Levels (portrait and landscape).
## Usage (short timeout, <= 30 s per call):
##   godot --path . --script tests/capture_ambient.gd -- <out_dir_absolute> <menu|levels>

const MENU_ART := {
	"forest": "res://assets/ui/menu_backgrounds/menu_bg_forest.png",
	"library": "res://assets/ui/menu_backgrounds/menu_bg_library.png",
	"harbor": "res://assets/ui/menu_backgrounds/menu_bg_harbor.png",
}
const LEVELS := ["1", "5", "9"]
const VIEWS := [
	{"tag": "portrait", "orientation": "portrait", "window": Vector2i(450, 800)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(1280, 720)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _gust(scene: Node) -> void:
	var layer := scene.find_child("AmbientLayer", true, false) as AmbientLayer
	if layer != null and layer.profile.has_gusts():
		layer.director.call("_start_gust")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/ambient"
	var mode: String = args[1] if args.size() > 1 else "menu"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.save_path = "user://capture_ambient_save.json"
	game.progress = ProgressManager.new()
	LevelLoader.deterministic = true
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		if mode == "menu":
			var menu_script: GDScript = load("res://scripts/ui/main_menu.gd")
			for key in MENU_ART:
				menu_script.set("_session_menu_background", MENU_ART[key])
				var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
				root.add_child(menu)
				await _frames(14)
				_gust(menu)
				await _frames(45)
				await _shot("%s/ambient_menu_%s_%s.png" % [out, key, view["tag"]])
				menu.queue_free()
				await process_frame
		else:
			for level_id in LEVELS:
				game.current_level_id = level_id
				game.endless_run = null
				var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
				root.add_child(level)
				await _frames(70)
				_gust(level)
				await _frames(45)
				await _shot("%s/ambient_level%s_%s.png" % [out, level_id, view["tag"]])
				level.queue_free()
				await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_ambient_save.json"))
	quit(0)
