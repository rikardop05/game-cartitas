extends SceneTree

## Windowed (GPU) captures of the portrait HUD with cards in the Clearing Zone: 360x640 and 360x800.
## Usage: godot --path . --script tests/capture_portrait_hud.gd -- <out_dir_absolute> [levels "1,8,15"] [file prefix] [cards 6]
## Keep a short timeout when running it: a stuck generation freezes the window.

const SAVE := "user://capture_portrait_hud_save.json"
const VIEWS := [
	{"tag": "360x640", "design": Vector2i(360, 640), "scale": 2},
	{"tag": "360x740", "design": Vector2i(360, 740), "scale": 2},
	{"tag": "360x800", "design": Vector2i(360, 800), "scale": 2},
]

var _levels: Array = ["1", "8", "15"]
var _prefix := ""
var _out := ""
var _cards := 6
var _reserve_cards := 0  # arg 5: cards parked in the Reserve (opens the drawer for the shot)
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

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
	_out = args[0] if args.size() > 0 else "E:/tmp_audit/portrait_hud"
	if args.size() > 1 and args[1] != "":
		_levels = Array(args[1].split(","))
	if args.size() > 2:
		_prefix = args[2]
	if args.size() > 3:
		_cards = int(args[3])
	if args.size() > 4:
		_reserve_cards = int(args[4])
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	_game.progress = ProgressManager.new()
	_game.settings["orientation"] = "portrait"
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
			var controller = scene.controller
			var taken := 0
			for card in controller.board.cards:
				if taken >= _cards:
					break
				if card.location == Card.Location.BOARD and not card.is_removed():
					controller.zone.add(card)
					taken += 1
			var parked := 0
			for card in controller.board.cards:
				if parked >= _reserve_cards:
					break
				if card.location == Card.Location.BOARD and not card.is_removed():
					card.location = Card.Location.RESERVE
					controller.reserve.append(card)
					parked += 1
			scene.render()
			if _reserve_cards > 0:
				scene.call("_set_reserve_open", true)  # drawer open over the Clearing Zone
				await _frames(30)
			await _frames(6)
			await _shot("L%s_%s" % [lv, view["tag"]])
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE PORTRAIT HUD DONE")
	quit(0)
