extends SceneTree

## Windowed captures of the Collection screen (grid with highlight + detail popup) in landscape
## 640x360 and portrait 360x640 (rendered at 2x). Requires a GPU renderer.
## godot --path . --script res://tests/capture_collection_ui.gd -- <out_dir_absolute> <file prefix, e.g. before_>

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "design": Vector2i(640, 360)},
	{"tag": "portrait_360x640", "orientation": "portrait", "design": Vector2i(360, 640)},
	{"tag": "landscape_1280x720", "orientation": "landscape", "design": Vector2i(1280, 720), "scale": 1},
]
const THROWAWAY_SAVE := "user://collection_ui_capture_save.json"

var _game: Node
var _out := ""
var _prefix := ""

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_audit/collection_ui"
	_prefix = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = THROWAWAY_SAVE
	_game.set_locale("pt")
	# L1/L3/L5 earned (L1 unseen -> New badge), L2 won with 2 stars (card still locked), the rest padlocked.
	_game.progress = ProgressManager.new()
	for level in [1, 2, 3, 5]:
		var stars := 2 if level == 2 else 3
		_game.progress.record_victory(str(level), stars, [])
		if level != 2:
			_game.progress.grant_hero_card(str(level), stars, LevelLoader.hero_card_for_level(str(level)))
	_game.progress.mark_seen("l03_boar")
	for view in VIEWS:
		var window: Vector2i = view["design"] * int(view.get("scale", 2))
		_game.settings["orientation"] = view["orientation"]
		_game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(window)
		root.size = window
		await _frames(4)
		_game.open_collection("l05_owl", "menu")
		if not await _wait_for("CollectionGrid"):
			print("COLLECTION FAIL ", view["tag"])
			continue
		await _frames(40)
		await _shot("collection_%s" % view["tag"])
		var slot := current_scene.find_child("Slot_l01_cat", true, false) as BaseButton
		if slot != null:
			slot.pressed.emit()
			await _frames(20)
			await _shot("collection_detail_%s" % view["tag"])
		if view["tag"] == "landscape_1280x720":
			# all 15 earned: checks the hero centring / scale and the three background themes at a glance
			var every := ProgressManager.new()
			for level in range(1, 16):
				every.record_victory(str(level), 3, [])
				every.grant_hero_card(str(level), 3, LevelLoader.hero_card_for_level(str(level)))
				every.mark_seen(str(LevelLoader.hero_card_for_level(str(level))["id"]))
			_game.progress = every
			_game.open_collection("", "menu")
			if await _wait_for("CollectionGrid"):
				await _frames(40)
				await _shot("collection_all_%s" % view["tag"])
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	_game.save_path = saved_path
	_game.progress = saved_progress
	print("CAPTURE COLLECTION UI DONE")
	quit(0)

func _wait_for(child_name: String) -> bool:
	for i in 900:
		await process_frame
		if current_scene != null and current_scene.find_child(child_name, true, false) != null:
			return true
	return false

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _shot(shot_name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s%s.png" % [_out, _prefix, shot_name])
	print("SHOT %s%s %dx%d" % [_prefix, shot_name, image.get_width(), image.get_height()])
