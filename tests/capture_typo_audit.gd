extends SceneTree

## Before/after typography audit of new map, HUD and Memory art.
## Windowed GPU run only. Usage: godot --path . --script res://tests/capture_typo_audit.gd -- <out_dir> <before|after>

const Typography := preload("res://scripts/ui/ui_typography.gd")
const LocksOrdersLevel := preload("res://tests/locks_orders_level.gd")
const GustInvasionLevel := preload("res://tests/gust_invasion_level.gd")
const TABLE_PANEL_SIZE := Vector2(497.0, 1024.0)
const TABLE_PANEL_FRAME := Rect2(0.177, 0.122, 0.179, 0.058)
const TABLE_PANEL_LOCKED_SIZE := Vector2(508.0, 1024.0)
const TABLE_PANEL_LOCKED_FRAME := Rect2(0.171, 0.053, 0.183, 0.063)
const TITLE_PLATE_SIZE := Vector2(1024.0, 329.0)
const TITLE_PLATE_FRAME := Rect2(0.177, 0.328, 0.187, 0.295)
const HUD_STAT_PLATE_SIZE := Vector2(1024.0, 246.0)
const HUD_STAT_PLATE_FRAME := Rect2(0.06, 0.203, 0.06, 0.203)
const LEVEL_BADGE_SIZE := Vector2(384.0, 374.0)
const LEVEL_BADGE_FRAME := Rect2(0.172, 0.126, 0.167, 0.118)
const SAVE := "user://capture_typo_audit_save.json"
const VIEWS := [
	{"tag": "portrait_1080x2220", "orientation": "portrait", "window": Vector2i(1080, 2220), "design": Vector2i(360, 640)},
	{"tag": "landscape_2220x1080", "orientation": "landscape", "window": Vector2i(2220, 1080), "design": Vector2i(640, 360)},
	{"tag": "narrow_720x1600", "orientation": "portrait", "window": Vector2i(720, 1600), "design": Vector2i(360, 640)},
]

var _game: Node
var _out := ""
var _mode := "before"
var _view: Dictionary
var _locale := "pt"
var _report_lines: Array[String] = []
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _wait_until(predicate: Callable, limit: int = 1800) -> bool:
	for _i in limit:
		if predicate.call():
			return true
		await process_frame
	return false

func _set_view(view: Dictionary) -> void:
	_view = view
	_game.settings["orientation"] = view["orientation"]
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(view["window"])
	root.size = view["window"]
	root.content_scale_size = view["design"]
	_game.sync_content_scale()
	await _frames(8)

func _file(tag: String) -> String:
	return "%s/%s_%s_%s_%s.png" % [_out, _mode, _locale, str(_view["tag"]), tag]

func _physical_rect(control: Control, local_rect: Rect2) -> Rect2i:
	var transform := root.get_final_transform() * control.get_global_transform_with_canvas()
	var points := [
		transform * local_rect.position,
		transform * Vector2(local_rect.end.x, local_rect.position.y),
		transform * local_rect.end,
		transform * Vector2(local_rect.position.x, local_rect.end.y),
	]
	var left := INF
	var top := INF
	var right := -INF
	var bottom := -INF
	for point: Vector2 in points:
		left = minf(left, point.x)
		top = minf(top, point.y)
		right = maxf(right, point.x)
		bottom = maxf(bottom, point.y)
	return Rect2i(floori(left), floori(top), maxi(1, ceili(right) - floori(left)), maxi(1, ceili(bottom) - floori(top)))

func _shot(scene_tag: String) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _file(scene_tag)
	var error := image.save_png(path)
	if error != OK:
		_failures.append("%s: could not save %s (err %d)" % [str(_view["tag"]), path, error])
	else:
		print("TYPO_AUDIT_SHOT ", path, " ", image.get_size())
	return image

func _crop(image: Image, control: Control, scene_tag: String, crop_tag: String, local_rect: Rect2 = Rect2()) -> void:
	if control == null or not is_instance_valid(control):
		return
	var area := local_rect if local_rect.has_area() else Rect2(Vector2.ZERO, control.size)
	var crop_rect := _physical_rect(control, area).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if not crop_rect.has_area():
		_failures.append("%s: empty crop %s" % [str(_view["tag"]), crop_tag])
		return
	var path := _file(scene_tag + "_crop_" + crop_tag)
	var error := image.get_region(crop_rect).save_png(path)
	if error != OK:
		_failures.append("%s: could not save crop %s (err %d)" % [str(_view["tag"]), crop_tag, error])

func _rect_in_parent(parent: Control, child: Control, rect: Rect2) -> Rect2:
	var to_parent := parent.get_global_transform_with_canvas().affine_inverse() * child.get_global_transform_with_canvas()
	var points := [to_parent * rect.position, to_parent * Vector2(rect.end.x, rect.position.y),
		to_parent * rect.end, to_parent * Vector2(rect.position.x, rect.end.y)]
	var left := INF
	var top := INF
	var right := -INF
	var bottom := -INF
	for point: Vector2 in points:
		left = minf(left, point.x)
		top = minf(top, point.y)
		right = maxf(right, point.x)
		bottom = maxf(bottom, point.y)
	return Rect2(left, top, maxf(0.0, right - left), maxf(0.0, bottom - top))

func _text_rect_in_parent(parent: Control, text_control: Control) -> Rect2:
	var ink := Typography.visual_text_rect(text_control)
	return _rect_in_parent(parent, text_control, ink)

func _record_text(screen: String, orientation: String, resolution: String, locale: String,
		art: String, parent: Control, text_control: Control, inner: Rect2, proposal: String = "") -> void:
	if parent == null or text_control == null or not inner.has_area():
		return
	var text_rect := _text_rect_in_parent(parent, text_control)
	var left := text_rect.position.x - inner.position.x
	var right := inner.end.x - text_rect.end.x
	var top := text_rect.position.y - inner.position.y
	var bottom := inner.end.y - text_rect.end.y
	var l_pct := 100.0 * left / maxf(inner.size.x, 0.01)
	var r_pct := 100.0 * right / maxf(inner.size.x, 0.01)
	var t_pct := 100.0 * top / maxf(inner.size.y, 0.01)
	var b_pct := 100.0 * bottom / maxf(inner.size.y, 0.01)
	var allocation_local := Rect2(Vector2.ZERO, text_control.size)
	if text_control is Button and text_control.has_meta("typography_safe_insets_fraction"):
		allocation_local = Typography.text_safe_rect(text_control)
	var allocated := _rect_in_parent(parent, text_control, allocation_local)
	var center_delta := text_rect.get_center() - allocated.get_center()
	var ok := left >= 2.0 and right >= 2.0 and top >= 2.0 and bottom >= 2.0 \
		and absf(center_delta.x) <= 2.0 and absf(center_delta.y) <= 2.0
	var text := ""
	if text_control is Label:
		text = (text_control as Label).text
	elif text_control is Button:
		text = (text_control as Button).text
	var status := "PASS" if ok else "FAIL"
	var correction := proposal if not ok else "—"
	_report_lines.append("| %s | %s | %s | %s | %s | %s | %s | L %.1f%% / R %.1f%% / T %.1f%% / B %.1f%% | dx %.1f / dy %.1f | %s | %s |" % [
		screen, orientation, resolution, locale, text.replace("|", "\\|"), art,
		str(inner).replace("|", "\\|") + " → " + str(text_rect).replace("|", "\\|"),
		l_pct, r_pct, t_pct, b_pct, center_delta.x, center_delta.y, status, correction,
	])
	print("TYPO_AUDIT_METRIC ", screen, " / ", orientation, " / ", locale, " / ", text,
		" inner=", inner, " text=", text_rect, " margins=", Vector4(left, right, top, bottom), " ", status)

func _capture_map() -> void:
	_game.progress = ProgressManager.new()
	_game.progress.record_memory_result(1, 1200, 5, 42.0)
	_game.progress.record_memory_result(2, 1500, 6, 55.0)
	change_scene_to_file("res://scenes/level_select.tscn")
	var opened := await _wait_until(func(): return current_scene != null and current_scene.name == "LevelSelectMap")
	if not opened:
		_failures.append("%s %s: map did not open" % [_locale, _view["tag"]])
		return
	await _frames(35)
	var map := current_scene as Control
	var image := await _shot("map")
	var header := map.find_child("MapHeader", true, false) as Control
	if header == null:
		header = map.find_child("TopBar", true, false) as Control
	var title_stack := map.find_child("MapTitleStack", true, false) as Control
	if title_stack != null:
		var title := title_stack.find_child("MapTitle", true, false) as Label
		var status := title_stack.find_child("MapStatus", true, false) as Label
		var inner := Rect2(Vector2.ZERO, title_stack.size)
		_record_text("Map top bar", str(_view["orientation"]), str(_view["window"]), _locale, "top_bar", title_stack, title, inner,
			"Fit title on the slate and remove clipping")
		if status != null and status.visible:
			_record_text("Map status", str(_view["orientation"]), str(_view["window"]), _locale, "top_bar", title_stack, status, inner,
				"Fit the status line below the heading")
		await _crop(image, title_stack, "map", "top_bar_title")
	var stars := map.find_child("TotalStars", true, false) as Label
	if stars != null:
		_record_text("Total stars", str(_view["orientation"]), str(_view["window"]), _locale, "top_bar", stars, stars,
			Rect2(Vector2.ZERO, stars.size), "Keep the count inside the star pocket")
		await _crop(image, stars, "map", "top_bar_stars")
	var memory := map.find_child("MemoryButton", true, false) as Button
	if memory != null:
		var memory_text := memory.find_child("Text", true, false) as Label
		var plate := memory.find_child("btn_plate", true, false) as NinePatchRect
		var inner := _nine_patch_inner(plate) if plate != null else Rect2(Vector2.ZERO, memory.size)
		if memory_text != null:
			_record_text("Map Memory", str(_view["orientation"]), str(_view["window"]), _locale, "btn_plate", memory, memory_text, inner,
				"Increase/fit the localized button label")
		await _crop(image, memory, "map", "memory_button")
	var endless := map.find_child("EndlessButton", true, false) as Button
	if endless != null:
		var plate := endless.find_child("btn_plate", true, false) as NinePatchRect
		var inner := _nine_patch_inner(plate) if plate != null else Rect2(Vector2.ZERO, endless.size)
		_record_text("Map Endless", str(_view["orientation"]), str(_view["window"]), _locale, "btn_plate", endless, endless, inner,
			"Fit the Endless label and keep its symbol clear")
		await _crop(image, endless, "map", "endless_button")
	if header != null:
		await _crop(image, header, "map", "top_bar")

func _capture_memory_select() -> void:
	_game.progress = ProgressManager.new()
	_game.progress.record_memory_result(1, 1200, 5, 42.0)
	_game.progress.record_memory_result(2, 1500, 6, 55.0)
	change_scene_to_file("res://scenes/memory.tscn")
	var opened := await _wait_until(func(): return current_scene != null and current_scene.name == "MemoryScreen")
	if not opened:
		_failures.append("%s %s: Memory selection did not open" % [_locale, _view["tag"]])
		return
	await _frames(25)
	var memory := current_scene as Control
	var image := await _shot("memory_select")
	var title := memory.find_child("Title", true, false) as Label
	var title_art := memory.find_child("title_plate", true, false) as Control
	if title != null and title_art != null:
		var title_parent := title.get_parent() as Control
		var title_rect := _rect_in_parent(title_parent, title_art, Rect2(Vector2.ZERO, title_art.size))
		var margins := _insets_from_frame(title_art.size, TITLE_PLATE_SIZE, TITLE_PLATE_FRAME)
		var inner := Rect2(title_rect.position + margins.position, title_rect.size - margins.position - margins.size)
		_record_text("Memory title", str(_view["orientation"]), str(_view["window"]), _locale,
			"title_plate", title_parent, title, inner, "Fit the title within the parchment window")
		await _crop(image, title_art, "memory_select", "title_plate")
	for table_number in range(1, 6):
		var button := memory.find_child("TableButton%d" % table_number, true, false) as Button
		if button == null:
			continue
		var art_name := "table_panel_locked" if bool(button.get_meta("locked", false)) else "table_panel"
		var frame := TABLE_PANEL_LOCKED_FRAME if art_name == "table_panel_locked" else TABLE_PANEL_FRAME
		var size := TABLE_PANEL_LOCKED_SIZE if art_name == "table_panel_locked" else TABLE_PANEL_SIZE
		var margins := _plate_insets(Rect2(Vector2.ZERO, button.size), size, frame)
		var inner := Rect2(margins.position, button.size - margins.position - margins.size)
		for label_name in ["Number", "Label"]:
			var label := button.find_child(label_name, true, false) as Label
			if label != null:
				_record_text("Memory table %d %s" % [table_number, label_name], str(_view["orientation"]),
					str(_view["window"]), _locale, art_name, button, label, inner,
					"Move labels into the plate miolo, raise font size and preserve breathing room")
		var mini := button.find_child("MiniGrid", true, false) as Control
		if mini != null:
			var mini_rect := _rect_in_parent(button, mini, Rect2(Vector2.ZERO, mini.size))
			_record_icon_rect("Memory table %d pips" % table_number, button, mini_rect, inner,
				str(_view["orientation"]), str(_view["window"]), _locale, art_name,
				"Enlarge pips and keep the grid above the bottom rim")
		await _crop(image, button, "memory_select", "table_%d" % table_number)

func _capture_memory_hud() -> void:
	_game.progress = ProgressManager.new()
	change_scene_to_file("res://scenes/memory.tscn")
	var opened := await _wait_until(func(): return current_scene != null and current_scene.name == "MemoryScreen")
	if not opened:
		_failures.append("%s %s: Memory HUD scene did not open" % [_locale, _view["tag"]])
		return
	var scene := current_scene
	scene.call("start_table", 1, 20261214)
	await _frames(30)
	var image := await _shot("memory_hud")
	for cell_name in ["ScoreCell", "TimeCell"]:
		var cell := scene.find_child(cell_name, true, false) as Control
		if cell == null:
			continue
		var margins := _insets_from_frame(cell.size, HUD_STAT_PLATE_SIZE, HUD_STAT_PLATE_FRAME)
		var inner := Rect2(margins.position, cell.size - margins.position - margins.size)
		for label in cell.find_children("*", "Label", true, false):
			_record_text("Memory HUD " + cell_name + " " + label.name, str(_view["orientation"]),
				str(_view["window"]), _locale, "hud_stat_plate", cell, label, inner,
				"Use a larger readable size and keep title/value inside the plate")
		await _crop(image, cell, "memory_hud", cell_name.to_lower())
	var badge := scene.find_child("TableBadge", true, false) as Control
	if badge != null:
		var margins := _insets_from_frame(badge.size, LEVEL_BADGE_SIZE, LEVEL_BADGE_FRAME)
		var inner := Rect2(margins.position, badge.size - margins.position - margins.size)
		var number := badge.find_child("Number", true, false) as Label
		_record_text("Memory HUD table badge", str(_view["orientation"]), str(_view["window"]), _locale,
			"level_badge", badge, number, inner, "Enlarge and center the table number inside the badge")
		await _crop(image, badge, "memory_hud", "table_badge")

func _capture_order_chain() -> void:
	_game.progress = ProgressManager.new()
	for key in ["tut_lock_vine", "tut_lock_stone", "tut_order"]:
		_game.progress.note_hint(key)
	_game.endless_run = null
	_game.tutorial_active = false
	_game.current_level_id = "23"
	var level_script := load("res://scripts/ui/level_screen.gd")
	level_script.test_level_override = LocksOrdersLevel.build()
	change_scene_to_file("res://scenes/level.tscn")
	var opened := await _wait_until(func():
		return current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null)
	if not opened:
		_failures.append("%s %s: order/chain Level did not open" % [_locale, _view["tag"]])
		level_script.test_level_override = {}
		return
	var scene := current_scene
	await _wait_until(func(): return not scene.is_dealing())
	await _frames(22)
	scene.controller.timer.set_elapsed_seconds(5.0)
	scene.call("_update_rim_hints")
	await _frames(3)
	var image := await _shot("order_chain_hud")
	var order := scene.find_child("OrderPlate", true, false) as Control
	if order != null:
		var inner := Rect2(order.size * scene.ORDER_PLATE_INNER.position, order.size * scene.ORDER_PLATE_INNER.size)
		for label_name in ["OrderProgress", "OrderMoves"]:
			var label := order.find_child(label_name, true, false) as Label
			if label != null and label.visible:
				_record_text("Order plate " + label_name, str(_view["orientation"]), str(_view["window"]), _locale,
					"order_plate", order, label, inner, "Increase/flex the text line without entering the rim")
		await _crop(image, order, "order_chain_hud", "order_plate")
	var star_strip := scene.find_child("StarTimeStrip", true, false) as NinePatchRect
	var star_box := scene.find_child("StarTimeHint", true, false) as Control
	if star_strip != null and star_box != null and star_box.visible:
		for label_name in ["StarTimeCount", "StarTimeText"]:
			var label := star_box.find_child(label_name, true, false) as Label
			if label != null and label.visible:
				_record_text("Board star strip " + label_name, str(_view["orientation"]), str(_view["window"]), _locale,
					"info_strip", star_strip, label, _nine_patch_inner(star_strip), "Raise the rim-strip type size and keep it in the stone band")
		var star_icon := star_box.find_child("StarTimeIcon", true, false) as Control
		if star_icon != null and star_icon.visible:
			_record_icon_rect("Board star strip star icon", star_strip,
				_rect_in_parent(star_strip, star_icon, Rect2(Vector2.ZERO, star_icon.size)), _nine_patch_inner(star_strip),
				str(_view["orientation"]), str(_view["window"]), _locale, "info_strip + star.png",
				"Keep the star clear of the strip frame")
		await _crop(image, star_strip, "order_chain_hud", "info_strip_star")
	var progress_strip := scene.find_child("LevelProgressStrip", true, false) as NinePatchRect
	var progress_box := scene.find_child("LevelProgressHint", true, false) as Control
	if progress_strip != null and progress_box != null and progress_box.visible:
		for label_name in ["LevelProgressCount", "LevelProgressFree"]:
			var label := progress_box.find_child(label_name, true, false) as Label
			if label != null:
				_record_text("Board progress strip " + label_name, str(_view["orientation"]), str(_view["window"]), _locale,
					"info_strip", progress_strip, label, _nine_patch_inner(progress_strip), "Keep the count in its icon-led text slot")
		for icon_name in ["LevelProgressCardIcon", "LevelProgressSlotsIcon"]:
			var icon := progress_box.find_child(icon_name, true, false) as Control
			if icon != null:
				_record_icon_rect("Board progress strip " + icon_name, progress_strip,
					_rect_in_parent(progress_strip, icon, Rect2(Vector2.ZERO, icon.size)), _nine_patch_inner(progress_strip),
					str(_view["orientation"]), str(_view["window"]), _locale, "info_strip + HUD icon",
					"Keep the HUD icon clear of the strip frame and neighboring count")
		await _crop(image, progress_strip, "order_chain_hud", "info_strip_progress")
	var lock_overlay: Control
	for node in scene.find_children("LockOverlay", "Control", true, false):
		if str(node.get_meta("lock_kind", "")) == "stone":
			lock_overlay = node as Control
			break
	if lock_overlay != null:
		var badge := lock_overlay.find_child("LockBadge", true, false) as Control
		var number := lock_overlay.find_child("LockNumber", true, false) as Label
		if badge != null and number != null:
			var safe := Rect2(Vector2(badge.size.x * 0.12, badge.size.y * 0.10), Vector2(badge.size.x * 0.76, badge.size.y * 0.80))
			_record_text("Stone lock number", str(_view["orientation"]), str(_view["window"]), _locale,
				"chain_stone + lock_stone", badge, number, safe, "Center the count in the number window without covering the lock emblem")
		await _crop(image, lock_overlay, "order_chain_hud", "chain_stone_number")
	for card_id in ["cat1", "cat2", "cat3", "cat4", "cat5", "cat6"]:
		scene.call("_on_card", card_id)
		await _wait_until(func(): return scene.visuals_settled())
		await _frames(2)
	var moves_image := await _shot("order_moves_hud")
	var moves_plate := scene.find_child("OrderPlate", true, false) as Control
	if moves_plate != null:
		var moves_label := moves_plate.find_child("OrderMoves", true, false) as Label
		var progress_label := moves_plate.find_child("OrderProgress", true, false) as Label
		var inner := Rect2(moves_plate.size * scene.ORDER_PLATE_INNER.position,
			moves_plate.size * scene.ORDER_PLATE_INNER.size)
		if progress_label != null:
			_record_text("Order progress after first order", str(_view["orientation"]),
				str(_view["window"]), _locale, "order_plate", moves_plate, progress_label, inner,
				"Center the progress value in its parchment text slot")
		if moves_label != null and moves_label.visible:
			_record_text("Order remaining moves", str(_view["orientation"]),
				str(_view["window"]), _locale, "order_plate", moves_plate, moves_label, inner,
				"Fit the move-count line inside the parchment beside its mini-card")
		await _crop(moves_image, moves_plate, "order_moves_hud", "order_moves")
	level_script.test_level_override = {}

func _capture_gust() -> void:
	_game.progress = ProgressManager.new()
	for key in ["tut_gust", "tut_invasion"]:
		_game.progress.note_hint(key)
	_game.endless_run = null
	_game.tutorial_active = false
	_game.current_level_id = "28"
	var level_script := load("res://scripts/ui/level_screen.gd")
	level_script.test_level_override = GustInvasionLevel.build()
	change_scene_to_file("res://scenes/level.tscn")
	var opened := await _wait_until(func():
		return current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null)
	if not opened:
		_failures.append("%s %s: gust Level did not open" % [_locale, _view["tag"]])
		level_script.test_level_override = {}
		return
	var scene := current_scene
	await _wait_until(func(): return not scene.is_dealing())
	await _frames(18)
	var image := await _shot("gust_hud")
	var counter := scene.find_child("GustCounter", true, false) as Control
	if counter != null:
		var label := counter.find_child("GustCounterNumber", true, false) as Label
		var inner := Rect2(counter.size * 0.25, counter.size * 0.50)
		_record_text("Gust counter number", str(_view["orientation"]), str(_view["window"]), _locale,
			"gust_counter", counter, label, inner, "Center and enlarge the number in the medallion's clear center")
		await _crop(image, counter, "gust_hud", "gust_counter")
	level_script.test_level_override = {}

func _capture_endless() -> void:
	_game.progress = ProgressManager.new()
	_game.endless_run = null
	_game.start_endless(false)
	var opened := await _wait_until(func():
		return current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null)
	if not opened:
		_failures.append("%s %s: Endless did not open" % [_locale, _view["tag"]])
		return
	var scene := current_scene
	await _wait_until(func(): return not scene.is_dealing())
	await _frames(20)
	var image := await _shot("endless_hud")
	var score := scene.find_child("ScorePill", true, false) as Control
	if score != null:
		var label := score.find_child("ScoreValue", true, false) as Label
		var plate := score.find_child("endless_score_plate", true, false) as NinePatchRect
		var inner := _nine_patch_inner(plate) if plate != null else Rect2(Vector2.ZERO, score.size)
		if label != null:
			_record_text("Endless score", str(_view["orientation"]), str(_view["window"]), _locale,
				"endless_score_plate", score, label, inner, "Increase/fit the score while retaining a safe frame inset")
		await _crop(image, score, "endless_hud", "endless_score")
	var progress_strip := scene.find_child("LevelProgressStrip", true, false) as NinePatchRect
	var progress_box := scene.find_child("LevelProgressHint", true, false) as Control
	if progress_strip != null and progress_box != null and progress_box.visible:
		for label_name in ["LevelProgressCount", "LevelProgressFree"]:
			var label := progress_box.find_child(label_name, true, false) as Label
			if label != null:
				_record_text("Endless progress strip " + label_name, str(_view["orientation"]), str(_view["window"]), _locale,
					"info_strip", progress_strip, label, _nine_patch_inner(progress_strip), "Keep the count in its icon-led text slot")
		for icon_name in ["LevelProgressCardIcon", "LevelProgressSlotsIcon"]:
			var icon := progress_box.find_child(icon_name, true, false) as Control
			if icon != null:
				_record_icon_rect("Endless progress strip " + icon_name, progress_strip,
					_rect_in_parent(progress_strip, icon, Rect2(Vector2.ZERO, icon.size)), _nine_patch_inner(progress_strip),
					str(_view["orientation"]), str(_view["window"]), _locale, "info_strip + HUD icon",
					"Keep the HUD icon clear of the strip frame and neighboring count")
		await _crop(image, progress_strip, "endless_hud", "info_strip_progress")

func _capture_view_locale(view: Dictionary, locale: String) -> void:
	_locale = locale
	_game.set_locale(locale)
	await _capture_map()
	await _capture_memory_select()
	await _capture_memory_hud()
	await _capture_order_chain()
	await _capture_gust()
	await _capture_endless()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/typography-audit/before"
	_mode = args[1] if args.size() > 1 else "before"
	if args.size() > 2 and args[2] == "parse-only":
		print("TYPO AUDIT SCRIPT PARSE OK")
		quit(0)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("TYPO AUDIT CAPTURE FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate(true)
	var saved_locale := Localizer.current
	_game.save_path = SAVE
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	for view in VIEWS:
		await _set_view(view)
		for locale in ["pt", "en"]:
			await _capture_view_locale(view, locale)
	LevelLoader.deterministic = false
	_game.progress = saved_progress
	_game.settings = saved_settings
	_game.save_path = saved_path
	_game.endless_run = null
	Localizer.current = saved_locale
	var md := "# UI typography framing audit — %s\n\n" % _mode
	md += "Measurements use design-space rectangles, actual font metrics, and each asset's measured inner-frame inset. PASS requires at least 2 design px of clearance from the miolo edge and optical centering within 2 design px of the allocated text slot.\n\n"
	md += "| Text/control | Orientation | Resolution | Locale | Art | Miolo → glyph rect (design px) | Edge clearance L/R/T/B | Center offset dx/dy | Result | Proposed correction |\n"
	md += "|---|---|---:|---|---|---|---|---|---|---|\n"
	md += "\n".join(_report_lines) + "\n"
	var report_path := "%s/measurements.md" % _out
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	if file != null:
		file.store_string(md)
		file.close()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("TYPO AUDIT CAPTURE OK mode=", _mode, " rows=", _report_lines.size(), " report=", report_path)
		quit(0)
		return
	for failure in _failures:
		printerr("TYPO AUDIT CAPTURE FAIL: ", failure)
	quit(1)

func _nine_patch_inner(node: NinePatchRect) -> Rect2:
	if node == null:
		return Rect2()
	var fitted: Variant = node.get_meta("fitted_rect", Rect2(Vector2.ZERO, node.size))
	var art_rect: Rect2 = fitted if fitted is Rect2 else Rect2(Vector2.ZERO, node.size)
	var scale := art_rect.size / Vector2(maxf(node.size.x, 1.0), maxf(node.size.y, 1.0))
	var left := float(node.patch_margin_left) * scale.x
	var right := float(node.patch_margin_right) * scale.x
	var top := float(node.patch_margin_top) * scale.y
	var bottom := float(node.patch_margin_bottom) * scale.y
	return Rect2(art_rect.position + Vector2(left, top),
		Vector2(maxf(0.0, art_rect.size.x - left - right), maxf(0.0, art_rect.size.y - top - bottom)))

func _plate_insets(rect: Rect2, art_size: Vector2, frame: Rect2) -> Rect2:
	var scale := rect.size.y / maxf(art_size.y, 1.0)
	return Rect2(frame.position.x * art_size.x * scale, frame.position.y * art_size.y * scale,
		frame.size.x * art_size.x * scale, frame.size.y * art_size.y * scale)

func _insets_from_frame(size: Vector2, art_size: Vector2, frame: Rect2) -> Rect2:
	return _plate_insets(Rect2(Vector2.ZERO, size), art_size, frame)

func _memory_title_inner(rect: Rect2) -> Rect2:
	var insets := _insets_from_frame(rect.size, TITLE_PLATE_SIZE, TITLE_PLATE_FRAME)
	return Rect2(insets.position, rect.size - insets.position - insets.size)

func _record_icon_rect(screen: String, parent: Control, icon_rect: Rect2, inner: Rect2,
		orientation: String, resolution: String, locale: String, art: String, proposal: String) -> void:
	var left := icon_rect.position.x - inner.position.x
	var right := inner.end.x - icon_rect.end.x
	var top := icon_rect.position.y - inner.position.y
	var bottom := inner.end.y - icon_rect.end.y
	var l_pct := 100.0 * left / maxf(inner.size.x, 0.01)
	var r_pct := 100.0 * right / maxf(inner.size.x, 0.01)
	var t_pct := 100.0 * top / maxf(inner.size.y, 0.01)
	var b_pct := 100.0 * bottom / maxf(inner.size.y, 0.01)
	var delta := icon_rect.get_center() - inner.get_center()
	var ok := left >= 2.0 and right >= 2.0 and top >= 2.0 and bottom >= 2.0
	_report_lines.append("| %s | %s | %s | %s | %s | %s → %s | L %.1f%% / R %.1f%% / T %.1f%% / B %.1f%% | dx %.1f / dy %.1f | %s | %s |" % [
		screen, orientation, resolution, locale, art, str(inner), str(icon_rect), l_pct, r_pct, t_pct, b_pct,
		delta.x, delta.y, "PASS" if ok else "FAIL", "—" if ok else proposal,
	])
