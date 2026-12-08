extends SceneTree

## Windowed (GPU) before/after captures of the Board layout: L1, L8, L15 in portrait 16:9,
## portrait 20:9 and landscape, plus the portrait Reserve drawer open.
## Usage: godot --path . --script tests/capture_portrait_board.gd -- <out_dir_absolute> [levels "1,2,3,4"] [file prefix]

const SAVE := "user://capture_portrait_board_save.json"
const VIEWS := [
	{"tag": "portrait169", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "portrait209", "orientation": "portrait", "window": Vector2i(540, 1200)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(1280, 720)},
]
var _levels: Array = ["1", "8", "15"]
var _prefix := ""

var _game: Node
var _out := ""

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

# Captures show a Level in play: no hover tooltips (the Support Deck buttons carry one) and two cards
# of different types already in the Clearing Zone.
func _prepare(scene: Node) -> void:
	for node in scene.find_children("*", "Control", true, false):
		(node as Control).tooltip_text = ""
	var controller = scene.get("controller")
	var played_types := {}
	for card in controller.board.cards:
		if played_types.size() >= 2:
			break
		if played_types.has(card.type) or controller.board.is_blocked(card):
			continue
		# Through the screen's own tap handler so the Clearing Zone UI shows the card.
		scene.call("_on_card", card.id)
		played_types[card.type] = true
		await _frames(30)
	await _frames(45)

func _shot(shot_name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s%s.png" % [_out, _prefix, shot_name])
	print("SHOT %s %dx%d" % [shot_name, image.get_width(), image.get_height()])

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(60)
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_audit/portrait"
	if args.size() > 1 and args[1] != "":
		_levels = Array(args[1].split(","))
	if args.size() > 2:
		_prefix = args[2]
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	_game.progress = ProgressManager.new()
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
		_game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		for lv in _levels:
			_game.endless_run = null
			_game.current_level_id = lv
			change_scene_to_file("res://scenes/level.tscn")
			var scene = await _wait_level()
			if scene == null:
				print("LEVEL FAIL ", lv, " ", view["tag"])
				continue
			await _shot("L%s_%s_full" % [lv, view["tag"]])  # the whole pile, before any card goes to the Clearing Zone
			await _prepare(scene)
			await _shot("L%s_%s" % [lv, view["tag"]])
			if lv == "8" and scene.has_method("_set_reserve_open") and view["orientation"] == "portrait":
				scene.call("_set_reserve_open", true, false)
				await _frames(4)
				await _shot("L%s_%s_reserve_open" % [lv, view["tag"]])
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE PORTRAIT BOARD DONE")
	quit(0)
