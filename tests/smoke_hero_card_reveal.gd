extends SceneTree

# Hero Card reveal: a 3-star first win opens the overlay after the stars plaque lands; a tap
# skips to the final state (card seen, buttons live); Continue closes it and leaves the
# victory screen; "View collection" hands off to Game.open_collection(id, "levels"); a
# repeated 3-star win never reopens it; a 1-star win never opens it. Throwaway save only.

const THROWAWAY_SAVE := "user://smoke_hero_card_reveal_save.json"

var _errors: Array[String] = []
var _game

func _init() -> void:
	call_deferred("_run")

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_ms(ms: int) -> void:
	var deadline := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < deadline:
		await process_frame

func _wait_level():
	for i in 240:
		await process_frame
		var scene = current_scene
		if scene != null and scene.name == "LevelScreen" and scene.get("controller") != null:
			return scene
	return null

func _run() -> void:
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("SMOKE HERO CARD REVEAL FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	_game.save_path = THROWAWAY_SAVE
	LevelLoader.deterministic = true
	for orientation in ["landscape", "portrait"]:
		await _case(str(orientation))
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.apply_orientation()
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _errors.is_empty():
		print("SMOKE HERO CARD REVEAL PASS")
		quit(0)
		return
	for e in _errors:
		printerr("SMOKE HERO CARD REVEAL FAIL: " + e)
	quit(1)

func _open_level(orientation: String):
	_game.endless_run = null
	_game.current_level_id = "1"
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	root.size = Vector2i(640, 360) if orientation == "landscape" else Vector2i(360, 640)
	await _frames(3)
	change_scene_to_file("res://scenes/level.tscn")
	return await _wait_level()

func _case(orientation: String) -> void:
	var tag := orientation
	_game.progress = ProgressManager.new()
	var card := LevelLoader.hero_card_for_level("1")
	_check(not card.is_empty(), "%s: Level 1 defines a hero_card" % tag)
	var card_id := str(card.get("id", ""))

	# 1 star: no overlay.
	var scene = await _open_level(orientation)
	if scene == null:
		_check(false, "%s: level did not load" % tag)
		return
	scene.controller.stars = 1
	scene.call("_show_end", true)
	await _wait_ms(1300)
	_check(scene.find_child("VictoryOverlay", true, false) != null, "%s: 1 star shows the victory screen" % tag)
	_check(scene.find_child("HeroCardReveal", true, false) == null, "%s: 1 star opens no reveal" % tag)

	# 3 stars first time: overlay after ~0.8 s.
	scene = await _open_level(orientation)
	scene.controller.stars = 3
	scene.call("_show_end", true)
	await _frames(5)
	_check(scene.find_child("HeroCardReveal", true, false) == null, "%s: the reveal waits for the stars plaque" % tag)
	# W4.5: the reveal now waits for the result tally (~1.6 s) plus a beat, so the two never overlap.
	var deadline := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < deadline and scene.find_child("HeroCardReveal", true, false) == null:
		await process_frame
	var reveal = scene.find_child("HeroCardReveal", true, false)
	_check(reveal != null, "%s: 3 stars opens the reveal" % tag)
	if reveal == null:
		return
	_check(not reveal.finished, "%s: the sequence is still playing" % tag)
	_check(not _game.progress.is_card_seen(card_id), "%s: card not seen before the final state" % tag)
	_check(scene.find_child("VictoryOverlay", true, false) != null, "%s: the victory screen is under the reveal" % tag)

	# Tap skips to the end.
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	reveal._on_gui_input(tap)
	await _frames(2)
	_check(reveal.finished, "%s: a tap jumps to the final state" % tag)
	_check(_game.progress.is_card_seen(card_id), "%s: the finished reveal marks the card seen" % tag)
	for n in ["RevealTitle", "RevealName", "RevealLore", "RevealContinue", "RevealCollection", "RevealCard"]:
		_check(reveal.find_child(n, true, false) != null, "%s: %s exists" % [tag, n])
	var has_hero: bool = reveal.find_child("RevealHero", true, false) != null
	if orientation == "portrait":
		_check(not has_hero, "portrait: no Hero beside the card")

	# Continue closes the reveal and keeps the victory screen with its buttons.
	(reveal.find_child("RevealContinue", true, false) as Button).emit_signal("pressed")
	await _frames(3)
	_check(scene.find_child("HeroCardReveal", true, false) == null, "%s: Continue closes the reveal" % tag)
	_check(scene.find_child("VictoryContinue", true, false) != null or scene.find_child("VictoryQuit", true, false) != null,
		"%s: the victory buttons are back" % tag)

	# Repeat 3-star win: no reveal.
	scene = await _open_level(orientation)
	scene.controller.stars = 3
	scene.call("_show_end", true)
	await _wait_ms(1400)
	_check(scene.find_child("VictoryOverlay", true, false) != null, "%s: replay shows the victory screen" % tag)
	_check(scene.find_child("HeroCardReveal", true, false) == null, "%s: replay with 3 stars opens no reveal" % tag)

	# Collection button: always requests the card; the scene switch (Game.open_collection) is
	# only exercised when the Collection scene is on disk. Done last: it leaves the level.
	scene = await _open_level(orientation)
	scene.controller.stars = 3
	_game.progress = ProgressManager.new()
	scene.call("_show_end", true)
	var again_deadline := Time.get_ticks_msec() + 4000  # after the result tally (W4.5)
	while Time.get_ticks_msec() < again_deadline and scene.find_child("HeroCardReveal", true, false) == null:
		await process_frame
	reveal = scene.find_child("HeroCardReveal", true, false)
	_check(reveal != null, "%s: reveal opens again on a fresh save" % tag)
	if reveal == null:
		return
	reveal.skip()
	var requested := []
	reveal.collection_requested.connect(func(id: String): requested.append(id))
	if FileAccess.file_exists("res://scenes/collection.tscn"):
		(reveal.find_child("RevealCollection", true, false) as Button).emit_signal("pressed")
		# Read the hand-off before a frame passes: the Collection may consume it once it loads.
		_check(requested == [card_id], "%s: View collection requests the card" % tag)
		_check(_game.collection_highlight == card_id and _game.collection_return == "levels", "%s: open_collection(id, levels) called" % tag)
		await _frames(3)
		_check(current_scene != null and current_scene.scene_file_path == "res://scenes/collection.tscn", "%s: the Collection scene opened" % tag)
	else:
		# Scene not built yet: only the request is verified (it would switch scene otherwise).
		_check(reveal.collection_requested.get_connections().size() >= 2, "%s: View collection request is wired (scene not built yet)" % tag)
