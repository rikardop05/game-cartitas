extends SceneTree

# Modo Memoria screen smoke (F1c-1 + F1b):
# - opens the scene in the 4 capture resolutions;
# - table gallery: table 2 is locked at first, a tap on it shakes and opens nothing; completed
#   tables show their best score and unlock the next table;
# - starts table 1 and table 5 and checks every card is on screen, inside the view rect, does not
#   overlap another card, is at least 44 px (touch) and at most 120 px;
# - compares the hero (Mascot) rect of Memory with the real Level screen hero rect in each of the 4
#   resolutions (same size and anchoring, 2 px tolerance) and checks no card/hero bubble overlaps it;
# - verifies the grid orientation and the 2 jokers of table 5;
# - pause opens/freezes the screen clock and Quit returns to the table gallery;
# - plays a full table 1 by tapping the card buttons until the result panel, checks the new-record
#   mark, progress/save and the unlock of table 2;
# - from the gallery, Back goes to the world map.

const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"tag": "landscape_740x360", "orientation": "landscape", "window": Vector2i(740, 360)},
	{"tag": "portrait_360x640", "orientation": "portrait", "window": Vector2i(360, 640)},
	{"tag": "portrait_360x800", "orientation": "portrait", "window": Vector2i(360, 800)},
]

const MAX_CARD_PX := 120.0
const MIN_TOUCH_PX := 44.0
const HERO_TOLERANCE_PX := 2.0
const SAVE_PATH := "user://smoke_memory_screen_save.json"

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

func _remove_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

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

# Opens a real Level in the same resolution to capture the reference hero rect (the Memory hero must
# keep the same size and anchoring as the Level screen's Mascot).
func _open_level(view: Dictionary):
	_game.settings["orientation"] = view["orientation"]
	_game.apply_orientation()
	root.size = view["window"]
	_game.sync_content_scale()
	await _frames(3)
	var old := current_scene
	var old_id := old.get_instance_id() if old != null else 0
	_game.start_level("2", false)
	for i in 600:
		await process_frame
		var cs := current_scene
		if cs == null or cs.get_instance_id() == old_id or cs.name != "LevelScreen" or not cs.is_node_ready():
			continue
		if cs.get("controller") == null:
			continue
		for k in 60:
			var mascot := cs.find_child("Mascot", true, false) as Control
			if mascot != null and mascot.visible and mascot.size.x > 1.0:
				return cs
			await process_frame
		return cs
	_check(false, "%s: LevelScreen did not load" % str(view["tag"]))
	return null

func _rect_matches(actual: Rect2, expected: Rect2, tolerance: float) -> bool:
	return absf(actual.position.x - expected.position.x) <= tolerance \
		and absf(actual.position.y - expected.position.y) <= tolerance \
		and absf(actual.size.x - expected.size.x) <= tolerance \
		and absf(actual.size.y - expected.size.y) <= tolerance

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

func _check_board(scene, table: int, tag: String, level_hero_rect: Rect2 = Rect2()) -> void:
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
	var mascot := scene.find_child("Mascot", true, false) as Control
	_check(mascot != null, "%s table %d: Mascot exists" % [tag, table])
	if mascot != null:
		var hero_rect := mascot.get_global_rect()
		_check(hero_rect.size.x > 1.0 and hero_rect.size.y > 1.0,
			"%s table %d: hero has a real box (%s)" % [tag, table, str(hero_rect)])
		if level_hero_rect.size.x > 0.0:
			_check(_rect_matches(hero_rect, level_hero_rect, HERO_TOLERANCE_PX),
				"%s table %d: hero rect %s matches Level hero rect %s (tolerance %.0f px)" % [
					tag, table, str(hero_rect), str(level_hero_rect), HERO_TOLERANCE_PX])
		for i in rects.size():
			_check(not rects[i].intersects(hero_rect.grow(-0.5)),
				"%s table %d: card %d %s does not overlap the hero %s" % [tag, table, i, str(rects[i]), str(hero_rect)])
		var bubble := Rect2()
		if mascot.has_method("bubble_global_rect"):
			bubble = mascot.call("bubble_global_rect")
		var bubble_label := mascot.find_child("BubbleText", true, false) as Label
		_check(bubble_label != null and bubble_label.get_theme_constant("outline_size") == 0,
			"%s table %d: the bubble text has no outline (like the Level's)" % [tag, table])
		if bubble.has_area():
			for i in rects.size():
				_check(not rects[i].intersects(bubble.grow(-0.5)),
					"%s table %d: card %d %s does not overlap the hero bubble %s" % [tag, table, i, str(rects[i]), str(bubble)])
			# F7f: the bubble never covers a HUD plate.
			for plate_name in ["BackButton", "PauseButton", "TableBadge", "ScoreCell", "TimeCell"]:
				var plate := scene.find_child(plate_name, true, false) as Control
				if plate == null or not plate.visible:
					continue
				_check(not bubble.grow(-0.5).intersects(plate.get_global_rect()),
					"%s table %d: hero bubble %s does not cover %s %s" % [tag, table, str(bubble), plate_name, str(plate.get_global_rect())])

# F7: a matching pair plays the combo burst flipbook (the Level's Clearing Zone sheet), not the
# old blue match burst.
func _check_memory_burst(scene, tag: String) -> void:
	var burst := scene.find_child("ComboBurst", true, false) as TextureRect
	_check(burst != null, "%s: a matching pair spawns the combo burst" % tag)
	if burst == null:
		return
	var atlas := burst.texture as AtlasTexture
	var sheet := UiHelpers.hires_texture("res://assets/ui/fx/combo_burst/combo_burst.png")
	_check(atlas != null and atlas.atlas == sheet, "%s: the memory burst draws the combo sheet" % tag)
	_check(burst.size.x > 40.0, "%s: the memory burst has a real size (%s)" % [tag, str(burst.size)])
	if atlas != null:
		var region_before := atlas.region
		await create_timer(0.2).timeout
		_check(atlas.region != region_before, "%s: the memory burst steps through the frames" % tag)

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
		if guard == 1:
			await _check_memory_burst(scene, tag)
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
		var new_record := overlay.find_child("ResultNewRecord", true, false) as Label
		_check(new_record != null and new_record.text == Localizer.t("result_new_record"),
			"%s: first finish shows the new record mark" % tag)
		_check(overlay.find_child("ResultAttempts", true, false) != null, "%s: result shows attempts" % tag)
		_check(overlay.find_child("ResultTime", true, false) != null, "%s: result shows time" % tag)
		_check(overlay.find_child("ResultBestCombo", true, false) != null, "%s: result shows best combo" % tag)
		_check(overlay.find_child("PlayAgainButton", true, false) != null, "%s: result has Play again" % tag)
		_check(overlay.find_child("ResultBackButton", true, false) != null, "%s: result has Back to tables" % tag)
		var panel := overlay.find_child("ResultPanel", true, false) as Control
		_check(panel != null and view_rect.grow(1.0).encloses(panel.get_global_rect()),
			"%s: result panel fits the viewport" % tag)

# F7d: the painted Memory UI (title plate, table panels, lock inside the rim).
func _check_painted_ui(scene, tag: String) -> void:
	var title := scene.find_child("Title", true, false) as Label
	var title_plate := scene.find_child("title_plate", true, false) as NinePatchRect
	_check(title != null and title_plate != null and title_plate.texture != null,
		"%s: the Memory title sits on its painted plate" % tag)
	if title != null and title_plate != null:
		_check(title_plate.get_global_rect().grow(0.5).encloses(title.get_global_rect()),
			"%s: the title plate encloses the title" % tag)
	for entry in [["TableButton1", "table_panel"], ["TableButton2", "table_panel_locked"]]:
		var button := scene.find_child(str(entry[0]), true, false) as Button
		var panel: NinePatchRect = button.find_child(str(entry[1]), true, false) as NinePatchRect if button != null else null
		_check(panel != null and panel.texture != null, "%s: %s draws %s" % [tag, entry[0], entry[1]])
		if button != null and panel != null:
			_check(panel.get_global_rect().grow(0.5).encloses(button.get_global_rect().grow(-0.5)),
				"%s: %s fills its button" % [tag, entry[1]])
	var locked := scene.find_child("TableButton2", true, false) as Button
	var lock: Control = locked.find_child("Lock", true, false) as Control if locked != null else null
	_check(lock != null and locked.get_global_rect().grow(0.5).encloses(lock.get_global_rect()),
		"%s: the lock stays inside the locked panel" % tag)

# F7d: the HUD plates of a match (badge seal and the two stat plates).
func _check_game_plates(scene, tag: String) -> void:
	var badge := scene.find_child("TableBadge", true, false) as Control
	var badge_plate: NinePatchRect = badge.find_child("level_badge", true, false) as NinePatchRect if badge != null else null
	_check(badge_plate != null and badge_plate.texture != null, "%s: the table badge draws its painted seal" % tag)
	for cell_name in ["ScoreCell", "TimeCell"]:
		var cell := scene.find_child(str(cell_name), true, false) as Control
		var plate: NinePatchRect = cell.find_child("hud_stat_plate", true, false) as NinePatchRect if cell != null else null
		_check(plate != null and plate.texture != null, "%s: %s draws the stone stat plate" % [tag, cell_name])

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE MEMORY SCREEN FAIL: Game autoload missing")
		quit(1)
		return
	_game.save_path = SAVE_PATH
	var saved_settings: Dictionary = _game.settings.duplicate()
	for vi in VIEWS.size():
		var view: Dictionary = VIEWS[vi]
		var tag := str(view["tag"])
		_remove_save()
		_game.progress = ProgressManager.new()
		# Reference hero rect from the real Level screen at this resolution.
		var level_scene = await _open_level(view)
		var level_hero_rect := Rect2()
		if level_scene != null:
			var level_mascot := level_scene.find_child("Mascot", true, false) as Control
			_check(level_mascot != null, "%s: Level Mascot exists" % tag)
			if level_mascot != null:
				level_hero_rect = level_mascot.get_global_rect()
			_check(level_hero_rect.size.x > 1.0 and level_hero_rect.size.y > 1.0,
				"%s: Level hero rect captured (%s)" % [tag, str(level_hero_rect)])
		var scene = await _open_memory(view)
		if scene == null:
			continue
		var table_buttons: Array = scene.find_children("TableButton*", "Button", true, false)
		_check(table_buttons.size() == 5, "%s: gallery has 5 tables (got %d)" % [tag, table_buttons.size()])
		_check_painted_ui(scene, tag)
		# Locked table 2: lock mark, tap shakes and opens nothing.
		var table2 := scene.find_child("TableButton2", true, false) as Button
		_check(table2 != null and bool(table2.get_meta("locked", false)), "%s: table 2 starts locked" % tag)
		_check(table2 != null and table2.find_child("Lock", true, false) != null, "%s: locked table shows a lock" % tag)
		if table2 != null:
			table2.pressed.emit()
			await _frames(2)
			_check(scene.get("game") == null and int(scene.get("current_table")) == 0,
				"%s: tapping a locked table opens nothing" % tag)
		# Table 1.
		if await _select_table(scene, 1, tag):
			_check_board(scene, 1, tag, level_hero_rect)
			_check_game_plates(scene, tag)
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
			var pause_panel := scene.find_child("PausePanel", true, false) as Control
			var pause_art := pause_panel.find_child("SettingsPanelArt", true, false) as TextureRect if pause_panel != null else null
			_check(pause_art != null and pause_art.texture == UiHelpers.hires_texture(UiHelpers.OPTIONS_PANEL_ART),
				"%s: the Memory pause uses the Level's stone panel" % tag)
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
		if vi == 0:
			# Full table 1 by taps: result, new record, save and table 2 unlock.
			if await _select_table(scene, 1, tag):
				await _play_full_table_one(scene, tag)
				_check(_game.progress.memory_completed(1), "%s: finishing table 1 marks it completed" % tag)
				var best: Dictionary = _game.progress.memory_best(1)
				_check(int(best.get("best_score", 0)) == 2000, "%s: best score recorded (got %d)" % [tag, int(best.get("best_score", 0))])
				_check(int(best.get("best_attempts", 0)) == 6, "%s: best attempts recorded" % tag)
				_check(FileAccess.file_exists(SAVE_PATH), "%s: finishing saves the profile" % tag)
				var saved = SaveManager.load(SAVE_PATH)
				_check(int(saved.get("version", 0)) == 3, "%s: save stamped v3" % tag)
				var saved_memory: Dictionary = saved.get("progress", {}).get("memory", {})
				_check(int(saved_memory.get("1", {}).get("best_score", -1)) == 2000, "%s: memory record on disk" % tag)
				var back := scene.find_child("ResultBackButton", true, false) as Button
				_check(back != null, "%s: result has Back to tables button" % tag)
				if back != null:
					back.pressed.emit()
					await _frames(3)
				_check(scene.find_child("TableButton1", true, false) != null, "%s: Back to tables returns to the gallery" % tag)
				var table1_after := scene.find_child("TableButton1", true, false) as Button
				if table1_after != null:
					var rec_label := table1_after.find_child("Label", true, false) as Label
					_check(rec_label != null and rec_label.text == Localizer.t("endless_best") % 2000,
						"%s: gallery shows the table record (%s)" % [tag, rec_label.text if rec_label != null else "missing"])
				var table2_after := scene.find_child("TableButton2", true, false) as Button
				var table3_after := scene.find_child("TableButton3", true, false) as Button
				_check(table2_after != null and not bool(table2_after.get_meta("locked", false)),
					"%s: completing table 1 unlocks table 2" % tag)
				_check(table3_after != null and bool(table3_after.get_meta("locked", false)),
					"%s: table 3 stays locked" % tag)
		# Unlock through table 5 for the layout check, rebuild the gallery and start table 5.
		if scene.get("game") != null:
			scene.call("back_to_select")
			await _frames(3)
		for table_number in range(1, 5):
			if not _game.progress.memory_completed(table_number):
				_game.progress.record_memory_result(table_number, 100 * table_number, table_number, float(table_number))
		scene.call("back_to_select")
		await _frames(3)
		var table5 := scene.find_child("TableButton5", true, false) as Button
		_check(table5 != null and not bool(table5.get_meta("locked", false)), "%s: table 5 unlocked after 1..4" % tag)
		if await _select_table(scene, 5, tag):
			_check_board(scene, 5, tag, level_hero_rect)
			scene.call("back_to_select")
			await _frames(3)
			_check(scene.find_child("TableButton1", true, false) != null, "%s: back_to_select returns to the gallery" % tag)
		if vi == VIEWS.size() - 1:
			# From the gallery, Back goes to the world map through Game.go_to_map().
			var back_gallery := scene.find_child("BackButton", true, false) as Button
			_check(back_gallery != null, "%s: gallery has Back" % tag)
			if back_gallery != null:
				var old_id: int = scene.get_instance_id()
				back_gallery.pressed.emit()
				var loaded_map := false
				for i in 600:
					await process_frame
					var cs := current_scene
					if cs != null and cs.get_instance_id() != old_id and cs.name == "LevelSelectMap":
						loaded_map = true
						break
				_check(loaded_map, "%s: gallery Back goes to LevelSelectMap" % tag)

	_remove_save()
	_game.settings = saved_settings
	if _failures.is_empty():
		print("SMOKE MEMORY SCREEN OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE MEMORY SCREEN FAIL: " + failure)
	quit(1)
