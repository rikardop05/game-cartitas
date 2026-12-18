extends SceneTree

## Real-window captures of the new ambient scenes: Levels 16, 21 and 26 and the Memory table, in
## landscape 1920x1080 and portrait 1080x1920, a short sequence per scene so the motion reads, plus
## a contact sheet. No oversample override: the window's own scale is used.
## Usage: godot --path . --script tests/capture_ambient_blocks.gd -- <out_dir> [only_scenario]

const FRAMES := 6
const STEP_SEC := 0.5
const WARMUP_SEC := 2.5
const SHEET_COLS := 3
# Only this frame is saved 1:1 to disk; the contact sheet still holds all of them.
const KEEP_FRAME := 2
const VIEWS := [
	{"tag": "landscape_1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080), "cell_div": 4},
	{"tag": "portrait_1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920), "cell_div": 3},
]
# level ids plus the Memory table
const SCENARIOS := ["16", "21", "26", "memory"]
const SAVE := "user://capture_ambient_blocks_save.json"

var _game: Node
var _out := ""

func _init() -> void:
	call_deferred("_run")

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "res://docs/qa/ambient-16-30"
	_out = ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	var only: String = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(_out)
	_clear_old_frames()
	_game = root.get_node("Game")
	_game.save_path = SAVE
	_game.progress = ProgressManager.new()
	LevelLoader.deterministic = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	_park_mouse()
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		_game.sync_content_scale()
		await _wait(0.4)
		for scenario in SCENARIOS:
			if not only.is_empty() and scenario != only:
				continue
			if scenario == "memory":
				await _capture_memory(view)
			else:
				await _capture_level(scenario, view)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE AMBIENT BLOCKS DONE ", _out)
	quit(0)

func _capture_level(level_id: String, view: Dictionary) -> void:
	_game.current_level_id = level_id
	_game.endless_run = null
	var scene := (load("res://scenes/level.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _wait(WARMUP_SEC)
	await _capture_seq("level%s" % level_id, scene, view)
	scene.queue_free()
	await process_frame

func _capture_memory(view: Dictionary) -> void:
	_game.open_memory()
	var scene: Node = null
	for _i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "MemoryScreen":
			scene = current_scene
			break
	if scene == null:
		printerr("MEMORY SCENE MISSING")
		return
	await _wait(WARMUP_SEC)
	await _capture_seq("memory", scene, view)

func _capture_seq(name: String, scene: Node, view: Dictionary) -> void:
	_park_mouse()
	var layer := scene.find_child("AmbientLayer", true, false) as AmbientLayer
	if layer != null:
		if layer.profile.has_gusts():
			layer.director.call("_start_gust")
		if layer.profile.lightning:
			layer.set("_lightning_wait", 0.0)
	print("SEQ %s %s profile=%s frozen=%s focus=%s" % [
		name, view["tag"], layer.profile.id if layer != null else "none",
		str(layer.is_frozen()) if layer != null else "-", str(DisplayServer.window_is_focused())])
	var shots: Array[Image] = []
	for i in FRAMES:
		await _keep_focus(scene)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if i == KEEP_FRAME:
			image.save_png("%s/seq_%s_%s_%02d.png" % [_out, name, view["tag"], i])
		shots.append(image)
		await _wait(STEP_SEC)
	var window: Vector2i = view["window"]
	var cell := Vector2i(window.x / int(view["cell_div"]), window.y / int(view["cell_div"]))
	var rows := ceili(float(FRAMES) / SHEET_COLS)
	var sheet := Image.create(cell.x * SHEET_COLS, cell.y * rows, false, Image.FORMAT_RGBA8)
	for i in shots.size():
		var small := shots[i].duplicate() as Image
		small.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell),
			Vector2i((i % SHEET_COLS) * cell.x, (i / SHEET_COLS) * cell.y))
	sheet.save_png("%s/sheet_%s_%s.png" % [_out, name, view["tag"]])

# The deliverable is the sheets plus one 1:1 frame per scenario: drop frames of earlier runs.
func _clear_old_frames() -> void:
	var dir := DirAccess.open(_out)
	if dir == null:
		return
	for file in dir.get_files():
		if file.begins_with("seq_") and file.ends_with(".png"):
			dir.remove(file)

# Park the cursor on an empty corner (and tell the engine where it is) so no button stays
# hovered and no tooltip shows up in the captures.
func _park_mouse() -> void:
	var target := Vector2(4.0, root.size.y - 4.0)
	Input.warp_mouse(target)
	var motion := InputEventMouseMotion.new()
	motion.position = target
	motion.global_position = target
	Input.parse_input_event(motion)

# Losing the window focus pauses a Level (and freezes the ambient layer): bring it back to the
# front and close a pause that opened in the meantime, so every captured frame is live.
func _keep_focus(scene: Node) -> void:
	if not DisplayServer.window_is_focused():
		DisplayServer.window_move_to_foreground()
		var end := Time.get_ticks_msec() + 3000
		while not DisplayServer.window_is_focused() and Time.get_ticks_msec() < end:
			await process_frame
	if scene.has_method("_close_pause") and scene.get("_pause_open") == true:
		scene.call("_close_pause")
		await process_frame
