extends SceneTree

## Windowed (GPU) audit of the hero of every campaign Level (1-15, all 14 heroes) in both
## orientations: landscape 640x360 and 740x360, portrait 360x640 and 360x800 (x2), each in the 4
## moods (Idle / Sequence / Bad_Choice / Defeat). For each shot it measures the hero's VISIBLE box
## (expression alpha bounds mapped to the screen) against the viewport edge and every interactive
## target of the layout (Board window, decks, zone, buttons), and writes:
##   <out>/<prefix>_<view>.png   sheet: one row per Level, one column per mood (crop around the hero)
##   <out>/<prefix>_metrics.json visible box, head top, overlaps and off-screen px per shot
## Usage: godot --path . --script tests/capture_level_heroes.gd -- <out_dir_absolute> <prefix> [levels csv]
## Keep a short timeout per run.

const SAVE := "user://capture_level_heroes_save.json"
const VIEWS := [
	{"tag": "landscape_640x360", "design": Vector2i(640, 360), "orientation": "landscape"},
	{"tag": "landscape_740x360", "design": Vector2i(740, 360), "orientation": "landscape"},
	{"tag": "portrait_360x640", "design": Vector2i(360, 640), "orientation": "portrait"},
	{"tag": "portrait_360x800", "design": Vector2i(360, 800), "orientation": "portrait"},
]
const MOODS := ["idle", "sequence", "bad_choice", "defeat"]
const CELL_H := 200

var _game: Node
var _metrics := []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(30)
			return current_scene
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/level_heroes"
	var prefix: String = args[1] if args.size() > 1 else "heroes"
	var levels: Array = []
	if args.size() > 2:
		for part in str(args[2]).split(","):
			levels.append(int(part))
	else:
		for level in range(1, 16):
			levels.append(level)
	DirAccess.make_dir_recursive_absolute(out)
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
		var design: Vector2i = view["design"]
		var window: Vector2i = design * 2
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(window)
		root.size = window
		await _frames(4)
		var rows := []
		for level in levels:
			_game.endless_run = null
			_game.current_level_id = str(level)
			change_scene_to_file("res://scenes/level.tscn")
			var scene = await _wait_level()
			if scene == null or scene.get("mascot") == null:
				print("LEVEL FAIL ", view["tag"], " ", level)
				continue
			var mascot: Control = scene.mascot
			mascot.idle_tips = false
			mascot.hide_bubble(true)
			var cells := []
			for mood in MOODS.size():
				mascot.set_mood(mood, 0.0)
				mascot.hide_bubble(true)
				await _frames(6)
				await RenderingServer.frame_post_draw
				var shot := root.get_texture().get_image()
				if mood == 0:
					shot.save_png("%s/%s_%s_L%02d_full.png" % [out, prefix, view["tag"], level])
				var k := float(shot.get_height()) / root.get_visible_rect().size.y
				var visible := _visible_rect(mascot)
				var record := _measure(scene, mascot, visible, view, level, MOODS[mood])
				_metrics.append(record)
				var area := visible.grow(18.0)
				var crop := Rect2i(Rect2(area.position * k, area.size * k)).intersection(Rect2i(Vector2i.ZERO, shot.get_size()))
				var cell := shot.get_region(crop)
				# Mark the visible box (green) so the sheet shows what was measured.
				_outline(cell, Rect2((visible.position - area.position) * k - Vector2(crop.position) + area.position * k, visible.size * k), Color(0.2, 1.0, 0.3))
				cells.append(cell)
			rows.append(cells)
		_save_sheet(rows, "%s/%s_%s.png" % [out, prefix, view["tag"]])
	var file := FileAccess.open("%s/%s_metrics.json" % [out, prefix], FileAccess.WRITE)
	file.store_string(JSON.stringify(_metrics, " "))
	file.close()
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings["orientation"] = saved_orientation
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE LEVEL HEROES DONE")
	quit(0)

# The hero's visible box on screen (design px): the expression's alpha bounds as Mascot draws them,
# or the bunny rig / base portrait box when no expression frame is shown.
func _visible_rect(mascot: Control) -> Rect2:
	var origin: Vector2 = mascot.get_global_rect().position
	var texture: Texture2D = mascot.get("_expression_texture")
	if mascot.get("_rig_active"):
		var rig_box: Rect2 = mascot.call("_rig_bounds")
		var rig: Node2D = mascot.get("_rig")
		if rig != null and rig_box.size.y > 0.0:
			var s: Vector2 = rig.scale
			return Rect2(origin + rig.position + rig_box.position * s, rig_box.size * s)
	if texture != null:
		var drawn: Rect2 = mascot.call("_expression_rect", texture)
		var bounds: Rect2i = mascot.get("_expression_bounds")
		if bounds.size.y > 0:
			var k := drawn.size.y / float(texture.get_height())
			return Rect2(origin + drawn.position + Vector2(bounds.position) * k, Vector2(bounds.size) * k)
		return Rect2(origin + drawn.position, drawn.size)
	var rect: Rect2 = mascot.call("_sprite_rect")
	return Rect2(origin + rect.position, rect.size)

func _measure(scene: Node, mascot: Control, visible: Rect2, view: Dictionary, level: int, mood: String) -> Dictionary:
	var layout: Dictionary = scene.get("_layout")
	var screen: Rect2 = scene.get_global_rect()
	var overlaps := {}
	var rects: Dictionary = layout.get("rects", {})
	for name in rects.keys():
		var r: Rect2 = rects[name]
		if name in ["mascot_area", "instruction_area", "hero"] or r.size.x <= 0.0:
			continue
		var g := Rect2(r.position + screen.position, r.size)
		var hit := g.intersection(visible)
		if hit.size.x > 0.5 and hit.size.y > 0.5:
			overlaps[name] = [snappedf(hit.size.x, 0.1), snappedf(hit.size.y, 0.1)]
	return {
		"view": view["tag"], "level": level, "hero": str(mascot.character), "mood": mood,
		"visible": [snappedf(visible.position.x, 0.1), snappedf(visible.position.y, 0.1), snappedf(visible.size.x, 0.1), snappedf(visible.size.y, 0.1)],
		"box": [snappedf(mascot.global_position.x, 0.1), snappedf(mascot.global_position.y, 0.1), snappedf(mascot.size.x, 0.1), snappedf(mascot.size.y, 0.1)],
		"head_top": snappedf(visible.position.y - screen.position.y, 0.1),
		"foot": snappedf(visible.end.y - screen.position.y, 0.1),
		"off_left": snappedf(maxf(0.0, screen.position.x - visible.position.x), 0.1),
		"off_right": snappedf(maxf(0.0, visible.end.x - screen.end.x), 0.1),
		"off_top": snappedf(maxf(0.0, screen.position.y - visible.position.y), 0.1),
		"off_bottom": snappedf(maxf(0.0, visible.end.y - screen.end.y), 0.1),
		"viewport": [screen.size.x, screen.size.y],
		"overlaps": overlaps,
	}

func _outline(image: Image, rect: Rect2, color: Color) -> void:
	var r := Rect2i(rect).intersection(Rect2i(Vector2i.ZERO, image.get_size() - Vector2i.ONE))
	if r.size.x <= 0 or r.size.y <= 0:
		return
	for x in range(r.position.x, r.end.x):
		image.set_pixel(x, r.position.y, color)
		image.set_pixel(x, r.end.y - 1, color)
	for y in range(r.position.y, r.end.y):
		image.set_pixel(r.position.x, y, color)
		image.set_pixel(r.end.x - 1, y, color)

func _save_sheet(rows: Array, path: String) -> void:
	if rows.is_empty():
		return
	var cell_w := 0
	var scaled := []
	for cells in rows:
		var line := []
		for cell in cells:
			var img: Image = cell
			var s := float(CELL_H) / float(maxi(1, img.get_height()))
			img.resize(maxi(1, int(img.get_width() * s)), CELL_H, Image.INTERPOLATE_BILINEAR)
			cell_w = maxi(cell_w, img.get_width())
			line.append(img)
		scaled.append(line)
	var sheet := Image.create(cell_w * MOODS.size() + 4 * (MOODS.size() + 1), (CELL_H + 4) * scaled.size() + 4, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.12, 0.12, 0.14))
	for r in scaled.size():
		for c in scaled[r].size():
			var img: Image = scaled[r][c]
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(4 + c * (cell_w + 4), 4 + r * (CELL_H + 4)))
	sheet.save_png(path)
