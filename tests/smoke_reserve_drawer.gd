extends SceneTree

# Portrait Reserve drawer, driven with real mouse input: collapsed by default (only the footer
# tab, with the card count), a tap on the tab opens it over the Clearing Zone, another tap on the
# tab or a tap outside closes it, and a Hold that sends cards to the Reserve opens it by itself
# for ~1.5 s and folds it away again. Landscape keeps the fixed Reserve box.

const THROWAWAY_SAVE := "user://smoke_reserve_drawer_save.json"
const ZONE_TYPES := ["leaf", "gem", "sacer", "frog"]
const VIEWS := [
	{"tag": "portrait-360x640", "orientation": "portrait", "window": Vector2i(360, 640)},
	{"tag": "portrait-360x740", "orientation": "portrait", "window": Vector2i(360, 740)},
	{"tag": "portrait-360x800", "orientation": "portrait", "window": Vector2i(360, 800)},
]

var _errors: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _run() -> void:
	LoadingScreen._test_minimum_seconds = 0.1
	var game = root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE RESERVE DRAWER FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = game.save_path
	game.save_path = THROWAWAY_SAVE
	LevelLoader.deterministic = true
	await _landscape(game)
	for view in VIEWS:
		await _portrait(game, view)
	LevelLoader.deterministic = false
	game.save_path = saved_path
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _errors.is_empty():
		print("SMOKE RESERVE DRAWER OK")
		quit(0)
		return
	for e in _errors:
		printerr("SMOKE RESERVE DRAWER FAIL: " + e)
	quit(1)

func _open_level(game, orientation: String, window: Vector2i):
	game.endless_run = null
	game.settings["orientation"] = orientation
	game.apply_orientation()
	root.size = window
	await _frames(3)
	game.current_level_id = "7"
	change_scene_to_file("res://scenes/level.tscn")
	for i in 240:
		await process_frame
		var scene = current_scene
		if scene != null and scene.name == "LevelScreen" and scene.get("controller") != null:
			await _frames(20)
			return scene
	return null

func _landscape(game) -> void:
	var scene = await _open_level(game, "landscape", Vector2i(640, 360))
	if scene == null:
		_check(false, "landscape: level did not load")
		return
	_check(scene.get("_reserve_tab") == null, "landscape: no Reserve tab")
	var reserve := scene.find_child("Reserve", true, false) as Control
	_check(reserve != null and reserve.is_visible_in_tree(), "landscape: the Reserve box stays visible")

func _portrait(game, view: Dictionary) -> void:
	var tag := str(view["tag"])
	var scene = await _open_level(game, "portrait", view["window"])
	if scene == null:
		_check(false, "%s: level did not load" % tag)
		return
	var c = scene.controller
	var panel := scene.find_child("Reserve", true, false) as Control
	var tab := scene.get("_reserve_tab") as Control
	_check(tab != null and panel != null, "%s: tab and drawer exist" % tag)
	if tab == null or panel == null:
		return
	# Collapsed by default: only the top of the plate peeks above the screen bottom.
	var view_h: float = scene.get_viewport_rect().size.y
	_check(not bool(scene.get("_reserve_open")) and panel.get_global_rect().position.y >= view_h - panel.size.y * 0.5, "%s: collapsed by default" % tag)
	_check(view_h - panel.get_global_rect().position.y >= panel.size.y * 0.2, "%s: at least 20%% of the plate peeks" % tag)
	var count := tab.find_child("ReserveTabCount", true, false) as Label
	_check(count != null and count.text == "x0", "%s: the empty tab shows x0" % tag)
	# W2.4: the collapsed tab, its glyph and its count sit whole on screen (the count's text included).
	var screen := Rect2(Vector2.ZERO, scene.get_viewport_rect().size).grow(0.5)
	for piece in [tab, tab.find_child("ReserveTabGlyph", true, false), count]:
		_check(piece != null and screen.encloses((piece as Control).get_global_rect()), "%s: %s is whole on screen (%s)" % [tag, (piece as Node).name if piece != null else "?", (piece as Control).get_global_rect() if piece != null else Rect2()])
	if count != null:
		var text_h := count.get_theme_font("font").get_height(count.get_theme_font_size("font_size"))
		var text_mid := count.get_global_rect().get_center().y
		_check(text_mid + text_h * 0.5 <= view_h + 0.5, "%s: the count's text ends above the screen bottom" % tag)
	# W2.4: the empty Clearing Zone shows its free slots from the start (art sockets, not blank wood).
	var sockets: Array = scene.find_children("ZoneSlotFrame", "", true, false)
	_check(sockets.size() == c.clearing_capacity - c.zone.cards.size(), "%s: every free Zone slot shows a socket (%d of %d)" % [tag, sockets.size(), c.clearing_capacity - c.zone.cards.size()])

	# Tab tap opens, tab tap closes.
	_click(tab.get_global_rect().get_center())
	await _wait(0.4)
	_check(bool(scene.get("_reserve_open")), "%s: a tap on the tab opens the Reserve" % tag)
	# The one-row Clearing Zone stays visible; the open drawer slides over the deck/powers row.
	var deck_rect: Rect2 = (scene.find_child("DeckA", true, false) as Control).get_global_rect()
	_check(panel.get_global_rect().intersects(deck_rect), "%s: the open drawer slides over the deck row" % tag)
	_check(panel.get_global_rect().end.y <= view_h + 0.5, "%s: the open drawer is fully on screen" % tag)
	_click(tab.get_global_rect().get_center())
	await _wait(0.4)
	_check(not bool(scene.get("_reserve_open")) and panel.get_global_rect().position.y >= view_h - panel.size.y * 0.5, "%s: a second tap closes it" % tag)

	# Tap outside closes.
	_click(tab.get_global_rect().get_center())
	await _wait(0.4)
	_check(bool(scene.get("_reserve_open")), "%s: reopened" % tag)
	_click(Vector2(180.0, 200.0))
	await _wait(0.4)
	_check(not bool(scene.get("_reserve_open")), "%s: a tap outside closes it" % tag)

	# Drag: follows the finger; released past 40% of the travel it opens, short of it falls back.
	var closed_y: float = panel.get_global_rect().position.y
	var travel: float = closed_y - float(scene.call("_reserve_open_y"))
	var x := tab.get_global_rect().get_center().x
	var y0 := tab.get_global_rect().get_center().y
	await _drag(Vector2(x, y0), Vector2(x, y0 - travel * 0.25))
	await _wait(0.4)
	_check(not bool(scene.get("_reserve_open")) and absf(panel.get_global_rect().position.y - closed_y) < 1.0, "%s: a short drag (25%%) falls back" % tag)
	await _drag(Vector2(x, y0), Vector2(x, y0 - travel * 0.6))
	await _wait(0.4)
	_check(bool(scene.get("_reserve_open")), "%s: a drag past 40%% opens it" % tag)
	# Mid-drag the plate tracks the pointer.
	var open_y: float = panel.get_global_rect().position.y
	var grab := tab.get_global_rect().get_center()
	_send_mouse(true, grab)
	_send_motion(grab + Vector2(0.0, 30.0), true)
	await _frames(2)
	_check(absf(panel.get_global_rect().position.y - (open_y + 30.0)) < 1.5, "%s: the plate follows the finger (%.1f vs %.1f)" % [tag, panel.get_global_rect().position.y, open_y + 30.0])
	_send_mouse(false, grab + Vector2(0.0, 30.0))
	await _wait(0.4)
	_check(bool(scene.get("_reserve_open")), "%s: a short pull down keeps it open" % tag)
	# A long drag down closes it.
	grab = tab.get_global_rect().get_center()
	await _drag(grab, grab + Vector2(0.0, travel * 0.8))
	await _wait(0.4)
	_check(not bool(scene.get("_reserve_open")), "%s: dragging down closes it" % tag)
	# Same with the touch drag event.
	grab = tab.get_global_rect().get_center()
	_send_mouse(true, grab)
	var touch := InputEventScreenDrag.new()
	touch.position = grab + Vector2(0.0, -travel * 0.7)
	touch.relative = Vector2(0.0, -travel * 0.7)
	root.push_input(touch, true)
	await _frames(2)
	_send_mouse(false, grab + Vector2(0.0, -travel * 0.7))
	await _wait(0.4)
	_check(bool(scene.get("_reserve_open")), "%s: a touch drag up opens it" % tag)
	_click(Vector2(180.0, 200.0))
	await _wait(0.4)

	# Hold sends zone cards to the Reserve: the drawer opens by itself, then folds away.
	c.zone.cards.clear()
	var n := 0
	for t in ZONE_TYPES:
		var z := Card.new("zone_%d" % n, t)
		z.source = Card.Source.DECK_A
		c.zone.add(z)
		n += 1
	c.powers.counts = {"hold": 1, "undo": 5, "refresh": 4}
	scene.render()
	await _frames(4)
	scene.call("_on_power", "hold")
	await _frames(4)
	_check(c.reserve.size() > 0, "%s: Hold moved cards to the Reserve" % tag)
	_check(bool(scene.get("_reserve_open")), "%s: Hold opens the Reserve by itself" % tag)
	_check(count.text == "x%d" % c.reserve.size(), "%s: the tab count follows the Reserve (%s)" % [tag, count.text])
	await _wait(0.6)
	_check(bool(scene.get("_reserve_open")), "%s: it is still open before 1.5 s" % tag)
	await _wait(1.4)
	_check(not bool(scene.get("_reserve_open")), "%s: it folds away after ~1.5 s" % tag)
	# The tab stays and still opens it, with the cards inside.
	_click(tab.get_global_rect().get_center())
	await _wait(0.4)
	var visible_cards := 0
	for child in scene.reserve_container.get_children():
		if child is BaseButton and (child as Control).is_visible_in_tree():
			visible_cards += 1
	_check(visible_cards == c.reserve.size(), "%s: the opened drawer shows every Reserve card (%d/%d)" % [tag, visible_cards, c.reserve.size()])

func _send_mouse(pressed: bool, pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	root.push_input(e, true)

func _send_motion(pos: Vector2, left_down: bool) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if left_down else 0
	root.push_input(m, true)

# Press, move in steps, release (the pointer keeps the grab on the tab while it moves).
func _drag(from: Vector2, to: Vector2) -> void:
	_send_mouse(true, from)
	for i in range(1, 5):
		_send_motion(from.lerp(to, i / 4.0), true)
		await process_frame
	_send_mouse(false, to)

func _click(pos: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		e.global_position = pos
		root.push_input(e, true)
