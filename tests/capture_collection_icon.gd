extends SceneTree

## Windowed capture of the main menu's Collection icon (the three corner icons), with and without the red
## "unseen card" dot, plus a 4x crop of the Collection button. Usage (short timeout!):
##   godot --path . --script tests/capture_collection_icon.gd -- <out_dir_absolute> <prefix> [pt|en]

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"tag": "landscape_1280x720", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(360, 640)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(path)
	return image

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/collection_icon"
	var prefix: String = args[1] if args.size() > 1 else "icon"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.save_path = "user://capture_collection_icon_save.json"
	if args.size() > 2:
		game.set_locale(args[2])
	var by_level := LevelLoader.hero_cards_by_level()
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		get_root().min_size = Vector2i.ZERO
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		for with_dot in [false, true]:
			game.progress = ProgressManager.new()
			if with_dot:
				for level_id in by_level.keys():
					game.progress.record_victory(str(level_id), 3, [])
					game.progress.grant_hero_card(level_id, 3, by_level[level_id])
					break
			var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
			root.add_child(menu)
			await _frames(30)
			var base := "%s/%s_%s_%s" % [out, prefix, view["tag"], "dot" if with_dot else "nodot"]
			var image := await _shot(base + ".png")
			var button := menu.find_child("CollectionButton", true, false) as Control
			if button != null:
				var scale := Vector2(root.size) / root.get_visible_rect().size
				var rect := button.get_global_rect()
				var pad := 6.0
				var region := Rect2i(Vector2i(((rect.position - Vector2(pad, pad)) * scale).floor()), Vector2i(((rect.size + Vector2(pad, pad) * 2.0) * scale).ceil()))
				region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
				var crop := image.get_region(region)
				crop.resize(crop.get_width() * 4, crop.get_height() * 4, Image.INTERPOLATE_NEAREST)
				crop.save_png(base + "_crop4x.png")
				print("ICON ", view["tag"], " dot=", with_dot, " rect=", rect, " badge=", (menu.find_child("UnseenBadge", true, false) as Control).visible)
			menu.queue_free()
			await _frames(3)
	quit(0)
