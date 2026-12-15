extends SceneTree

# Hero Card Collection smoke test (F6c), driven through the real scenes:
# - the main-menu button shows the "unseen" dot and opens the Collection;
# - 30 Hero Cards are shown in pages of 15 (5x3 landscape / 3x5 portrait), with lateral arrows,
#   page indicator and keyboard/gamepad-focusable buttons; page 2 only exists with 30 cards;
# - earned / locked / padlocked / "New" states; tapping an earned card opens it with name + lore
#   and marks it seen (saved); highlight opens the right page and pulses; Back honours
#   Game.collection_return; the layout fits the 4 capture resolutions.
# Saves go to a throwaway user:// file and the real save is verified byte-for-byte at the end.

const STEP_TIMEOUT_MS := 20000
const THROWAWAY_SAVE := "user://smoke_collection_save.json"
const VIEWS := [
	{"tag": "landscape_640x360", "orientation": "landscape", "size": Vector2i(640, 360)},
	{"tag": "landscape_740x360", "orientation": "landscape", "size": Vector2i(740, 360)},
	{"tag": "portrait_360x640", "orientation": "portrait", "size": Vector2i(360, 640)},
	{"tag": "portrait_360x800", "orientation": "portrait", "size": Vector2i(360, 800)},
]

var _failures: Array[String] = []
var _save_before: Dictionary
var _game

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_save_before = _snapshot_save()
	_game = root.get_node_or_null("Game")
	if _game == null:
		_fail("Game autoload not available")
	else:
		_game.save_path = THROWAWAY_SAVE
		_remove_throwaway_save()
		await _scenario()
	_finish()

func _fresh_progress() -> void:
	_game.progress = ProgressManager.new()
	# L1 won with 3 stars (card earned, unseen), L2 with 2 stars (no card). L3 is reachable.
	_game.progress.record_victory("1", 3, [])
	_game.progress.grant_hero_card("1", 3, LevelLoader.hero_card_for_level("1"))
	_game.progress.record_victory("2", 2, [])

func _set_view(view: Dictionary) -> void:
	_game.settings["orientation"] = view["orientation"]
	_game.apply_orientation()
	root.size = view["size"]
	_game.sync_content_scale()
	await _frames(4)

func _scenario() -> void:
	_game.set_locale("pt")
	_fresh_progress()
	var total := LevelLoader.hero_cards_by_level().size()
	_check(total == 30, "30 Levels define a hero_card (got %d)" % total)

	# --- main menu button + unseen dot -------------------------------------------------
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/main.tscn")
	var menu = await _wait_scene("MainMenu", "PlayButton")
	if menu == null:
		return
	var button := menu.find_child("CollectionButton", true, false) as BaseButton
	_check(button != null, "menu has a CollectionButton")
	var dot := menu.find_child("UnseenBadge", true, false) as Control
	_check(dot != null and dot.visible, "unseen dot is visible while a card is unseen")
	if button != null:
		_check(button.size.x >= 30.0 and button.size.y >= 30.0, "collection button keeps a usable touch size")
		var view_rect := Rect2(Vector2.ZERO, menu.get_viewport_rect().size)
		_check(view_rect.encloses(Rect2(button.global_position, button.size)), "collection button is on screen")
		button.pressed.emit()
	var screen = await _wait_scene("CollectionScreen", "CollectionGrid")
	if screen == null:
		return

	# --- page 1: 15 slots, same 5x3 landscape grid, cards and states --------------------
	await _set_view(VIEWS[0])
	var grid := screen.find_child("CollectionGrid", true, false) as GridContainer
	_check(grid != null and grid.get_child_count() == 15, "page 1 has 15 slots (got %d)" % (grid.get_child_count() if grid != null else -1))
	_check(grid != null and grid.columns == 5, "landscape grid has 5 columns")
	_check(screen.page_count() == 2, "30 cards make 2 pages")
	_check(screen.current_page() == 0, "starts on page 1")
	_check(_count_text(screen, "CollectionCount") == "1/30",
		"counter shows 1/30 (got %s)" % _count_text(screen, "CollectionCount"))
	_check(screen.find_child("Slot_l15_finale", true, false) != null, "page 1 ends at l15")
	_check(screen.find_child("Slot_l16_owl", true, false) == null, "l16 is not on page 1")
	var l1 := screen.find_child("Slot_l01_cat", true, false) as Control
	var l2 := screen.find_child("Slot_l02_wolf_ranger", true, false) as Control
	var l3 := screen.find_child("Slot_l03_boar", true, false) as Control
	var l4 := screen.find_child("Slot_l04_mouse", true, false) as Control
	if l1 == null or l2 == null or l3 == null or l4 == null:
		_fail("expected slots are missing")
		return
	_check(str(l1.get_meta("state")) == "earned", "L1 slot is earned")
	_check(l1.find_child("NewBadge", true, false) != null, "unseen earned card shows the New badge")
	_check(l1.custom_minimum_size.x >= 56.0, "slot keeps the minimum touch width")
	_check(str(l2.get_meta("state")) == "locked", "L2 (2 stars, no card) is locked")
	var l2_stars := l2.find_child("StarsRow", true, false)
	var l2_filled := 0
	if l2_stars != null:
		for star in l2_stars.get_children():
			if bool(star.get_meta("filled", false)):
				l2_filled += 1
	_check(l2_stars != null and l2_stars.get_child_count() == 3 and int(l2_stars.get_meta("stars")) == 2 and l2_filled == 2, "locked slot shows the Level's current stars (2 of 3 star textures filled)")
	_check(l2.find_child("LevelLabel", true, false) != null and (l2.find_child("LevelLabel", true, false) as Label).text == "%s 2" % Localizer.t("level"), "locked slot names its Level")
	_check(l2.find_child("NewBadge", true, false) == null, "locked slot has no New badge")
	_check(str(l3.get_meta("state")) == "locked" and l3.find_child("LockMark", true, false) == null, "L3 is reachable: stars, not padlock")
	_check(str(l4.get_meta("state")) == "level_locked" and l4.find_child("LockMark", true, false) != null, "L4 is not unlocked: padlock only")
	_check(l4.find_child("StarsRow", true, false) == null and l4.find_child("StarsLabel", true, false) == null, "padlocked slot hides the stars")
	var scroll := screen.find_child("CollectionScroll", true, false) as ScrollContainer
	_check(scroll != null, "grid lives in a scroll container")

	# --- page navigation (touch buttons + focus) ---------------------------------------
	var prev := screen.find_child("PagePrevButton", true, false) as Button
	var next := screen.find_child("PageNextButton", true, false) as Button
	var indicator := screen.find_child("PageIndicator", true, false) as Label
	_check(prev != null and prev.visible and prev.disabled, "page 1: previous arrow is disabled")
	_check(next != null and next.visible and not next.disabled, "page 1: next arrow is enabled")
	_check(prev != null and prev.focus_mode == Control.FOCUS_NONE, "disabled arrow is skipped by focus")
	_check(next != null and next.focus_mode == Control.FOCUS_ALL, "next arrow can take focus")
	_check(indicator != null and indicator.visible and indicator.text == "1/2", "page indicator reads 1/2 (got %s)" % (indicator.text if indicator != null else "missing"))
	if next != null:
		next.grab_focus()
		await _frames(2)
		next.pressed.emit()
		await _frames(4)
	grid = screen.find_child("CollectionGrid", true, false) as GridContainer
	_check(screen.current_page() == 1, "next opens page 2")
	_check(grid != null and grid.get_child_count() == 15 and grid.columns == 5, "page 2 has 15 slots in 5 columns")
	_check(screen.find_child("Slot_l16_owl", true, false) != null, "page 2 starts at l16")
	_check(screen.find_child("Slot_l30_wolf_knight", true, false) != null, "page 2 ends at l30")
	_check(screen.find_child("Slot_l01_cat", true, false) == null, "page 1 slots are gone on page 2")
	prev = screen.find_child("PagePrevButton", true, false) as Button
	next = screen.find_child("PageNextButton", true, false) as Button
	indicator = screen.find_child("PageIndicator", true, false) as Label
	_check(prev != null and prev.visible and not prev.disabled and prev.focus_mode == Control.FOCUS_ALL, "page 2: previous arrow enabled and focusable")
	_check(next != null and next.visible and next.disabled and next.focus_mode == Control.FOCUS_NONE, "page 2: next arrow disabled")
	_check(indicator != null and indicator.text == "2/2", "page indicator reads 2/2 (got %s)" % (indicator.text if indicator != null else "missing"))
	if prev != null:
		prev.pressed.emit()
		await _frames(4)
	_check(screen.current_page() == 0 and screen.find_child("Slot_l01_cat", true, false) != null, "previous returns to page 1")

	# --- enlarge marks seen --------------------------------------------------------------
	_check(not _game.progress.is_card_seen("l01_cat"), "card starts unseen")
	var l1_again := screen.find_child("Slot_l01_cat", true, false) as Control
	if l1_again != null:
		l1_again.pressed.emit()
	await _frames(3)
	var detail := screen.find_child("CardDetail", true, false) as Control
	_check(detail != null, "tapping an earned card opens the detail view")
	var detail_name := screen.find_child("DetailName", true, false) as Label
	var detail_lore := screen.find_child("DetailLore", true, false) as Label
	_check(detail_name != null and detail_name.text == Localizer.t("hero_card_l01_cat_name") and detail_name.text != "", "detail shows the Hero name")
	_check(detail_lore != null and detail_lore.text == Localizer.t("hero_card_l01_cat_lore") and detail_lore.text != "", "detail shows the lore")
	_check(_game.progress.is_card_seen("l01_cat"), "opening the card marks it seen")
	_check(l1_again != null and l1_again.find_child("NewBadge", true, false) == null, "the New badge disappears once seen")
	_check(_saved_seen("l01_cat"), "seen state was saved")
	var l2_again := screen.find_child("Slot_l02_wolf_ranger", true, false) as Control
	if l2_again != null:
		l2_again.pressed.emit()
	await _frames(1)
	_check(screen.find_child("CardDetail", true, false) == detail, "locked slots do not open a detail view")
	var close := screen.find_child("DetailClose", true, false) as BaseButton
	if close != null:
		close.pressed.emit()
	await _frames(3)
	_check(screen.find_child("CardDetail", true, false) == null, "Close dismisses the detail view")

	# --- 4 capture resolutions: grid, arrows and page 2 fit, never overlap --------------
	for view in VIEWS:
		var tag := str(view["tag"])
		await _set_view(view)
		var vp_rect := Rect2(Vector2.ZERO, screen.get_viewport_rect().size)
		var landscape := vp_rect.size.x >= vp_rect.size.y
		var g := screen.find_child("CollectionGrid", true, false) as GridContainer
		_check(g != null and g.get_child_count() == 15, "%s: 15 slots on the page" % tag)
		_check(g != null and g.columns == (5 if landscape else 3), "%s: expected column count" % tag)
		var slots: Array[Control] = []
		for child in g.get_children():
			slots.append(child as Control)
		var page_slot := screen.find_child("Slot_l01_cat", true, false) as Control
		_check(page_slot != null and page_slot.custom_minimum_size.x >= 56.0, "%s: slot width >= 56" % tag)
		var p := screen.find_child("PagePrevButton", true, false) as Button
		var n := screen.find_child("PageNextButton", true, false) as Button
		var ind := screen.find_child("PageIndicator", true, false) as Control
		_check(p != null and p.visible and p.size.x >= 44.0 and p.size.y >= 44.0, "%s: previous arrow touch target" % tag)
		_check(n != null and n.visible and n.size.x >= 44.0 and n.size.y >= 44.0, "%s: next arrow touch target" % tag)
		for control in [p, n, ind]:
			if control != null:
				_check(vp_rect.grow(0.5).encloses(control.get_global_rect()), "%s: page control inside viewport (%s)" % [tag, control.name])
		if p != null and n != null:
			for slot in slots:
				if slot == null:
					continue
				var sr := slot.get_global_rect()
				_check(not sr.intersects(p.get_global_rect()) and not sr.intersects(n.get_global_rect()),
					"%s: arrows do not cover %s" % [tag, slot.name])
		# Page 2 also fits at this resolution.
		screen.go_to_page(1)
		await _frames(2)
		var g2 := screen.find_child("CollectionGrid", true, false) as GridContainer
		_check(g2 != null and g2.get_child_count() == 15, "%s: page 2 has 15 slots" % tag)
		var l16 := screen.find_child("Slot_l16_owl", true, false) as Control
		_check(l16 != null and l16.custom_minimum_size.x >= 56.0, "%s: page 2 slot fits" % tag)
		screen.go_to_page(0)
		await _frames(2)

	# --- highlight on page 2 ------------------------------------------------------------
	_game.progress.record_victory("16", 3, [])
	_game.progress.grant_hero_card("16", 3, LevelLoader.hero_card_for_level("16"))
	await _set_view(VIEWS[0])
	_game.open_collection("l16_owl", "levels")
	screen = await _wait_scene("CollectionScreen", "CollectionGrid")
	if screen == null:
		return
	await _frames(6)
	var p2_indicator := screen.find_child("PageIndicator", true, false) as Label
	_check(screen.current_page() == 1, "highlight opens on page 2")
	_check(p2_indicator != null and p2_indicator.text == "2/2", "highlight page shows 2/2")
	var highlighted := screen.find_child("Slot_l16_owl", true, false) as Control
	_check(highlighted != null and highlighted.find_child("HighlightGlow", true, false) != null, "the requested page-2 card is highlighted")
	_check(str(_game.collection_highlight) == "", "highlight request is consumed")
	var back := screen.find_child("BackButton", true, false) as BaseButton
	_check(back != null, "collection has a Back button")
	if back != null:
		back.pressed.emit()
	var map = await _wait_scene("LevelSelectMap", "MapViewport")
	_check(map != null, "Back with collection_return=levels opens the Level list")

	# --- highlight on page 1 after being on page 2 --------------------------------------
	_game.open_collection("l01_cat", "levels")
	screen = await _wait_scene("CollectionScreen", "CollectionGrid")
	if screen != null:
		await _frames(6)
		_check(screen.current_page() == 0, "page-1 highlight opens on page 1")
		_check(screen.find_child("Slot_l01_cat", true, false) != null, "page-1 highlighted slot is present")

	# --- back to the menu ----------------------------------------------------------------
	_game.open_collection("", "menu")
	screen = await _wait_scene("CollectionScreen", "CollectionGrid")
	if screen == null:
		return
	_check(screen.find_child("HighlightGlow", true, false) == null, "no highlight when none is requested")
	back = screen.find_child("BackButton", true, false) as BaseButton
	if back != null:
		back.pressed.emit()
	menu = await _wait_scene("MainMenu", "PlayButton")
	_check(menu != null, "Back with collection_return=menu opens the main menu")
	if menu != null:
		dot = menu.find_child("UnseenBadge", true, false) as Control
		_check(dot != null and dot.visible, "menu dot is back while a card is unseen again")
		for card_id in _game.progress.collection.keys():
			_game.progress.mark_seen(str(card_id))
		menu._build()
		await _frames(3)
		dot = menu.find_child("UnseenBadge", true, false) as Control
		_check(dot != null and not dot.visible, "menu dot hides when every card has been seen")

	# --- empty collection -----------------------------------------------------------------
	_game.progress = ProgressManager.new()
	_game.open_collection()
	screen = await _wait_scene("CollectionScreen", "CollectionGrid")
	if screen != null:
		await _frames(4)
		_check(_count_text(screen, "CollectionCount") == "0/30", "fresh save shows 0/30 (got %s)" % _count_text(screen, "CollectionCount"))
		var first := screen.find_child("Slot_l01_cat", true, false) as Control
		_check(first != null and str(first.get_meta("state")) == "locked", "L1 is reachable but locked on a fresh save")

func _count_text(screen: Node, node_name: String) -> String:
	var label := screen.find_child(node_name, true, false) as Label
	return label.text if label != null else ""

func _saved_seen(card_id: String) -> bool:
	var data := SaveManager.load(THROWAWAY_SAVE)
	var saved_progress = data.get("progress", {}) if data is Dictionary else {}
	var collection = saved_progress.get("collection", {}) if saved_progress is Dictionary else {}
	return collection is Dictionary and collection.has(card_id) and bool(collection[card_id].get("seen", false))

func _wait_scene(scene_name: String, ready_child: String):
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < STEP_TIMEOUT_MS:
		await process_frame
		var scene = current_scene
		if scene != null and scene.name == scene_name and scene.find_child(ready_child, true, false) != null:
			await _frames(3)
			return scene
	_fail("scene %s did not become ready" % scene_name)
	return null

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)

func _snapshot_save() -> Dictionary:
	var path := SaveManager.DEFAULT_PATH
	var exists := FileAccess.file_exists(path)
	var bytes := PackedByteArray()
	if exists:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return {"exists": true, "bytes": bytes, "read_error": FileAccess.get_open_error()}
		bytes = file.get_buffer(file.get_length())
	return {"exists": exists, "bytes": bytes}

func _remove_throwaway_save() -> void:
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _finish() -> void:
	if _game != null:
		_game.save_path = SaveManager.DEFAULT_PATH
	_remove_throwaway_save()
	var save_after := _snapshot_save()
	if _save_before.has("read_error") or save_after.has("read_error"):
		_fail("could not verify save preservation")
	elif _save_before["exists"] != save_after["exists"] or _save_before["bytes"] != save_after["bytes"]:
		_fail("the real save changed during the test")
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
	else:
		for message in _failures:
			printerr("SMOKE FAIL: %s" % message)
		quit(1)
