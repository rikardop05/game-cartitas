extends SceneTree

## Windowed look at the ambient weather over a bare background (no Board). Usage (short timeout!):
##   godot --path . --script tests/capture_ambient_layer.gd -- <out_dir_absolute> <prefix>

const SHOTS := [
	{"tag": "autumn_landscape", "bg": "res://assets/ui/background_autumn.png", "window": Vector2i(1280, 720), "design": Vector2(640, 360)},
	{"tag": "desert_portrait", "bg": "res://assets/ui/backgrounds/level_09_portrait.png", "window": Vector2i(450, 800), "design": Vector2(360, 640)},
	{"tag": "meadow_landscape", "bg": "res://assets/ui/background.png", "window": Vector2i(1280, 720), "design": Vector2(640, 360)},
	{"tag": "library_portrait", "bg": "res://assets/ui/menu_backgrounds/menu_bg_library.png", "window": Vector2i(450, 800), "design": Vector2(360, 640)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/ambient"
	var prefix: String = args[1] if args.size() > 1 else "ambient"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.save_path = "user://capture_ambient_save.json"
	for shot in SHOTS:
		game.settings["orientation"] = "landscape" if shot["design"].x > shot["design"].y else "portrait"
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(shot["window"])
		root.size = shot["window"]
		game.sync_content_scale()
		await _frames(4)
		var host := Control.new()
		host.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(host)
		var landscape: bool = shot["design"].x > shot["design"].y
		var background := UiHelpers.make_background(landscape, 0, shot["bg"])
		host.add_child(background)
		var layer := AmbientLayer.attach(host, shot["bg"], background, 21)
		await _frames(8)
		if layer != null and layer.profile.has_gusts():
			layer.director.call("_start_gust")
		await _frames(50)
		await _shot("%s/%s_%s.png" % [out, prefix, shot["tag"]])
		host.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_ambient_save.json"))
	quit(0)
