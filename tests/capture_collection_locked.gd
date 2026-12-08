extends SceneTree

## Silhouette check (W3.1 follow-up, docs/qa/memory-baseline-2026-12.md). Windowed (GPU) only, NOT part
## of the battery. Opens the Collection with 8 Levels completed (so earned, padlocked-by-level and
## plain locked cards show together) in 360x640 and 640x360, PT and EN, and captures the grid at the
## top and scrolled to the end. Run it before and after the cards switch to the silhouette textures
## and compare the two folders by eye (and with tests/cmp_images.gd style diffs).
## Usage: godot --path . --script res://tests/capture_collection_locked.gd -- <out_dir_absolute> [prefix]

const SAVE := "user://capture_collection_locked_save.json"
const VIEWS := {"portrait": Vector2i(360, 640), "landscape": Vector2i(640, 360)}
const COMPLETED := 8

var _game: Node
var _out := ""
var _prefix := "shot"

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _prefix, shot_name])
	print("SHOT ", shot_name)

func _wait_scene(scene_name: String, frames: int = 900) -> Node:
	for i in frames:
		await process_frame
		if current_scene != null and current_scene.name == scene_name:
			return current_scene
	return null

func _scroller(node: Node) -> ScrollContainer:
	if node is ScrollContainer:
		return node
	for child in node.get_children():
		var found := _scroller(child)
		if found != null:
			return found
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_capture_collection_locked"
	_prefix = args[1] if args.size() > 1 else "shot"
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = SAVE
	_game.settings["menu_bg_index"] = 0
	var failures: Array[String] = []
	for locale in ["pt", "en"]:
		_game.set_locale(locale)
		for o in VIEWS:
			var p := ProgressManager.new()
			p.tutorial_done = true
			for n in range(1, COMPLETED + 1):
				p.levels[str(n)] = {"completed": true, "stars": 3}
				p.grant_hero_card(n, 3, LevelLoader.hero_card_of(LevelLoader.read_level_file(n)))
			_game.progress = p
			_game.settings["orientation"] = o
			_game.apply_orientation()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(VIEWS[o])
			root.size = VIEWS[o]
			await _frames(6)
			_game.open_collection("", "menu")
			var collection := await _wait_scene("CollectionScreen")
			if collection == null:
				failures.append("%s %s: collection not reached" % [locale, o])
				continue
			await _frames(40)
			await _shot("%s_%s_top" % [locale, o])
			var scroller := _scroller(collection)
			if scroller != null:
				scroller.scroll_vertical = int(scroller.get_v_scroll_bar().max_value)
				await _frames(20)
				await _shot("%s_%s_end" % [locale, o])
			else:
				failures.append("%s %s: no ScrollContainer" % [locale, o])
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.set_locale("pt")
	for suffix in ["", ".bak", ".corrupt"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	for f in failures:
		printerr("CAPTURE FAIL: " + f)
	print("CAPTURE COLLECTION DONE failures=%d" % failures.size())
	quit(1 if not failures.is_empty() else 0)
