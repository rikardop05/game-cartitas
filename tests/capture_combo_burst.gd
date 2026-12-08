extends SceneTree

## Windowed (GPU) captures of the match explosion over the Clearing Zone: three bursts side by
## side on the first three zone slots (like a real match), shot at three moments of the
## animation, in portrait (360x800 x2) and landscape (640x360 x2). Saves the full screen and a
## crop around the zone. Usage:
##   godot --path . --script tests/capture_combo_burst.gd -- <out_dir_absolute> <prefix> [level]
## Keep a short timeout when running it.

const SAVE := "user://capture_combo_burst_save.json"
const VIEWS := [
	{"tag": "portrait_360x800", "design": Vector2i(360, 800), "scale": 2, "orientation": "portrait"},
	{"tag": "landscape_640x360", "design": Vector2i(640, 360), "scale": 2, "orientation": "landscape"},
]
const MOMENTS := [0.06, 0.20, 0.42]

var _out := ""
var _prefix := ""
var _level := "8"
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(60)
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_audit/combo_burst"
	_prefix = args[1] if args.size() > 1 else ""
	_level = args[2] if args.size() > 2 else "8"
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_orientation = _game.settings.get("orientation", "portrait")
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	_game.progress = ProgressManager.new()
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
		_game.apply_orientation()
		var window: Vector2i = view["design"] * int(view["scale"])
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(window)
		root.size = window
		await _frames(4)
		_game.endless_run = null
		_game.current_level_id = _level
		change_scene_to_file("res://scenes/level.tscn")
		var scene = await _wait_level()
		if scene == null:
			print("LEVEL FAIL ", view["tag"])
			continue
		await create_timer(1.2).timeout
		var zone: Control = scene.zone_container
		var card: Vector2 = scene.call("_zone_card_size")
		var start: Vector2 = zone.get_global_rect().position
		var k := float(window.y) / root.get_visible_rect().size.y
		var crop_rect := Rect2i()
		for i in MOMENTS.size():
			_clear_fx(scene)
			await _frames(3)
			for slot in 3:
				var center := start + Vector2(card.x * (float(slot) + 0.5) + 4.0 * slot, card.y * 0.5)
				scene.call("_play_match_burst", center, card.x)
			await create_timer(float(MOMENTS[i])).timeout
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			var area := Rect2(start - card * 1.2, Vector2(card.x * 3.0 + 8.0, card.y) + card * 2.4)
			crop_rect = Rect2i(Rect2(area.position * k, area.size * k)).intersection(Rect2i(Vector2i.ZERO, shot.get_size()))
			shot.get_region(crop_rect).save_png("%s/%s%s_t%d.png" % [_out, _prefix, view["tag"], i + 1])
			if i == 1:
				shot.save_png("%s/%s%s_full.png" % [_out, _prefix, view["tag"]])
			print("SHOT %s t=%.2fs crop=%s card=%s" % [view["tag"], MOMENTS[i], crop_rect, card])
		_clear_fx(scene)
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings["orientation"] = saved_orientation
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE COMBO BURST DONE")
	quit(0)

func _clear_fx(scene: Node) -> void:
	var fx_layer := scene.find_child("FxLayer", true, false) as Control
	if fx_layer != null:
		for child in fx_layer.get_children():
			child.queue_free()
