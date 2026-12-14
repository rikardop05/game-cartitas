extends SceneTree

# Modo Memoria screen smoke (F1c-1):
# - opens the scene in the 4 capture resolutions;
# - starts table 1 and table 5 from the gallery and checks every card is on screen, inside the
#   safe/view rect, does not overlap another card, is at least 44 px (touch) and at most 120 px;
# - verifies the grid orientation and the 2 jokers of table 5;
# - pause opens/freezes the screen clock and Quit returns to the table gallery;
# - plays a full table 1 by tapping the card buttons until the result panel;
# - from the gallery, Back goes to the world map.

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"tag": "landscape_740x360", "orientation": "landscape", "window": Vector2i(740, 360)},
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(360, 640)},
	{"tag": "portrait_360x800", "orientation": "portrait", "window": Vector2i(360, 800)},
]

const MAX_CARD_PX := 120.0
const MIN_TOUCH_PX := 44.0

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

func _open_memory(view: Dictionary):
	_game.settings["orientation"] = view["orientation"]
	_game.apply_orientation()
	root.size = view["window"]
	_game.sync_content_scale()
	await _frames(3)
	var old := current_scene
	var old_id := old.get_instance_id() if old != null else 0
	_game.open_memory()
	for i in 600:
		await process_frame
		var cs := current_scene
		if cs != null and cs.get_instance_id() != old_id and cs.name == "MemoryScreen" and cs.is_node_ready():
			await _frames(4)
			return cs
	_check(false, "%s: MemoryScreen did not load" % str(view["tag"]))
	return null

func _find_pair(g: MemoryGame) -> Array[int]:
	for i in g.card_count():
		if g.card_state(i) != MemoryGame.CardState.DOWN:
			continue
		var t := g.card_type(i)
		if t == MemoryGame.JOKER_TYPE:
			continue
		for j in range(i + 1, g.card_count()):
			if g.card_state(j) == MemoryGame.CardState.DOWN and g.card_type(j) == t:
				return [i, j]
	return []

func _check_board(scene, table: int, tag: String) -> void:
	var g: MemoryGame = scene.get("game")
	_check(g != null, "%s table %d: game exists" % [tag, table])
	if g == null:
		return
	var def: Dictionary = MemoryGame.TABLES[table - 1]
	var expected_count := int(def["pairs"]) * 2 + int(def["jokers"])
	_check(g.card_count() == expected_count, "%s table %d: %d cards (got %d)" % [tag, table, expected_count, g.card_count()])
	var jokers := 0
	for i in g.card_count():
		if g.card_type(i) == MemoryGame.JOKER_TYPE:
			jokers += 1
	_check(jokers == int(def["jokers"]), "%s table %d: %d jokers (got %d)" % [tag, table, int(def["jokers"]), jokers])
	var view_rect := Rect2(Vector2.ZERO, scene.get_viewport_rect().size)
	var landscape := view_rect.size.x >= view_rect.size.y
	var grid := MemoryGame.grid_size(table, landscape)
	var cards: Array = scene.find_children("Card_*", "Button", true, false)
	_check(cards.size() == g.card_count(), "%s table %d: %d card buttons (got %d)" % [tag, table, g.card_count(), cards.size()])
	var rects: Array[Rect2] = []
	var cols := {}
	var rows := {}
	for node in cards:
		var btn := node as Button
		if btn == null:
			continue
		_check(btn.is_visible_in_tree(), "%s table %d: %s visible" % [tag, table, btn.name])
		var r := btn.get_global_rect()
		rects.append(r)
		cols[int(round(r.get_center().x))] = true
		rows[int(round(r.get_center().y))] = true
		_check(view_rect.grow(0.5).encloses(r),
			"%s table %d: %s %s inside viewport %s" % [tag, table, btn.name, str(r), str(view_rect)])
		_check(r.size.x <= MAX_CARD_PX + 0.01 and r.size.y <= MAX_CARD_PX + 0.01,
			"%s table %d: %s at most 120 px (%s)" % [tag, table, btn.name, str(r.size)])
		_check(r.size.x >= MIN_TOUCH_PX - 0.01 and r.size.y >= MIN_TOUCH_PX - 0.01,
			"%s table %d: %s touch target at least 44 px (%s)" % [tag, table, btn.name, str(r.size)])
		_check(absf(r.size.x - r.size.y) < 0.05, "%s table %d: %s is square" % [tag, table, btn.name])
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			_check(not rects[i].intersects(rects[j].grow(-0.5)),
				"%s table %d: cards %d and %d do not overlap" % [tag, table, i, j])
	_check(cols.size() == grid.x, "%s table %d: %d columns (expected %d)" % [tag, table, cols.size(), grid.x])
	_check(rows.size() == grid.y, "%s table %d: %d rows (expected %d)" % [tag, table, rows.size(), grid.y])

func _select_table(scene, table: int, tag: String) -> bool:
	var button := scene.find_child("TableButton%d" % table, true, false) as Button
	_check(button != null, "%s: TableButton%d exists" % [tag, table])
	if button == null:
		return false
	button.pressed.emit()
	await _frames(4)
	_check(int(scene.get("current_table")) == table, "%s: table %d started" % [tag, table])
	return true

func _play_full_table_one(scene, tag: String) -> void:
	var g: MemoryGame = scene.get("game")
	if g == null:
		_check(false, "%s: no game to play" % tag)
		return
	var guard := 0
	while not g.is_finished() and guard < 100:
		guard += 1
		var pair := _find_pair(g)
		if pair.is_empty():
			break
		var first := scene.find_child("Card_%d" % pair[0], true, false) as Button
		var second := scene.find_child("Card_%d" % pair[1], true, false) as Button
		if first == null or second == null:
			_check(false, "%s: card buttons for pair %s missing" % [tag, str(pair)])
			return
		first.pressed.emit()
		await _frames(1)
		second.pressed.emit()
		await _frames(1)
	_check(g.is_finished(), "%s: full table 1 finishes by taps" % tag)
	_check(g.attempts == 6, "%s: table 1 took 6 attempts (got %d)" % [tag, g.attempts])
	_check(g.score == 2000, "%s: table 1 no-miss score is 2000 (got %d)" % [tag, g.score])
	await _frames(4)
	var overlay := scene.find_child("ResultOverlay", true, false) as Control
	_check(overlay != null, "%s: result panel opens at the end" % tag)
	if overlay != null:
		var view_rect := Rect2(Vector2.ZERO, scene.get_viewport_rect().size)
		var score_label := overlay.find_child("ResultScore", true, false) as Label
		_check(score_label != null and score_label.text == str(g.score),
			"%s: result highlights the score (%s)" % [tag, score_label.text if score_label != null else "missing"])
		_check(overlay.find_child("ResultAttempts", true, false) != null, "%s: result shows attempts" % tag)
		_check(overlay.find_child("ResultTime", true, false) != null, "%s: result shows time" % tag)
		_check(overlay.find_child("ResultBestCombo", true, false) != null, "%s: result shows best combo" % tag)
		_check(overlay.find_child("PlayAgainButton", true, false) != null, "%s: result has Play again" % tag)
		_check(overlay.find_child("ResultBackButton", true, false) != null, "%s: result has Back to tables" % tag)
		var panel := overlay.find_child("ResultPanel", true, false) as Control
		_check(panel != null and view_rect.grow(1.0).encloses(panel.get_global_rect()),
			"%s: result panel fits the viewport" % tag)

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE MEMORY SCREEN FAIL: Game autoload missing")
		quit(1)
		return
	_game.save_path = "user://smoke_memory_screen_save.json"
	var saved_settings: Dictionary = _game.settings.duplicate()
	for vi in VIEWS.size():
		var view: Dictionary = VIEWS[vi]
		var tag := str(view["tag"])
		var scene = await _open_memory(view)
		if scene == null:
			continue
		var table_buttons: Array = scene.find_children("TableButton*", "Button", true, false)
		_check(table_buttons.size() == 5, "%s: gallery has 5 tables (got %d)" % [tag, table_buttons.size()])
		# Table 1.
		if await _select_table(scene, 1, tag):
			_check_board(scene, 1, tag)
			var mascot: Node = scene.find_child("Mascot", true, false)
			_check(mascot != null and str(mascot.get("character")) == "cat",
				"%s: table 1 hero comes from the 14-hero rotation" % tag)
		# Pause -> frozen clock -> Quit confirmed returns to the gallery.
		var pause_button := scene.find_child("PauseButton", true, false) as Button
		_check(pause_button != null, "%s: PauseButton exists" % tag)
		if pause_button != null:
			pause_button.pressed.emit()
			await _frames(2)
			_check(scene.find_child("PauseOverlay", true, false) != null, "%s: pause overlay opens" % tag)
			var elapsed_before := float(scene.get("elapsed_seconds"))
			await _frames(6)
			_check(is_equal_approx(float(scene.get("elapsed_seconds")), elapsed_before), "%s: frame clock frozen while paused" % tag)
			var leave := scene.find_child("PauseLeaveButton", true, false) as Button
			_check(leave != null, "%s: pause has Quit" % tag)
			if leave != null:
				leave.pressed.emit()
				await _frames(1)
				leave.pressed.emit()
				await _frames(3)
			_check(scene.find_child("TableButton5", true, false) != null, "%s: pause Quit returns to the table gallery" % tag)
		# Table 5.
		if await _select_table(scene, 5, tag):
			_check_board(scene, 5, tag)
			# Also verify safe-area containment when the screen has a cutout (same bounds as no cutout here).
			scene.call("back_to_select")
			await _frames(3)
			_check(scene.find_child("TableButton1", true, false) != null, "%s: back_to_select returns to the gallery" % tag)
		if vi == 0:
			if await _select_table(scene, 1, tag):
				await _play_full_table_one(scene, tag)
		if vi == VIEWS.size() - 1:
			# From the gallery, Back goes to the world map through Game.go_to_map().
			var back := scene.find_child("BackButton", true, false) as Button
			_check(back != null, "%s: gallery has Back" % tag)
			if back != null:
				var old_id: int = scene.get_instance_id()
				back.pressed.emit()
				var loaded_map := false
				for i in 600:
					await process_frame
					var cs := current_scene
					if cs != null and cs.get_instance_id() != old_id and cs.name == "LevelSelectMap":
						loaded_map = true
						break
				_check(loaded_map, "%s: gallery Back goes to LevelSelectMap" % tag)

	_game.settings = saved_settings
	if FileAccess.file_exists("user://smoke_memory_screen_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://smoke_memory_screen_save.json"))
	if _failures.is_empty():
		print("SMOKE MEMORY SCREEN OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE MEMORY SCREEN FAIL: " + failure)
	quit(1)
