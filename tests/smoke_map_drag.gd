extends SceneTree

# Level select map pointer smoke: touch is driven through Input.parse_input_event with
# emulate_mouse_from_touch on (the Android path), a drag pans the map exactly once (no doubled
# motion from ScreenDrag + emulated mouse), releasing a fast drag keeps the map gliding and it
# decelerates to a stop at the edge, touching again stops it, dragging that starts on a Level node
# never opens it, and a plain tap still does. The real mouse takes the same single path.

var _failures: Array[String] = []
var _map: Control
var _opened := 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE FAIL: Game autoload not available")
		quit(1)
		return
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate()
	game.progress = ProgressManager.new()
	Input.emulate_mouse_from_touch = true
	# Hermetic: the design size follows the saved orientation setting, and the developer's real save
	# may be landscape (a 360x640 window then expands the viewport to 640x1138 and every drag
	# distance is scaled). Force portrait without writing the real save.
	game.settings["orientation"] = "portrait"
	game.apply_orientation()
	root.size = Vector2i(360, 640)
	game.sync_content_scale()
	_map = load("res://scripts/ui/level_select_map.gd").new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_map)
	for i in 6:
		await process_frame
	await _scenario()
	game.progress = saved_progress
	game.settings = saved_settings
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)

func _pan() -> float:
	return (_map.get("_map_position") as Vector2).x

func _scenario() -> void:
	var viewport := _map.get("_map_viewport") as Control
	var min_x := viewport.size.x - float(_map.MAP_SOURCE_SIZE.x) * float(_map.get("_map_scale"))
	_check(min_x < -50.0, "portrait map is wider than the screen (min pan %s)" % min_x)
	# Make taps observable without leaving the scene.
	var node := _map.find_child("LevelNode01", true, false) as Button
	for connection in node.pressed.get_connections():
		node.pressed.disconnect(connection["callable"])
	node.pressed.connect(func(): _opened += 1)

	# --- 1. A touch drag pans once -----------------------------------------------------------------
	_set_pan(0.0)
	var start := Vector2(300.0, 200.0)
	await _touch(true, start)
	await _touch_drag(start + Vector2(-60.0, 0.0), Vector2(-60.0, 0.0))
	var moved := _pan()
	# 60 px of travel minus the 10 px slop that rebases the drag: ~50, and never ~120 (doubled).
	_check(moved < -35.0 and moved > -65.0, "a 60 px touch drag moves the map once (%s)" % moved)
	await _touch(false, start + Vector2(-60.0, 0.0))

	# --- 2. A real mouse drag pans the same way ----------------------------------------------------
	_set_pan(0.0)
	await _mouse(true, start)
	await _mouse_move(start + Vector2(-60.0, 0.0))
	var mouse_moved := _pan()
	_check(mouse_moved < -35.0 and mouse_moved > -65.0, "a 60 px mouse drag moves the map once (%s)" % mouse_moved)
	await _mouse(false, start + Vector2(-60.0, 0.0))
	await _settle_fling()

	# --- 3. A fast swipe glides after release, decelerates, and stops inside the limits -----------
	_set_pan(0.0)
	var p := Vector2(330.0, 200.0)
	await _touch(true, p)
	for step in 6:
		p.x -= 14.0
		OS.delay_msec(16)
		await _touch_drag(p, Vector2(-14.0, 0.0))
	var at_release := _pan()
	await _touch(false, p)
	var glides := false
	var previous := _pan()
	var speeds: Array[float] = []
	for frame in 90:
		OS.delay_msec(16)
		await process_frame
		var now := _pan()
		speeds.append(absf(now - previous))
		if now < at_release - 5.0:
			glides = true
		previous = now
	_check(glides, "the map keeps gliding after the finger lifts (%s -> %s)" % [at_release, _pan()])
	_check(_pan() >= min_x - 0.01 and _pan() <= 0.01, "the glide stays inside the map limits (%s)" % _pan())
	var early := 0.0
	var late := 0.0
	for i in 10:
		early += speeds[i]
		late += speeds[speeds.size() - 1 - i]
	_check(late < early, "the glide decelerates (first frames %s px, last %s px)" % [early, late])

	# --- 4. Touching again stops the glide, and that touch opens nothing --------------------------
	_set_pan(0.0)
	_map.set("_fling_velocity", -900.0)
	_map.set_process(true)
	await process_frame
	await process_frame
	var node_center: Vector2 = viewport.global_position + node.position + node.size * 0.5   # the map sits below the top bar
	await _touch(true, node_center)
	_check(is_zero_approx(float(_map.get("_fling_velocity"))), "touching the map stops the glide")
	var frozen := _pan()
	await process_frame
	await process_frame
	_check(is_equal_approx(_pan(), frozen), "the map stays put once the glide is stopped")
	await _touch(false, node_center)
	_check(_opened == 0, "the touch that stops a glide does not open a Level")

	# --- 5. Dragging that starts on a Level node pans and does not open it ------------------------
	_set_pan(0.0)
	_map.call("_layout_map_at_current_offset")
	await process_frame
	node_center = viewport.global_position + node.position + node.size * 0.5
	await _touch(true, node_center)
	await _touch_drag(node_center + Vector2(-70.0, 0.0), Vector2(-70.0, 0.0))
	var dragged := _pan()
	await _touch(false, node_center + Vector2(-70.0, 0.0))
	await _settle_fling()
	_check(dragged < -40.0, "a drag that starts on a Level node still pans the map (%s)" % dragged)
	_check(_opened == 0, "a drag that starts on a Level node does not open it")

	# --- 6. A plain tap opens the Level ------------------------------------------------------------
	_set_pan(0.0)
	_map.call("_layout_map_at_current_offset")
	await process_frame
	node_center = viewport.global_position + node.position + node.size * 0.5
	await _touch(true, node_center)
	await _touch(false, node_center)
	_check(_opened == 1, "a simple tap on a Level node opens it exactly once (%d)" % _opened)
	await _mouse(true, node_center)
	await _mouse(false, node_center)
	_check(_opened == 2, "a simple mouse click opens it exactly once (%d)" % _opened)
	# A tap on a locked node does nothing.
	var locked := _map.find_child("LevelNode02", true, false) as Button
	var locked_center: Vector2 = viewport.global_position + locked.position + locked.size * 0.5
	await _touch(true, locked_center)
	await _touch(false, locked_center)
	_check(_opened == 2, "tapping a locked node opens nothing")

	# --- 7. The scrollbar shows only while the map overflows -----------------------------------
	await _check_scrollbar(Vector2i(360, 640), "portrait 360x640")
	await _check_scrollbar(Vector2i(360, 800), "portrait 360x800")
	await _check_scrollbar(Vector2i(740, 360), "landscape 740x360")
	await _check_scrollbar(Vector2i(600, 500), "landscape 600x500")

# F7c: the scrollbar is visible exactly when the map overflows, its thumb is proportional to the
# visible share, it follows the pan and can be dragged; it never covers the Memory button.
func _check_scrollbar(window: Vector2i, tag: String) -> void:
	var game = root.get_node("Game")
	game.settings["orientation"] = "portrait" if window.y > window.x else "landscape"
	game.apply_orientation()
	root.size = window
	game.sync_content_scale()
	for i in 5:
		await process_frame
	_map.call("_layout_map")
	await process_frame
	_check_coverage(tag)
	var track := _map.get("_scroll_track") as Control
	var thumb := _map.get("_scroll_thumb") as Control
	var axis := int(_map.call("_pan_axis"))
	_check(track != null and thumb != null, "%s: scrollbar nodes exist" % tag)
	if track == null or thumb == null:
		return
	_check(track.visible == (axis >= 0), "%s: the scrollbar is %s when the map %s" % [
		tag, "visible" if axis >= 0 else "hidden", "overflows" if axis >= 0 else "fits"])
	if not track.visible:
		return
	var area: Rect2 = _map.call("_map_area")
	# The map runs full-bleed over the whole viewport (under the bar and the scrollbar gutter),
	# so the visible share of the pannable axis is measured against the viewport.
	var view: Vector2 = (_map.get("_map_viewport") as Control).size
	var displayed := float(_map.MAP_SOURCE_SIZE[axis]) * float(_map.get("_map_scale"))
	var share := clampf(view[axis] / displayed, 0.0, 1.0)
	var expected := clampf(track.size.y * share, float(_map.SCROLLBAR_MIN_THUMB), track.size.y)
	_check(absf(thumb.size.y - expected) < 1.0,
		"%s: the thumb is proportional to the visible share (%.1f vs %.1f)" % [tag, thumb.size.y, expected])
	var memory := _map.get("_memory_button") as Control
	var gutter := Rect2(track.position.x - (float(_map.SCROLLBAR_GUTTER) - float(_map.SCROLLBAR_WIDTH)) * 0.5,
		track.position.y, float(_map.SCROLLBAR_GUTTER), track.size.y)
	_check(memory == null or not gutter.intersects(Rect2(memory.position, memory.size)),
		"%s: the scrollbar clears the Memory button" % tag)
	_check(track.position.y >= area.position.y - 0.5, "%s: the scrollbar starts below the top bar" % tag)
	# The thumb follows the pan: start at the top, end at the bottom.
	var pan: Vector2 = _map.get("_map_position")
	pan[axis] = 0.0
	_map.set("_map_position", pan)
	_map.call("_layout_map_at_current_offset")
	var top_y := thumb.position.y
	var min_p: float = view[axis] - float(_map.MAP_SOURCE_SIZE[axis]) * float(_map.get("_map_scale"))
	pan[axis] = min_p
	_map.set("_map_position", pan)
	_map.call("_layout_map_at_current_offset")
	var bottom_y := thumb.position.y
	_check(absf(top_y - track.position.y) < 1.0, "%s: the thumb starts at the track's top (%.1f vs %.1f)" % [tag, top_y, track.position.y])
	_check(absf(bottom_y - (track.position.y + track.size.y - thumb.size.y)) < 1.0,
		"%s: the thumb ends at the track's bottom (%.1f vs %.1f)" % [tag, bottom_y, track.position.y + track.size.y - thumb.size.y])
	# Dragging the thumb pans the map back. Pointer events are in window px: on a window whose
	# aspect expands the design viewport, convert the logical control position first.
	var grab := Vector2(track.position.x + track.size.x * 0.5, thumb.position.y + thumb.size.y * 0.5)
	var travel := (track.size.y - thumb.size.y) * 0.5
	var to_window := root.get_final_transform()
	await _mouse(true, to_window * grab)
	await _mouse_move(to_window * (grab - Vector2(0.0, travel)))
	await _mouse(false, to_window * (grab - Vector2(0.0, travel)))
	var after := float((_map.get("_map_position") as Vector2)[axis])
	_check(after > min_p + 1.0, "%s: dragging the thumb pans the map (%s)" % [tag, after])
	await _settle_fling()

# The map always covers the whole viewport (under the top bar and the scrollbar gutter), even
# after a drag, a fling or a scrollbar drag pushes it past a limit: every path clamps, in every
# corner and in both orientations.
func _check_coverage(tag: String) -> void:
	var view := (_map.get("_map_viewport") as Control).size
	var art := _map.get("_map_art") as Control
	for corner in [Vector2(-99999.0, -99999.0), Vector2(99999.0, -99999.0),
			Vector2(-99999.0, 99999.0), Vector2(99999.0, 99999.0)]:
		_map.set("_map_position", corner)
		_map.call("_clamp_map_pan")
		_map.call("_layout_map_at_current_offset")
		var r := Rect2(art.position, art.size)
		_check(r.position.x <= 0.01 and r.position.y <= 0.01 and
			r.end.x >= view.x - 0.01 and r.end.y >= view.y - 0.01,
			"%s: the map covers the viewport at %s (art %s vs view %s)" % [tag, str(corner), str(r), str(view)])

# --- helpers ---------------------------------------------------------------------------------

func _set_pan(x: float) -> void:
	_map.set("_fling_velocity", 0.0)
	_map.set_process(false)
	var current: Vector2 = _map.get("_map_position")
	current.x = x
	_map.set("_map_position", current)
	_map.call("_layout_map_at_current_offset")

func _settle_fling() -> void:
	for i in 240:
		if is_zero_approx(float(_map.get("_fling_velocity"))):
			return
		await process_frame

func _touch(pressed: bool, position: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = pressed
	event.position = position
	Input.parse_input_event(event)
	await process_frame

func _touch_drag(position: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = position
	event.relative = relative
	Input.parse_input_event(event)
	await process_frame

func _mouse(pressed: bool, position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position
	event.global_position = position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
	await process_frame

func _mouse_move(position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(event)
	await process_frame

func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS " + message)
		return
	_failures.append(message)
	print("FAIL " + message)
