extends SceneTree

## Time sequence of the ambient weather: 12 frames, one every 0.4 s, plus a contact sheet.
## Usage (windowed, <= 30 s):
##   godot --path . --script tests/capture_ambient_seq.gd -- <out_dir> <level1_landscape|menu_forest_portrait>

const FRAMES := 12
const STEP_SEC := 0.4
const WARMUP_SEC := 2.5
const SHEET_COLS := 4
const FOREST := "res://assets/ui/menu_backgrounds/menu_bg_forest.png"

func _init() -> void:
	call_deferred("_run")

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/ambient"
	var scenario: String = args[1] if args.size() > 1 else "level1_landscape"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.save_path = "user://capture_ambient_save.json"
	game.progress = ProgressManager.new()
	LevelLoader.deterministic = true
	var portrait := scenario.ends_with("portrait")
	var window := Vector2i(450, 800) if portrait else Vector2i(1280, 720)
	game.settings["orientation"] = "portrait" if portrait else "landscape"
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(window)
	root.size = window
	game.sync_content_scale()
	await _wait(0.3)
	var scene: Node
	if scenario.begins_with("menu"):
		(load("res://scripts/ui/main_menu.gd") as GDScript).set("_session_menu_background", FOREST)
		scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	else:
		game.current_level_id = scenario.get_slice("_", 0).trim_prefix("level")
		game.endless_run = null
		scene = (load("res://scenes/level.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _wait(WARMUP_SEC)
	var gust_layer := scene.find_child("AmbientLayer", true, false) as AmbientLayer
	if gust_layer != null and gust_layer.profile.has_gusts():
		gust_layer.director.call("_start_gust")
	var shots: Array[Image] = []
	for i in FRAMES:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("%s/seq_%s_%02d.png" % [out, scenario, i])
		var layer := scene.find_child("AmbientLayer", true, false) as AmbientLayer
		if layer != null:
			print("SEQ ", i, " frozen=", layer.is_frozen(), " focus=", DisplayServer.window_is_focused())
		shots.append(image)
		await _wait(STEP_SEC)
	var cell := Vector2i(window.x / 2, window.y / 2) if portrait else Vector2i(window.x / 3, window.y / 3)
	var rows := ceili(float(FRAMES) / SHEET_COLS)
	var sheet := Image.create(cell.x * SHEET_COLS, cell.y * rows, false, Image.FORMAT_RGBA8)
	for i in shots.size():
		var small := shots[i].duplicate() as Image
		small.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i((i % SHEET_COLS) * cell.x, (i / SHEET_COLS) * cell.y))
	sheet.save_png("%s/seq_%s_sheet.png" % [out, scenario])
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_ambient_save.json"))
	quit(0)
