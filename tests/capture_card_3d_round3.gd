extends SceneTree

## Round 3 captures (docs/qa/card-3d/round3): the real board at rest, a hover at maximum tilt,
## the Clearing Zone with foil together with board cards without it, and the Memory screen, in
## landscape 1920x1080 and portrait 1080x1920, each card cropped 3x next to its flattened art.
##   godot --path . --script res://tests/capture_card_3d_round3.gd [out_dir] [level]

const SAVE := "user://capture_card_3d_round3_save.json"
const VIEWS := [
	{"tag": "1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
]
const OUT := "res://docs/qa/card-3d/round3"
const CROP_SCALE := 3.0
const ZONE_PICKS := 3
const SHEET_GAP := 12

var _game: Node
var _out := ""
var _view_tag := ""
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(OUT)
	var level := args[1] if args.size() > 1 else "8"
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
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		_game.sync_content_scale()
		await _frames(4)
		_view_tag = str(view["tag"])
		print("VIEW %s real=%s oversample=%.1f" % [_view_tag, str(root.size), UiHelpers.ui_oversample()])
		await _capture_level(level)
		await _capture_memory()
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings["orientation"] = saved_orientation
	_game.apply_orientation()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE ROUND3 OK dir=%s" % _out)
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE ROUND3 FAIL: " + failure)
	quit(1)

func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s_%s.png" % [_out, name, _view_tag]
	image.save_png(path)
	print("SHOT %s" % path)
	return image

# Rect of a Control in the screenshot's pixels (the canvas stretch transform included).
func _physical_rect(control: Control) -> Rect2:
	var xform := control.get_global_transform_with_canvas()
	return xform * Rect2(Vector2.ZERO, control.size)

# 3x crop of a card next to its flattened art, saved as one sheet.
func _card_sheet(name: String, shot: Image, art: Control) -> void:
	if art == null or not is_instance_valid(art):
		return
	var rect := _physical_rect(art).intersection(Rect2(Vector2.ZERO, Vector2(shot.get_size())))
	if rect.size.x < 8.0 or rect.size.y < 8.0:
		_failures.append("%s: card rect too small (%s)" % [_view_tag, str(rect)])
		return
	var crop := shot.get_region(Rect2i(rect))
	crop.convert(Image.FORMAT_RGBA8)
	var w := int(rect.size.x * CROP_SCALE)
	var h := int(rect.size.y * CROP_SCALE)
	crop.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var face := str(art.get_meta("face_kind", "back"))
	var sheet := Image.create_empty(w * 2 + SHEET_GAP, h, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.10, 0.11, 0.15))
	var flat_tex := UiHelpers.hires_texture("res://assets/cards/card_%s.png" % face)
	if flat_tex != null:
		var flat := flat_tex.get_image()
		if flat.is_compressed():
			flat.decompress()
		flat.convert(Image.FORMAT_RGBA8)
		flat.resize(w, h, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(flat, Rect2i(0, 0, w, h), Vector2i(0, 0))
	sheet.blit_rect(crop, Rect2i(0, 0, w, h), Vector2i(w + SHEET_GAP, 0))
	var path := "%s/%s_%s.png" % [_out, name, _view_tag]
	sheet.save_png(path)
	print("SHEET %s (%s flat | 3x crop)" % [path, face])

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			for j in 600:
				await process_frame
				if current_scene.find_child("IntroOverlay", true, false) == null \
						and not current_scene.call("is_dealing") and j > 30:
					break
			return current_scene
	return null

func _art(face: Control) -> TextureRect:
	for child in face.get_children():
		if child is TextureRect:
			return child
	return null

# A free (depth 0) board card: the only ones that accept hover.
func _free_card(scene) -> Button:
	var depths: Dictionary = scene.call("_blocked_depths")
	for id in scene._board_nodes.keys():
		var btn := scene._board_nodes[id] as Button
		if btn != null and is_instance_valid(btn) and int(depths.get(id, 0)) == 0:
			return btn
	return null

# A live view must never show the background or lower cards through the window: every pixel
# enclosed by the card's silhouette is opaque. Transparent pixels reachable from the image
# border are just outside the card, so a flood fill separates them from real holes.
func _leak_check(label: String, view) -> void:
	if view == null or view.viewport == null:
		return
	await RenderingServer.frame_post_draw
	var image: Image = view.viewport.get_texture().get_image()
	var w := image.get_width()
	var h := image.get_height()
	var reachable := {}
	var queue: Array[Vector2i] = []
	for x in w:
		for y in [0, h - 1]:
			var p := Vector2i(x, y)
			if image.get_pixel(p.x, p.y).a < 0.99 and not reachable.has(p):
				reachable[p] = true
				queue.append(p)
	for y in h:
		for x in [0, w - 1]:
			var p := Vector2i(x, y)
			if image.get_pixel(p.x, p.y).a < 0.99 and not reachable.has(p):
				reachable[p] = true
				queue.append(p)
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or reachable.has(q):
				continue
			if image.get_pixel(q.x, q.y).a >= 0.99:
				continue
			reachable[q] = true
			queue.append(q)
	var holes := 0
	for y in h:
		for x in w:
			if image.get_pixel(x, y).a < 0.99 and not reachable.has(Vector2i(x, y)):
				holes += 1
	print("LEAK %s: %d enclosed transparent px inside the live card" % [label, holes])
	if holes > 0:
		_failures.append("%s: %s leaks %d transparent px" % [_view_tag, label, holes])

func _capture_level(level: String) -> void:
	_game.endless_run = null
	_game.current_level_id = level
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level()
	if scene == null:
		_failures.append("%s: level %s did not load" % [_view_tag, level])
		return
	await _wait(1.0)
	# 1) Board at rest: the real board with every card in its idle pose.
	var shot: Image = await _shot("board_rest")
	var btn: Button = _free_card(scene)
	if btn == null:
		_failures.append("%s: no free board card" % _view_tag)
		scene.queue_free()
		return
	var art := _art(btn.get_child(0) as Control)
	_card_sheet("board_rest_card", shot, art)
	# 2) Hover at maximum tilt (top-right corner of the card).
	var area := Rect2(Vector2.ZERO, (btn.get_child(0) as Control).size)
	if btn.has_meta("face_rect"):
		area = btn.get_meta("face_rect")
	scene.call("_juice_follow", btn, area.position + area.size * Vector2(0.94, 0.06))
	await _wait(0.4)
	shot = await _shot("hover_tilt")
	var hovered_art := _art(btn.get_child(0) as Control)
	_card_sheet("hover_tilt_card", shot, hovered_art)
	var hover_view = scene._live_views.get(hovered_art.get_instance_id(), {}).get("view") if hovered_art != null else null
	if hover_view != null:
		print("HOVER fx %s" % str(hover_view.fx_state()))
		await _leak_check("hover", hover_view)
	scene.call("_juice_release", btn)
	await _wait(0.4)
	# 3) Clearing Zone foil, then a board card hovered right after (same pooled views).
	var controller = scene.controller
	var picked := 0
	var guard := 0
	var seen: Dictionary = {}
	while picked < ZONE_PICKS and guard < 60:
		guard += 1
		var acted := false
		for action in controller.get_legal_actions():
			if action["action"] != "select_card":
				continue
			var card = controller.board.get_card(str(action["card_id"]))
			if card == null or seen.has(card.type):
				continue
			seen[card.type] = true
			controller.select_card(str(action["card_id"]))
			picked += 1
			acted = true
			break
		if not acted:
			break
	await _wait(1.2)
	shot = await _shot("zone_foil")
	var zone_art: Control = null
	var zone_view = null
	# The zone cards' visuals live around the zone bar, not inside zone_container.
	var zone_rect: Rect2 = scene.zone_container.get_global_rect().grow(240.0)
	for node in scene.find_children("*", "TextureRect", true, false):
		var tr := node as TextureRect
		if tr.texture == null or str(tr.get_meta("face_kind", "")) == "":
			continue
		if not zone_rect.has_point(tr.get_global_rect().get_center()):
			continue
		zone_art = tr
		zone_view = scene._live_views.get(tr.get_instance_id(), {}).get("view")
		break
	if zone_art != null:
		print("ZONE art face=%s texture=%s material=%s live=%s" % [
			str(zone_art.get_meta("face_kind", "")), str(zone_art.texture), str(zone_art.material), str(zone_view != null)])
		if zone_view != null:
			print("ZONE fx %s" % str(zone_view.fx_state()))
		_card_sheet("zone_foil_card", shot, zone_art)
	else:
		print("ZONE note: no zone card art found for inspection")
		_failures.append("%s: no zone card art to inspect" % _view_tag)
	# Hover a board card while the zone keeps its foil: the pooled view must come out clean.
	var board_btn: Button = _free_card(scene)
	if board_btn != null:
		scene.call("_juice_follow", board_btn, area.position + area.size * Vector2(0.2, 0.2))
		await _wait(0.4)
		shot = await _shot("zone_and_board_hover")
		var board_art := _art(board_btn.get_child(0) as Control)
		_card_sheet("zone_and_board_hover_card", shot, board_art)
		var board_view = scene._live_views.get(board_art.get_instance_id(), {}).get("view") if board_art != null else null
		if board_view != null:
			print("BOARD HOVER fx %s" % str(board_view.fx_state()))
			if float(board_view.fx_state().get("holo", 0.0)) > 0.001:
				_failures.append("%s: foil leaked onto a board card (holo %.2f)" % [_view_tag, board_view.fx_state().holo])
		scene.call("_juice_release", board_btn)
		await _wait(0.3)
	scene.queue_free()
	await _frames(2)

func _capture_memory() -> void:
	_game.open_memory()
	var scene = null
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "MemoryScreen":
			scene = current_scene
			break
	if scene == null:
		_failures.append("%s: memory screen did not load" % _view_tag)
		return
	await _wait(0.8)
	var shot: Image = await _shot("memory")
	var cells: Array[Node] = scene.find_children("*", "TextureRect", true, false)
	for cell in cells:
		var rect := _physical_rect(cell as Control)
		if rect.size.x > 40.0 and rect.size.y > 40.0:
			_card_sheet("memory_card", shot, cell as Control)
			break
	scene.queue_free()
	await _frames(2)
