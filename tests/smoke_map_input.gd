extends SceneTree

# W1.5 map pointer/keyboard smoke, through Input.parse_input_event (the OS path):
# - a click on the hero pin's face (above the node box) opens the pinned node;
# - an instant click (no motion) and a double click open a node exactly once;
# - a tap on a locked node is never silent (its lock shakes) and opens nothing;
# - hovering an open node shows the hand cursor and its tooltip, a lock shows only the tooltip;
# - keyboard: the first Tab lands on the current node, locks are skipped, Enter opens;
# - portrait framing: on a fresh save Levels 1-3 are whole on screen at 360x640, 360x740 and 360x800,
#   and with progress the current node is on screen.

var _failures: Array[String] = []
var _opened: Array = []
var _game

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _win(c: Control, offset := Vector2.ZERO) -> Vector2:
	return root.get_screen_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5 + offset))

func _button(at: Vector2, pressed: bool, double := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.double_click = double
	e.position = at
	e.global_position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)

func _motion(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame

# Fresh map scene with `unlocked` Levels open; Level launches are recorded instead of changing scene.
func _open_map(orientation: String, design: Vector2i, unlocked: int, prep := Callable()) -> Control:
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	root.size = design
	_game.sync_content_scale()
	_game.progress = ProgressManager.new()
	for id in range(1, unlocked):
		_game.progress.record_victory(str(id), 2, [])
	if prep.is_valid():
		prep.call(_game.progress)
	var map: Control = (load("res://scenes/level_select.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await _frames(8)
	for button in map.get("_node_buttons"):
		var b := button as Button
		for c in b.pressed.get_connections():
			b.pressed.disconnect(c["callable"])
		if not b.disabled:
			var id := int(String(b.name).trim_prefix("LevelNode"))
			# Same latch as _on_level_pressed, so the double-click guard is what is tested.
			b.pressed.connect(func():
				if map.get("_launching"):
					return
				map.set("_launching", true)
				_opened.append(id))
	return map

func _close(map: Control) -> void:
	map.queue_free()
	await _frames(2)

func _run() -> void:
	_game = root.get_node("Game")
	_game.save_path = "user://smoke_map_input_save.json"
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	Input.emulate_mouse_from_touch = true

	# --- Pin, instant click, double click, lock (landscape) ---------------------------------------
	var map := await _open_map("landscape", Vector2i(640, 360), 5)
	var pin := map.get("_pin") as Control
	var node5 := map.find_child("LevelNode05", true, false) as Button
	_check(pin != null and node5 != null, "map has the pin and node 5")
	if pin != null and node5 != null:
		var face_point := _win(pin, Vector2(0, -pin.size.y * 0.25))
		var node_rect := node5.get_global_rect()
		var face_local := (root.get_screen_transform().affine_inverse() * face_point)
		_check(not node_rect.has_point(face_local), "the pin face is outside the node box (the case that used to be dead)")
		_opened.clear()
		_button(face_point, true); await _frames(1); _button(face_point, false); await _frames(3)
		_check(_opened == [5], "clicking the hero pin's face opens the pinned node (%s)" % str(_opened))
	map.set("_launching", false)
	var node1 := map.find_child("LevelNode01", true, false) as Button
	_opened.clear()
	var p1 := _win(node1)
	_button(p1, true); _button(p1, false); await _frames(3)
	_check(_opened == [1], "an instant click (press+release, no motion) opens the node (%s)" % str(_opened))
	map.set("_launching", false)
	_opened.clear()
	_button(p1, true); await _frames(1); _button(p1, false); await _frames(2)
	_button(p1, true, true); await _frames(1); _button(p1, false); await _frames(3)
	_check(_opened == [1], "a double click opens the node only once (%s)" % str(_opened))
	map.set("_launching", false)
	var node9 := map.find_child("LevelNode09", true, false) as Button
	var lock9 := map.find_child("LockedLevel09", true, false) as Control
	_check(node9 != null and node9.disabled and lock9 != null, "node 9 is locked with a lock mark")
	if node9 != null and lock9 != null:
		_opened.clear()
		var p9 := _win(node9)
		_button(p9, true); await _frames(1); _button(p9, false); await _frames(1)
		_check(lock9.has_meta("shaking"), "a tap on a lock shakes it")
		_check(_opened.is_empty(), "a tap on a lock opens nothing")
		# W2.8: the tap says what is missing, next to the lock, on screen, over no other node.
		var hint := map.find_child("LockHint", true, false) as Control
		_check(hint != null and hint.visible, "a tap on a lock shows what is missing")
		if hint != null:
			var hint_text := (hint.get_node("Text") as Label).text
			_check(hint_text.contains(Localizer.t("lock_hint_levels") % [5, 8]), "the lock hint names the Levels to complete (%s)" % hint_text)
			_check(Rect2(Vector2.ZERO, (map.get("_map_viewport") as Control).size).encloses(Rect2(hint.position, hint.size)), "the lock hint is on screen")
			# O-33: on a fixed strip at the bottom edge of the map, covering neither the Endless plaque
			# (6 dp of air) nor the lock it names.
			var hint_rect := Rect2(hint.position, hint.size)
			var view_h := (map.get("_map_viewport") as Control).size.y
			_check(hint_rect.end.y >= view_h - 12.0 or hint_rect.position.y <= 12.0, "the lock hint sits on the map's edge strip")
			var plaque := map.find_child("EndlessButton", true, false) as Control
			_check(plaque != null and not hint_rect.intersects(Rect2(plaque.position, plaque.size).grow(6.0)), "the lock hint keeps clear of the Endless plaque")
			_check(not hint_rect.intersects(Rect2(node9.position, node9.size)) and not hint_rect.intersects(Rect2(lock9.position, lock9.size)), "the lock hint does not cover the lock it names")
			# A new press anywhere drops it.
			_button(_win(node1), true); await _frames(1); _button(_win(node1), false); await _frames(2)
			_check(not hint.visible, "a new tap hides the lock hint")
			map.set("_launching", false)
			_opened.clear()
		# The node right after the open ones asks for one Level.
		var node6 := map.find_child("LevelNode06", true, false) as Button
		_check(node6.tooltip_text.contains(Localizer.t("lock_hint_level") % 5), "the next lock asks for the current Level (%s)" % node6.tooltip_text)
		# With 30 shipped Levels, node 16 is a normal campaign lock: it names the Levels to complete.
		var node16 := map.find_child("LevelNode16", true, false) as Button
		if node16 != null:
			_check(node16.disabled and node16.tooltip_text.contains(Localizer.t("lock_hint_levels") % [5, 15]),
				"node 16 is a campaign lock naming the Levels to complete (%s)" % node16.tooltip_text)
		# The locked Endless chip explains itself on a tap too.
		var endless := map.find_child("EndlessButton", true, false) as Button
		_check(endless != null and endless.disabled, "the Endless chip is locked on this save")
		if endless != null and endless.disabled:
			map.call("_scroll_into_view", endless)
			await _frames(2)
			var pe := _win(endless)
			_button(pe, true); await _frames(1); _button(pe, false); await _frames(2)
			_check(hint != null and hint.visible and (hint.get_node("Text") as Label).text == Localizer.t("lock_hint_endless") % ProgressManager.endless_unlock_level(),
				"a tap on the locked Endless says what unlocks it")
		await _frames(30)
		await _frames(30)
		# Hover: open node -> hand + tooltip; lock -> arrow + tooltip.
		var viewport := map.get("_map_viewport") as Control
		_motion(_win(node1)); await _frames(2)
		_check(viewport.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "hovering an open node shows the hand cursor")
		_check(viewport.tooltip_text == node1.tooltip_text and viewport.tooltip_text != "", "hovering an open node shows its tooltip")
		var ring := node1.get_node_or_null("NodeRing") as Control
		_check(ring != null and ring.visible, "hovering an open node lights its ring")
		_motion(_win(node9)); await _frames(2)
		_check(viewport.mouse_default_cursor_shape == Control.CURSOR_ARROW, "a lock keeps the arrow cursor")
		_check(viewport.tooltip_text == node9.tooltip_text, "a lock still explains itself in the tooltip")
		_check(ring != null and not ring.visible, "leaving the node turns its ring off")
	# Keyboard.
	await _key(KEY_TAB)
	var focused := root.gui_get_focus_owner()
	_check(focused == node5, "the first Tab lands on the current node (%s)" % (focused.name if focused != null else "<none>"))
	# The keyboard label is anchored to the focused node: next to the pin, on screen, over no lock,
	# and the mouse tooltip is dropped.
	var label := map.find_child("FocusLabel", true, false) as Control
	var vp := map.get("_map_viewport") as Control
	_check(vp.tooltip_text == "", "keyboard focus drops the mouse tooltip")
	_check(label != null and label.visible, "keyboard focus shows the anchored label")
	if label != null and pin != null:
		var lrect := Rect2(label.position, label.size)
		var anchor := Rect2(pin.position, pin.size).merge(Rect2(node5.position, node5.size))
		_check(lrect.grow(8.0).intersects(anchor), "the focus label touches the focused node/pin (%s vs %s)" % [str(lrect), str(anchor)])
		_check(Rect2(Vector2.ZERO, vp.size).encloses(lrect), "the focus label is on screen")
		_check(float(map.call("_focus_label_overlap", lrect, node5)) <= 0.0, "the focus label covers no lock or other node")
	for i in 6:
		await _key(KEY_TAB)
		var f := root.gui_get_focus_owner() as Button
		_check(f == null or not f.disabled, "Tab never stops on a locked node (%s)" % (f.name if f != null else "<none>"))
	node1.grab_focus()
	await _frames(1)
	_opened.clear()
	await _key(KEY_ENTER)
	_check(_opened == [1], "Enter on a focused node opens it (%s)" % str(_opened))
	await _close(map)

	# --- W4.6: local record per Level (best time + medal), only where it exists ---------------------
	# The W4.5 writer (record_result / grant_medal) is not wired yet, so the record is seeded in the
	# save data the getters read (best_time(), has_medal()).
	map = await _open_map("landscape", Vector2i(640, 360), 5, func(progress):
		progress.levels["2"]["best_time"] = 42.6
		progress.levels["2"]["medal"] = true)
	var node2 := map.find_child("LevelNode02", true, false) as Button
	var node3 := map.find_child("LevelNode03", true, false) as Button
	_check(_game.progress.best_time(2) > 42.0 and _game.progress.has_medal(2), "the seeded record reads back through the getters")
	_check(node2.tooltip_text.contains(Localizer.t("map_best_time") % "00:42"), "the node detail shows the best time (%s)" % node2.tooltip_text)
	_check(node2.tooltip_text.contains(Localizer.t("map_medal")), "the node detail shows the medal")
	_check(not node3.tooltip_text.contains(Localizer.t("map_best_time") % "") and not node3.tooltip_text.contains(Localizer.t("map_medal")),
		"a Level without a record shows none (%s)" % node3.tooltip_text)
	var medal2 := map.find_child("LevelMedal02", true, false) as Control
	var medal3 := map.find_child("LevelMedal03", true, false) as Control
	_check(medal2 != null and medal2.visible, "the medal shows beside the node's stars")
	_check(medal3 != null and not medal3.visible, "no medal where none was earned")
	if medal2 != null:
		var stars2 := map.find_child("LevelStars02", true, false) as Control
		_check(not Rect2(medal2.position, medal2.size).intersects(Rect2(stars2.position, stars2.size).grow(-1.0)), "the medal does not cover the stars")
	node2.grab_focus()
	await _frames(2)
	var focus_label := map.find_child("FocusLabel", true, false)
	_check(focus_label != null and (focus_label.get_node("Text") as Label).text == node2.tooltip_text, "the keyboard label carries the record too")
	await _close(map)

	# --- Portrait framing ----------------------------------------------------------------------------
	for design in [Vector2i(360, 640), Vector2i(360, 740), Vector2i(360, 800)]:
		map = await _open_map("portrait", design, 1)
		var view := (map.get("_map_viewport") as Control).get_global_rect()
		for id in [1, 2, 3]:
			var r := (map.find_child("LevelNode%02d" % id, true, false) as Control).get_global_rect()
			_check(view.encloses(r), "%s fresh save: Level %d is whole on screen (%s in %s)" % [str(design), id, str(r), str(view)])
		await _close(map)
		map = await _open_map("portrait", design, 9)
		var view2 := (map.get("_map_viewport") as Control).get_global_rect()
		var r9 := (map.find_child("LevelNode09", true, false) as Control).get_global_rect()
		_check(view2.encloses(r9), "%s with progress: the current node 9 is on screen" % str(design))
		await _close(map)

	_game.progress = saved_progress
	_game.settings = saved_settings
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
