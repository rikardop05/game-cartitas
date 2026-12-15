extends SceneTree

# F6c final art 2 smoke:
# - Collection header shows both final-art entries; final_art_2 is locked with N/30 and its
#   placeholder (darkened art 1 + number 2 badge) while final_art_2.png is pending;
# - with 30 medals final_art_2 is unlocked and opens its full-screen view;
# - FinalArtReveal shows final_art_2 when art 1 was already shown (old save does not repeat art 1),
#   marks it shown/saved and never replays; with only 15 medals and art 1 shown nothing replays.

const SAVE := "user://smoke_final_art_2_save.json"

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
	for suffix in ["", ".tmp", ".bak"]:
		var p: String = SAVE + suffix
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _card_ids() -> Array[String]:
	var by_level := LevelLoader.hero_cards_by_level()
	var ids: Array = by_level.keys()
	ids.sort_custom(func(a, b): return int(a) < int(b))
	var out: Array[String] = []
	for id in ids:
		out.append(str(id))
	return out

func _make_progress(medals: int) -> ProgressManager:
	var p := ProgressManager.new()
	var ids := _card_ids()
	for i in mini(medals, ids.size()):
		var level_id := ids[i]
		var card := LevelLoader.hero_card_for_level(level_id)
		p.record_victory(level_id, 3, [])
		p.grant_hero_card(level_id, 3, card)
		p.grant_medal(level_id, 3, card)
		p.mark_seen(str(card.get("id", "")))
	return p

func _open_collection():
	_game.collection_highlight = ""
	_game.collection_return = "menu"
	change_scene_to_file("res://scenes/collection.tscn")
	for i in 300:
		await process_frame
		var cs := current_scene
		if cs != null and cs.name == "CollectionScreen" and cs.find_child("CollectionGrid", true, false) != null:
			await _frames(10)
			return cs
	_check(false, "CollectionScreen did not open")
	return null

func _entries(scene: Node) -> Array:
	var out: Array = []
	for node in scene.find_children("FinalArtEntry*", "Button", true, false):
		var btn := node as Button
		if btn != null:
			out.append(btn)
	return out

func _entry_for(scene: Node, art_id: String) -> Button:
	for btn in _entries(scene):
		if str(btn.get_meta("id", "")) == art_id:
			return btn
	return null

func _reveal_in(scene: Node) -> FinalArtReveal:
	if scene == null:
		return null
	for node in scene.find_children("FinalArtReveal*", "", true, false):
		if node is FinalArtReveal and not node.is_queued_for_deletion():
			return node
	return null

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE FINAL ART 2 FAIL: Game autoload missing")
		quit(1)
		return
	_game.save_path = SAVE
	_remove_save()
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	var rules := FinalArtReveal.final_art_rules()
	_check(rules.size() == 2, "rewards.json exposes 2 final-art rules (got %d)" % rules.size())
	var rule1 := FinalArtReveal.rule_by_id("final_art_1")
	var rule2 := FinalArtReveal.rule_by_id("final_art_2")
	_check(not rule1.is_empty() and int(rule1.get("medals_required", 0)) == 15, "final_art_1 requires 15 medals")
	_check(not rule2.is_empty() and int(rule2.get("medals_required", 0)) == 30, "final_art_2 requires 30 medals")
	_check(FinalArtReveal.art_is_placeholder(rule2) == not ResourceLoader.exists(str(rule2.get("art", ""))),
		"final_art_2 placeholder matches the missing art file")
	var art2_missing := FinalArtReveal.art_is_placeholder(rule2)
	_game.settings["orientation"] = "portrait"
	_game.apply_orientation()
	root.size = Vector2i(360, 800)
	_game.sync_content_scale()

	# --- 1) locked art 2 with 7 medals: two entries, N/30, placeholder badge ---------------
	var p := _make_progress(7)
	p.mark_final_art_shown("final_art_1")
	_game.progress = p
	var scene = await _open_collection()
	if scene == null:
		return
	_check(_entries(scene).size() == 2, "header shows both final-art entries (got %d)" % _entries(scene).size())
	var entry1 := _entry_for(scene, "final_art_1")
	var entry2 := _entry_for(scene, "final_art_2")
	_check(entry1 != null and str(entry1.get_meta("state")) == "unlocked", "art 1 is unlocked at 7 medals (already shown)")
	_check(entry2 != null and str(entry2.get_meta("state")) == "locked", "art 2 is locked at 7 medals")
	if entry2 != null:
		var progress := entry2.find_child("FinalArtProgress", true, false) as Label
		var expect: String = Localizer.t("final_art_progress") % [7, 30]
		_check(progress != null and str(progress.get_meta("text_one_line", "")) == expect,
			"art 2 locked text is N/30 (%s)" % (str(progress.get_meta("text_one_line", "")) if progress != null else "missing"))
		if art2_missing:
			_check(entry2.find_child("FinalArtPlaceholderBadge", true, false) != null,
				"locked art 2 shows the placeholder number badge")
			var thumb := entry2.find_child("FinalArtThumb", true, false) as TextureRect
			_check(thumb != null and thumb.texture != null and thumb.modulate != Color.WHITE,
				"locked art 2 uses the darkened art-1 placeholder")
		var before_views: int = scene.find_children("FinalArtView*", "", true, false).size()
		entry2.pressed.emit()
		await _frames(3)
		_check(scene.find_children("FinalArtView*", "", true, false).size() == before_views,
			"locked art 2 does not open the full screen")
	scene.queue_free()
	await _frames(2)

	# --- 2) unlocked art 2 at 30 medals: full-screen placeholder ---------------------------
	p = _make_progress(30)
	p.mark_final_art_shown("final_art_1")
	p.mark_final_art_shown("final_art_2")
	_game.progress = p
	scene = await _open_collection()
	if scene == null:
		return
	entry2 = _entry_for(scene, "final_art_2")
	_check(entry2 != null and str(entry2.get_meta("state")) == "unlocked", "art 2 is unlocked at 30 medals")
	if entry2 != null:
		_check(entry2.find_child("FinalArtProgress", true, false) == null, "unlocked art 2 has no progress text")
		if art2_missing:
			_check(entry2.find_child("FinalArtPlaceholderBadge", true, false) != null,
				"unlocked art 2 thumbnail keeps the placeholder badge")
		entry2.pressed.emit()
		await _frames(4)
		var view := scene.find_child("FinalArtView", true, false) as Control
		_check(view != null, "unlocked art 2 opens full screen")
		if view != null:
			if art2_missing:
				_check(view.find_child("FinalArtPlaceholderBadge", true, false) != null,
					"full-screen art 2 shows the placeholder badge")
			var esc := InputEventAction.new()
			esc.action = "ui_cancel"
			esc.pressed = true
			scene._unhandled_input(esc)
			await _frames(4)
			_check(scene.find_child("FinalArtView", true, false) == null, "Esc closes the art 2 full screen")
	scene.queue_free()
	await _frames(2)

	# --- 3) old save with art 1 already seen: 15 medals does not replay art 1 --------------
	p = _make_progress(15)
	p.mark_final_art_shown("final_art_1")
	_game.progress = p
	scene = await _open_collection()
	if scene == null:
		return
	_check(_reveal_in(scene) == null, "15-medal save with art 1 shown does not repeat art 1")
	scene.queue_free()
	await _frames(2)

	# --- 4) 30 medals with art 1 already shown: reveal plays art 2, once, saved ------------
	p = _make_progress(30)
	p.mark_final_art_shown("final_art_1")
	_game.progress = p
	scene = await _open_collection()
	if scene == null:
		return
	var reveal := _reveal_in(scene)
	_check(reveal != null, "30 medals with art 1 shown trigger the art 2 reveal")
	if reveal != null:
		_check(str(reveal.rule.get("id", "")) == "final_art_2", "the reveal is final_art_2 (got %s)" % str(reveal.rule.get("id", "")))
		if art2_missing:
			_check(reveal.find_child("PlaceholderBadge", true, false) != null, "art 2 reveal shows the placeholder badge")
		reveal.skip()
		await _frames(2)
		_check(_game.progress.final_art_unlocked.has("final_art_2"), "completing the art 2 reveal marks it shown")
		reveal.continued.emit()
		await _frames(2)
	var saved := SaveManager.load(SAVE)
	var saved_ids: Array = saved.get("progress", {}).get("final_art_unlocked", [])
	_check(saved_ids.has("final_art_2"), "art 2 shown state is saved")
	scene.queue_free()
	await _frames(2)
	scene = await _open_collection()
	if scene != null:
		_check(_reveal_in(scene) == null, "art 2 reveal does not play again")
		scene.queue_free()
		await _frames(2)

	_game.progress = saved_progress
	_game.settings = saved_settings
	_remove_save()
	if _failures.is_empty():
		print("SMOKE FINAL ART 2 OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FINAL ART 2 FAIL: " + failure)
	quit(1)
