extends SceneTree

# W3.6: when the board generator fails, the Level still loads: LevelLoader returns the plain
# one-layer fallback board built from the same config. Checked for every shipped Level and the
# Endless rounds, in both orientations: no error, valid, solvable, same cards as the normal board,
# deterministic. Nothing here picks a Level by number: it walks whatever the data lists.

const BoardChecks = preload("res://tests/board_checks.gd")
const ENDLESS_ROUNDS := 6

var _failures: Array[String] = []
var _checks := 0

func _init() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)

# type -> copies over the board cards + both decks.
func _type_counts(level: Dictionary) -> Dictionary:
	var counts := {}
	for c in level.get("cards", []):
		counts[str(c["type"])] = int(counts.get(str(c["type"]), 0)) + 1
	for deck in ["deck_a", "deck_b"]:
		for t in level.get(deck, []):
			counts[str(t)] = int(counts.get(str(t), 0)) + 1
	return counts

func _check_fallback(label: String, normal: Dictionary, fallback: Dictionary) -> void:
	_check(not fallback.has("error"), "%s: the fallback loads (%s)" % [label, str(fallback.get("error", ""))])
	if fallback.has("error"):
		return
	var valid := LevelValidator.validate(fallback)
	_check(bool(valid["valid"]), "%s: the fallback board is valid (%s)" % [label, str(valid["errors"])])
	_check(SolvabilityChecker.is_solvable(fallback), "%s: the fallback board is solvable" % label)
	var problems := BoardChecks.problems(fallback)
	_check(problems.is_empty(), "%s: the fallback board structure is clean (%s)" % [label, str(problems)])
	_check(bool((fallback.get("generation_metrics", {}) as Dictionary).get("fallback", false)), "%s: the board is flagged as the fallback" % label)
	var layers := {}
	for c in fallback["cards"]:
		layers[int(c["layer"])] = true
	_check(layers.size() == 1, "%s: one layer, nothing covered" % label)
	var normal_counts := _type_counts(normal)
	var fallback_counts := _type_counts(fallback)
	var normal_jokers := int(normal_counts.get(CardTypeRegistry.JOKER, 0))
	var fallback_jokers := int(fallback_counts.get(CardTypeRegistry.JOKER, 0))
	if normal_jokers == 0 and fallback_jokers == 0:
		_check(fallback_counts == normal_counts, "%s: same cards and decks as the normal board" % label)
	else:
		# A Joker level may replace a different type on each seed, so the total multiset is
		# checked through the shared Joker count rule instead of exact per-type equality.
		var normal_total := 0
		for t in normal_counts:
			normal_total += int(normal_counts[t])
		var fallback_total := 0
		for t in fallback_counts:
			fallback_total += int(fallback_counts[t])
		_check(fallback_jokers == normal_jokers and fallback_total == normal_total,
			"%s: same card total and Joker count as the normal board" % label)
		var normal_totals := normal_counts.duplicate()
		normal_totals.erase(CardTypeRegistry.JOKER)
		var fallback_totals := fallback_counts.duplicate()
		fallback_totals.erase(CardTypeRegistry.JOKER)
		_check(JokerRules.counts_valid(normal_totals, normal_jokers) and JokerRules.counts_valid(fallback_totals, fallback_jokers),
			"%s: cards and decks obey the Joker count rule on both boards" % label)

func _wait_scene(scene_name: String, previous_id: int):
	for i in 900:
		await process_frame
		var scene := current_scene
		if scene != null and scene.get_instance_id() != previous_id and scene.name == scene_name:
			return scene
	return null

# A Level that cannot load at all (here: a level id with no file) shows plain words and a way out,
# never the raw error text.
func _check_friendly_error() -> void:
	var game = root.get_node("Game")
	game.save_path = "user://smoke_board_fallback.json"
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true
	game.endless_run = null
	game.tutorial_active = false
	game.current_level_id = "no-such-level"
	for locale in ["pt", "en"]:
		game.set_locale(locale)
		change_scene_to_file("res://scenes/level.tscn")
		var screen = await _wait_scene("LevelScreen", 0)
		if screen == null:
			_check(false, "[%s] the Level screen opens for a Level that cannot load" % locale)
			return
		for i in 30:
			await process_frame
		var panel: Node = screen.find_child("BoardErrorPanel", true, false)
		_check(panel != null, "[%s] the friendly error panel is shown" % locale)
		if panel == null:
			return
		var text := (screen.find_child("BoardErrorText", true, false) as Label).text
		_check(text == Localizer.t("board_error"), "[%s] the text is the localized message (%s)" % [locale, text])
		_check(not text.contains("no-such-level") and not text.to_lower().contains("not found") and not text.contains("Error"), "[%s] no raw error reaches the player" % locale)
		_check(screen.find_child("BoardErrorRetry", true, false) != null, "[%s] there is a Try again button" % locale)
		var leave := screen.find_child("BoardErrorLeave", true, false) as Button
		_check(leave != null, "[%s] there is a way out" % locale)
		# Touch targets: >= 30 dp tall (design units), inside the board window.
		for button_name in ["BoardErrorRetry", "BoardErrorLeave"]:
			var btn := screen.find_child(button_name, true, false) as Button
			_check(btn != null and btn.size.y >= 30.0, "[%s] %s is a touch target >= 30 dp (%s)" % [locale, button_name, str(btn.size if btn != null else Vector2.ZERO)])
		var clock := screen.find_child("ClockPill", true, false) as CanvasItem
		_check(clock != null and not clock.visible, "[%s] the stuck clock is hidden" % locale)
		if leave != null and locale == "en":
			# The Android back is the same way out: the world map.
			var old_id: int = screen.get_instance_id()
			screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			var map = await _wait_scene("LevelSelectMap", old_id)
			_check(map != null, "the back from the error screen goes to the map")

func _run() -> void:
	LevelLoader.deterministic = true
	var ids: Array = LevelLoader.load_all_level_ids()
	_check(not ids.is_empty(), "there are shipped Levels to check")
	for orientation in [[Vector2(300, 330), 1], [Vector2(560, 300), 0]]:
		var envelope: Vector2 = orientation[0]
		var hint: int = orientation[1]
		for id in ids:
			LevelLoader.simulate_generation_failure = false
			var normal := LevelLoader.load_level(id, envelope, hint)
			LevelLoader.simulate_generation_failure = true
			var fallback := LevelLoader.load_level(id, envelope, hint)
			var again := LevelLoader.load_level(id, envelope, hint)
			LevelLoader.simulate_generation_failure = false
			var label := "Level %s %dx%d" % [str(id), int(envelope.x), int(envelope.y)]
			if normal.has("error"):
				_check(false, "%s: the normal board loads (%s)" % [label, str(normal["error"])])
				continue
			_check_fallback(label, normal, fallback)
			if not fallback.has("error") and not again.has("error"):
				_check(BoardChecks.signature(fallback) == BoardChecks.signature(again), "%s: the fallback is deterministic" % label)
		for round_number in range(1, ENDLESS_ROUNDS + 1):
			var run := EndlessRun.new()
			run.current_round = round_number
			LevelLoader.simulate_generation_failure = false
			var normal := run.build_round_level(envelope, hint)
			LevelLoader.simulate_generation_failure = true
			var fallback := run.build_round_level(envelope, hint)
			LevelLoader.simulate_generation_failure = false
			_check_fallback("Endless round %d %dx%d" % [round_number, int(envelope.x), int(envelope.y)], normal, fallback)
	LevelLoader.simulate_generation_failure = false
	await _check_friendly_error()
	if _failures.is_empty():
		print("SMOKE OK (%d checks)" % _checks)
		quit(0)
	else:
		for failure in _failures:
			printerr("SMOKE FAIL: " + failure)
		quit(1)
