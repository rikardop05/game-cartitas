extends SceneTree

# Captures of the Collection page 2 (30 Hero Cards, 15 per page) for visual review in
# docs/qa/collection30/: portrait + landscape.
#   godot --path . --script res://tests/capture_collection30.gd [out_dir]

const VIEWS := [
	{"tag": "portrait", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(1280, 720)},
]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/collection30"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate()
	var saved_path: String = game.save_path
	game.save_path = "user://capture_collection30_save.json"
	# First 20 medals/cards: page 2 shows l16-l20 earned and l21-l30 locked; art 1 unlocked,
	# art 2 locked at 20/30 with its placeholder.
	var p := ProgressManager.new()
	var by_level := LevelLoader.hero_cards_by_level()
	var ids: Array = by_level.keys()
	ids.sort_custom(func(a, b): return int(a) < int(b))
	for i in mini(20, ids.size()):
		var level_id := str(ids[i])
		var card := LevelLoader.hero_card_for_level(level_id)
		p.record_victory(level_id, 3, [])
		p.grant_hero_card(level_id, 3, card)
		p.grant_medal(level_id, 3, card)
		p.mark_seen(str(card.get("id", "")))
	p.mark_final_art_shown("final_art_1")
	game.progress = p
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		var scene := (load("res://scenes/collection.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		await _frames(8)
		scene.call("go_to_page", 1)
		await _frames(10)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/collection_page2_%s.png" % [out, str(view["tag"])])
		scene.queue_free()
		await process_frame
	game.progress = saved_progress
	game.settings = saved_settings
	game.save_path = saved_path
	if FileAccess.file_exists("user://capture_collection30_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_collection30_save.json"))
	quit(0)
