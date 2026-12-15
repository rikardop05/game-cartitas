extends SceneTree

## Regression: the final art (data/rewards.json, 15 medals) must be unlocked by the medals alone; its reveal
## animation is only the presentation and plays once, at the next safe opening when it was missed.
##   A. Old save migrated at load to 15 medals (no complete_level ever fires the reveal): the Collection shows
##      the art unlocked and plays the pending reveal once; the map and the menu play it too while pending.
##   B. 15th medal won together with a new Hero Card, player taps "Collection" on the card reveal (the final
##      art reveal never chains): the Collection shows the art unlocked and plays the reveal.
##   C. Normal path: Continue on the card reveal chains the final art reveal; after it, nothing plays again
##      (menu, map, Collection).
## Uses only what the screens expose (entry meta "state", a FinalArtReveal node), so it also runs on the
## pre-fix code, where A and B fail.

const STEP_TIMEOUT_MS := 20000
const SAVE := "user://smoke_final_art_pending_save.json"
const COLLECTION := "res://scenes/collection.tscn"
const MAP := "res://scenes/level_select.tscn"
const MENU := "res://scenes/main.tscn"
const LEVEL := "res://scenes/level.tscn"

var _failures: Array[String] = []
var _game
var _art_id := ""

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		_fail("Game autoload not available")
		_finish()
		return
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rewards.json"))["final_art"]
	_art_id = str(rule["id"])
	_check(LevelLoader.hero_cards_by_level().size() >= int(rule["medals_required"]),
		"enough Levels with a Hero Card to reach %d medals" % int(rule["medals_required"]))
	await _case_migrated_save()
	await _case_collection_from_card_reveal()
	await _case_normal_path()
	_finish()

# --- A ---------------------------------------------------------------------------------------------
func _case_migrated_save() -> void:
	# Shape of a pre-O-7 save: the first 15 Levels at 3 stars, no medal flag, cards seen, reveal never shown.
	var levels := {}
	var collection := {}
	var by_level := LevelLoader.hero_cards_by_level()
	var first_ids := _first_hero_card_ids(by_level, 15)
	for level_id in first_ids:
		levels[str(level_id)] = {"completed": true, "stars": 3.0}
		collection[str(by_level[level_id]["id"])] = {"level": str(level_id), "seen": true}
	var data := {"version": 2, "progress": {
		"levels": levels, "collection": collection, "final_art_unlocked": [],
		"tutorial_done": true, "unlocked_level": 16}, "settings": {}}
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	_game.progress = ProgressManager.new()
	_game.load_save()
	_check(_game.progress.medal_count() >= 15, "A: the old save is migrated to 15 medals (got %d)" % _game.progress.medal_count())
	# Map and menu play the pending reveal (it is not marked until it completes).
	var map = await _goto(MAP)
	_check(_reveal_in(map) != null, "A: the map plays the pending final art reveal")
	var menu = await _goto(MENU)
	_check(_reveal_in(menu) != null, "A: the menu plays the pending final art reveal")
	var col = await _goto(COLLECTION)
	_check(_entry_state(col) == "unlocked", "A: Collection shows the final art unlocked (state %s)" % _entry_state(col))
	var reveal = _reveal_in(col)
	_check(reveal != null, "A: Collection plays the pending final art reveal")
	if reveal != null:
		reveal.skip()
		await process_frame
		_check(_game.progress.final_art_unlocked.has(_art_id), "A: a completed reveal is marked shown")
		reveal.continued.emit()
		await process_frame
	col = await _goto(COLLECTION)
	_check(_reveal_in(col) == null, "A: the reveal plays only once")
	_check(_entry_state(col) == "unlocked", "A: still unlocked after the reveal")
	var saved: Dictionary = SaveManager.load(SAVE)
	_check((saved.get("progress", {}).get("final_art_unlocked", []) as Array).has(_art_id), "A: the shown reveal is saved")

# --- B ---------------------------------------------------------------------------------------------
func _case_collection_from_card_reveal() -> void:
	var scene = await _win_last_medal_level()
	if scene == null:
		return
	_check(not _game.last_hero_card.is_empty(), "B: the 15th medal win gives its Hero Card")
	var card_reveal = scene._show_hero_card_reveal(_game.last_hero_card.duplicate())
	card_reveal.skip()
	await process_frame
	card_reveal.collection_requested.emit(str(_game.last_hero_card.get("id", "")))
	var col = await _wait_scene(COLLECTION)
	if col == null:
		_fail("B: Collection did not open from the card reveal")
		return
	_check(_entry_state(col) == "unlocked", "B: Collection shows the final art unlocked (state %s)" % _entry_state(col))
	_check(_reveal_in(col) != null, "B: Collection plays the final art reveal the card reveal skipped")

# --- C ---------------------------------------------------------------------------------------------
func _case_normal_path() -> void:
	var scene = await _win_last_medal_level()
	if scene == null:
		return
	var card_reveal = scene._show_hero_card_reveal(_game.last_hero_card.duplicate())
	card_reveal.skip()
	await process_frame
	card_reveal.continued.emit()
	await process_frame
	await process_frame
	var reveals := _all_reveals(scene)
	_check(reveals.size() == 1, "C: Continue on the card reveal chains exactly one final art reveal (got %d)" % reveals.size())
	if reveals.size() >= 1:
		var reveal = reveals[0]
		reveal.skip()
		await process_frame
		_check(_game.progress.final_art_unlocked.has(_art_id), "C: the completed reveal is marked shown")
		reveal.continued.emit()
		await process_frame
	for path in [MENU, MAP, COLLECTION]:
		var s = await _goto(path)
		_check(_reveal_in(s) == null, "C: %s does not play the reveal again" % path)
	var col = await _goto(COLLECTION)
	_check(_entry_state(col) == "unlocked", "C: Collection shows the final art unlocked")

func _first_hero_card_ids(by_level: Dictionary, count: int) -> Array:
	var ids: Array = by_level.keys()
	ids.sort_custom(func(a, b): return int(a) < int(b))
	return ids.slice(0, mini(count, ids.size()))

# Fresh progress with the first 15 Hero Card levels' medals but the last one's (Level 15), then that
# Level won at 3 stars (complete_level): 15 medals unlock final_art_1 (not final_art_2 at 30).
func _win_last_medal_level():
	var by_level := LevelLoader.hero_cards_by_level()
	var ids := _first_hero_card_ids(by_level, 15)
	var last := str(ids[ids.size() - 1])
	_game.progress = ProgressManager.new()
	_game.progress.tutorial_done = true
	for level_id in ids:
		if str(level_id) == last:
			continue
		_game.progress.record_victory(str(level_id), 3, [])
		_game.progress.grant_hero_card(str(level_id), 3, by_level[level_id])
		_game.progress.grant_medal(str(level_id), 3, by_level[level_id])
		_game.progress.mark_seen(str(by_level[level_id]["id"]))
	_game.endless_run = null
	_game.current_level_id = last
	var scene = await _goto(LEVEL)
	if scene == null:
		return null
	await _wait_until(func(): return scene.get("controller") != null)
	_game.complete_level(3, [])
	_check(not _game.last_final_art.is_empty(), "the 15th medal win reports the final art")
	return scene

func _goto(path: String):
	var previous = current_scene
	change_scene_to_file(path)
	return await _wait_scene(path, previous)

func _wait_scene(path: String, previous = null):
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var s = current_scene
		if s != null and is_instance_valid(s) and s != previous and s.scene_file_path == path:
			for i in 8:   # deferred builds and the deferred pending reveal
				await process_frame
			return s
	_fail("scene %s did not open" % path)
	return null

func _reveal_in(scene) -> Node:
	var all := _all_reveals(scene)
	return all[0] if not all.is_empty() else null

func _all_reveals(scene) -> Array:
	var out: Array = []
	if scene == null:
		return out
	for n in scene.find_children("FinalArtReveal*", "", true, false):
		if n is FinalArtReveal and not n.is_queued_for_deletion():
			out.append(n)
	return out

func _entry_state(scene) -> String:
	if scene == null:
		return "-"
	var entry = scene.find_child("FinalArtEntry", true, false)
	return str(entry.get_meta("state", "?")) if entry != null else "none"

func _wait_until(condition: Callable) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		if condition.call():
			return true
		await process_frame
	return false

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
	printerr("FAIL " + message)

func _finish() -> void:
	LevelLoader.deterministic = false
	if _game != null:
		_game.save_path = SaveManager.DEFAULT_PATH
	for path in [SAVE, SAVE + ".tmp", SAVE + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _failures.is_empty():
		print("SMOKE FINAL ART PENDING OK")
		quit(0)
		return
	printerr("SMOKE FINAL ART PENDING FAIL: %d problem(s)" % _failures.size())
	quit(1)
