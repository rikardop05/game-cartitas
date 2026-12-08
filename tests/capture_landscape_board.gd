extends SceneTree

## Windowed (GPU) captures of the landscape Board in 640x360 (16:9) and 740x360 (~20:9 phone).
## Usage: godot --path . --script tests/capture_landscape_board.gd -- <out_dir_absolute> [levels "1,5,10,15"] [file prefix]
## Keep a short timeout when running it: a stuck generation freezes the window.

const SAVE := "user://capture_landscape_board_save.json"
const VIEWS := [
	{"tag": "landscape_640x360", "design": Vector2i(640, 360), "scale": 2},
	{"tag": "landscape_740x360", "design": Vector2i(740, 360), "scale": 2},
	{"tag": "landscape_640x480", "design": Vector2i(640, 480), "scale": 2},
]

var _levels: Array = ["1", "5", "10", "15"]
var _prefix := ""
var _out := ""
var _game: Node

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
	print("BOARD ", scene.get("_level_id"), " envelope=", scene.get("last_envelope"), " hole=", controller.generation_metrics.get("largest_hole"), " lone=", controller.generation_metrics.get("isolated_cards"), " card_px=", controller.generation_metrics.get("envelope_card_px"))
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
	_out = args[0] if args.size() > 0 else "E:/tmp_audit/landscape"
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
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	for view in VIEWS:
		var window: Vector2i = view["design"] * int(view["scale"])
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(window)
		root.size = window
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
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE LANDSCAPE BOARD DONE")
	quit(0)
