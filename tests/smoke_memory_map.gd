extends SceneTree

# F1b map smoke: the dedicated Memory button on the world map.
# - exists, is always visible from the start, has a >= 44 px touch target and fits the screen;
# - sits inside the map viewport, below the top bar, and covers no visible node, pin or Endless
#   chip in the 4 capture resolutions (fresh save and with progress/unlocked nodes);
# - accepts keyboard focus and a real pointer tap through the map input opens the Memory screen.

const THROWAWAY_SAVE := "user://smoke_memory_map_save.json"
const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"tag": "landscape_740x360", "orientation": "landscape", "window": Vector2i(740, 360)},
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(360, 640)},
	{"tag": "portrait_360x800", "orientation": "portrait", "window": Vector2i(360, 800)},
]

var _failures: Array[String] = []
var _game

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)

func _win(c: Control) -> Vector2:
	return root.get_screen_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))

func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(e)
		await process_frame

func _scene_named(scene_name: String, old_id: int):
	for i in 600:
		await process_frame
		var cs := current_scene
		if cs != null and cs.get_instance_id() != old_id and cs.name == scene_name and cs.is_node_ready():
			await _frames(4)
			return cs
	_check(false, "scene %s did not load" % scene_name)
	return null

func _check_layout(map: Node, tag: String) -> void:
	var button := map.find_child("MemoryButton", true, false) as Button
	_check(button != null, "%s: MemoryButton exists" % tag)
	if button == null:
		return
	_check(button.is_visible_in_tree(), "%s: MemoryButton is visible" % tag)
	_check(button.focus_mode == Control.FOCUS_ALL, "%s: MemoryButton takes keyboard focus" % tag)
	_check(button.tooltip_text != "", "%s: MemoryButton has a tooltip" % tag)
	var label := button.find_child("Text", true, false) as Label
	var expected_text := str(map.call("_memory_title_text"))
	_check(label != null and label.text == expected_text and expected_text != "memory_title",
		"%s: MemoryButton shows the localized Memory title (%s)" % [tag, label.text if label != null else "missing"])
	var icon := button.find_child("Icon", true, false) as Control
	_check(icon != null, "%s: MemoryButton has an icon" % tag)
	var plate_art := button.find_child("btn_plate", true, false) as NinePatchRect
	_check(plate_art != null and plate_art.texture != null and
		str(plate_art.get_meta("plate_source", "")) == "res://assets/ui/map/btn_plate.png",
		"%s: MemoryButton draws the painted stone plate" % tag)
	if icon != null:
		var has_painted := icon.find_child("IconArt", true, false) != null
		var has_fan := icon.find_child("CardBack", true, false) != null and icon.find_child("CardFace", true, false) != null
		_check(has_painted or has_fan, "%s: MemoryButton icon shows the two fanned cards" % tag)
	var r := button.get_global_rect()
	_check(r.size.x >= 44.0 - 0.01 and r.size.y >= 44.0 - 0.01, "%s: MemoryButton touch target >= 44 px (%s)" % [tag, str(r.size)])
	_check(r.size.x > r.size.y, "%s: MemoryButton is a pill, not a small circle (%s)" % [tag, str(r.size)])
	var view_rect := Rect2(Vector2.ZERO, map.get_viewport_rect().size)
	_check(view_rect.grow(0.5).encloses(r), "%s: MemoryButton %s inside viewport %s" % [tag, str(r), str(view_rect)])
	var map_vp := map.get("_map_viewport") as Control
	var map_vp_rect := map_vp.get_global_rect()
	_check(map_vp_rect.grow(0.5).encloses(r), "%s: MemoryButton inside the map viewport" % tag)
	var header := map.get("_header") as Control
	if header != null:
		var header_rect := header.get_global_rect()
		_check(not r.intersects(header_rect), "%s: MemoryButton does not cover the top bar (%s vs %s)" % [tag, str(r), str(header_rect)])
		var header_bottom_local := header_rect.end.y - map_vp_rect.position.y
		_check(button.position.x <= 16.0 and button.position.x >= 0.0,
			"%s: MemoryButton stays in the top-left corner (x=%.1f)" % [tag, button.position.x])
		# The plaque prefers the top-left corner but falls back to another free spot when the
		# full-bleed map puts a node or lock under it (the no-overlap checks below).
		if button.position.y <= header_bottom_local + 12.0:
			_check(button.position.y >= header_bottom_local - 0.5,
				"%s: MemoryButton sits just below the top bar (y=%.1f, header=%.1f)" % [tag, button.position.y, header_bottom_local])
	# Visible campaign nodes.
	for node in map.get("_node_buttons"):
		var node_button := node as Button
		if node_button == null or not node_button.is_visible_in_tree():
			continue
		var nr := node_button.get_global_rect()
		if not map_vp_rect.intersects(nr):
			continue
		_check(not r.grow(0.5).intersects(nr), "%s: MemoryButton covers %s" % [tag, node_button.name])
	# Pin.
	var pin := map.get("_pin") as Control
	if pin != null and pin.is_visible_in_tree():
		var pr := pin.get_global_rect()
		_check(not r.grow(0.5).intersects(pr), "%s: MemoryButton covers the pin (%s vs %s)" % [tag, str(r), str(pr)])
	# Endless chip (visible even when locked).
	var endless := map.get("_endless_button") as Button
	if endless != null and endless.is_visible_in_tree():
		var er := endless.get_global_rect()
		_check(not r.grow(0.5).intersects(er), "%s: MemoryButton covers the Endless chip (%s vs %s)" % [tag, str(r), str(er)])
	# Lock rings of visible locked nodes.
	for mark in map.find_children("LockedLevel*", "Control", true, false):
		var mark_control := mark as Control
		if mark_control == null or not mark_control.is_visible_in_tree():
			continue
		var mr := mark_control.get_global_rect()
		if not map_vp_rect.intersects(mr):
			continue
		_check(not r.grow(0.5).intersects(mr), "%s: MemoryButton covers %s" % [tag, mark_control.name])
	# Keyboard focus can land on it.
	button.grab_focus()
	_check(root.gui_get_focus_owner() == button, "%s: MemoryButton can hold focus" % tag)
	button.release_focus()
	# The Endless plaque never covers a Level (number), the pin, a lock or the Memory plaque.
	var endless_plaque := map.get("_endless_button") as Control
	if endless_plaque != null and endless_plaque.visible:
		var plaque_rect := endless_plaque.get_global_rect()
		for node in map.get("_node_buttons"):
			var node_button := node as Button
			if node_button == null:
				continue
			_check(not plaque_rect.grow(-0.5).intersects(node_button.get_global_rect()),
				"%s: Endless plaque covers no Level node (%s)" % [tag, node_button.name])
		var pin_control := map.get("_pin") as Control
		if pin_control != null and pin_control.visible:
			_check(not plaque_rect.grow(-0.5).intersects(pin_control.get_global_rect()), "%s: Endless plaque covers no pin" % tag)
		for mark in map.get("_lock_marks"):
			var mark_control := mark as Control
			if mark_control != null and mark_control.visible:
				_check(not plaque_rect.grow(-0.5).intersects(mark_control.get_global_rect()),
					"%s: Endless plaque covers no lock (%s)" % [tag, mark_control.name])
		_check(button != null and not plaque_rect.grow(-0.5).intersects(button.get_global_rect()),
			"%s: Endless plaque does not touch the Memory plaque" % tag)

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE MEMORY MAP FAIL: Game autoload missing")
		quit(1)
		return
	_game.save_path = THROWAWAY_SAVE
	var saved_settings: Dictionary = _game.settings.duplicate()
	var saved_progress = _game.progress
	Input.emulate_mouse_from_touch = true
	for view in VIEWS:
		for unlock in [1, 10]:
			var tag := "%s unlock=%d" % [str(view["tag"]), unlock]
			_game.settings["orientation"] = view["orientation"]
			_game.apply_orientation()
			root.size = view["window"]
			_game.sync_content_scale()
			await _frames(3)
			_game.progress = ProgressManager.new()
			for id in range(1, unlock):
				_game.progress.record_victory(str(id), 2, [])
			var old := current_scene
			var old_id := old.get_instance_id() if old != null else 0
			change_scene_to_file("res://scenes/level_select.tscn")
			var map = await _scene_named("LevelSelectMap", old_id)
			if map == null:
				continue
			await _frames(6)
			_check_layout(map, tag)
			if unlock == 1:
				# A real pointer tap through the map's single pointer path opens the Memory screen.
				var button := map.find_child("MemoryButton", true, false) as Button
				if button != null:
					var map_id: int = map.get_instance_id()
					await _click(_win(button))
					var opened := false
					for i in 600:
						await process_frame
						var cs := current_scene
						if cs != null and cs.get_instance_id() != map_id and cs.name == "MemoryScreen":
							opened = true
							break
					_check(opened, "%s: tapping MemoryButton opens MemoryScreen" % tag)
	_game.progress = saved_progress
	_game.settings = saved_settings
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _failures.is_empty():
		print("SMOKE MEMORY MAP OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE MEMORY MAP FAIL: " + failure)
	quit(1)
