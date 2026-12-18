extends SceneTree

# F6d victory chain smoke:
# - winning the 30th medal with final_art_1 already shown makes Game.last_final_art report
#   final_art_2 and the victory screen chains its reveal after the Hero Card reveal;
# - the 15th medal case (14 -> 15) keeps chaining final_art_1 exactly as before.

const STEP_TIMEOUT_MS := 20000
const SAVE := "user://smoke_final_art_chain_save.json"
const LEVEL := "res://scenes/level.tscn"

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

func _card_level_ids() -> Array[String]:
	var ids: Array = LevelLoader.hero_cards_by_level().keys()
	ids.sort_custom(func(a, b): return int(a) < int(b))
	var out: Array[String] = []
	for id in ids:
		out.append(str(id))
	return out

func _wait_level():
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var scene = current_scene
		if scene != null and scene.name == "LevelScreen" and scene.get("controller") != null:
			await _frames(4)
			return scene
	_check(false, "LevelScreen did not load")
	return null

func _all_reveals(scene: Node) -> Array:
	var out: Array = []
	if scene == null:
		return out
	for node in scene.find_children("FinalArtReveal*", "", true, false):
		if node is FinalArtReveal and not node.is_queued_for_deletion():
			out.append(node)
	return out

func _prepare_progress(previous_levels: Array[String], mark_art1_shown: bool) -> ProgressManager:
	var p := ProgressManager.new()
	p.tutorial_done = true
	var by_level := LevelLoader.hero_cards_by_level()
	for level_id in previous_levels:
		var card: Dictionary = by_level[level_id]
		p.record_victory(level_id, 3, [])
		p.grant_hero_card(level_id, 3, card)
		p.grant_medal(level_id, 3, card)
		p.mark_seen(str(card.get("id", "")))
	if mark_art1_shown:
		p.mark_final_art_shown("final_art_1")
	return p

# Wins `target` at 3 stars through complete_level on the real Level screen, opens the Hero Card
# reveal and continues it; returns the chained FinalArtReveal rule (or {} when none).
func _win_and_chain(target: String, previous: Array[String], mark_art1_shown: bool, tag: String) -> Dictionary:
	_game.progress = _prepare_progress(previous, mark_art1_shown)
	_game.endless_run = null
	_game.current_level_id = target
	change_scene_to_file(LEVEL)
	var scene = await _wait_level()
	if scene == null:
		return {}
	_game.complete_level(3, [])
	_check(not _game.last_final_art.is_empty(), "%s: complete_level reports a final art" % tag)
	var expected_id := "final_art_2" if mark_art1_shown else "final_art_1"
	_check(str(_game.last_final_art.get("id", "")) == expected_id,
		"%s: last_final_art is %s (got %s)" % [tag, expected_id, str(_game.last_final_art.get("id", ""))])
	if _game.last_hero_card.is_empty():
		_check(false, "%s: the win grants its Hero Card" % tag)
		return _game.last_final_art
	var card_reveal = scene._show_hero_card_reveal(_game.last_hero_card.duplicate())
	card_reveal.skip()
	await _frames(1)
	card_reveal.continued.emit()
	await _frames(3)
	var reveals := _all_reveals(scene)
	_check(reveals.size() == 1, "%s: exactly one final-art reveal is chained (got %d)" % [tag, reveals.size()])
	if reveals.is_empty():
		return {}
	var reveal: FinalArtReveal = reveals[0]
	var chained_rule: Dictionary = reveal.rule.duplicate()
	_check(str(chained_rule.get("id", "")) == expected_id,
		"%s: chained reveal is %s (got %s)" % [tag, expected_id, str(chained_rule.get("id", ""))])
	reveal.skip()
	await _frames(2)
	_check(_game.progress.final_art_unlocked.has(expected_id), "%s: the completed reveal is marked shown" % tag)
	reveal.continued.emit()
	await _frames(2)
	_check(_game.pending_final_art().is_empty(), "%s: no final art remains pending after the reveal" % tag)
	return chained_rule

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE FINAL ART CHAIN FAIL: Game autoload missing")
		quit(1)
		return
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	var saved_path: String = _game.save_path
	_game.save_path = SAVE
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	root.size = Vector2i(640, 360)
	_game.sync_content_scale()
	await _frames(3)
	var ids := _card_level_ids()
	_check(ids.size() == 30, "30 Hero Card Levels are shipped (got %d)" % ids.size())
	_check(FinalArtReveal.final_art_rules().size() == 2, "2 final-art rules are listed")

	# 29 -> 30 medals, art 1 already seen: chain final_art_2.
	var previous29: Array[String] = []
	for i in 29:
		previous29.append(ids[i])
	var rule30 := await _win_and_chain(ids[29], previous29, true, "29->30")
	_check(str(rule30.get("id", "")) == "final_art_2", "29->30 chains final_art_2")
	_check(int(rule30.get("medals_required", 0)) == 30, "chained art is the 30-medal rule")

	# 14 -> 15 medals: chain final_art_1 as before.
	var previous14: Array[String] = []
	for i in 14:
		previous14.append(ids[i])
	var rule15 := await _win_and_chain(ids[14], previous14, false, "14->15")
	_check(str(rule15.get("id", "")) == "final_art_1", "14->15 chains final_art_1")
	_check(int(rule15.get("medals_required", 0)) == 15, "chained art is the 15-medal rule")

	LevelLoader.deterministic = false
	_game.progress = saved_progress
	_game.settings = saved_settings
	_game.save_path = saved_path
	for suffix in ["", ".tmp", ".bak"]:
		var p: String = SAVE + suffix
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if _failures.is_empty():
		print("SMOKE FINAL ART CHAIN OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FINAL ART CHAIN FAIL: " + failure)
	quit(1)
