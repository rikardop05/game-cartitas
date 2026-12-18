extends RefCounted

# Gameplay & Tutorial (W2.6, W2.9, W4.x): save fields, medal rule, combo pitch.

const CARD := {"id": "l01_cat", "hero": "cat", "art": "card_l01_cat"}

func test_new_progress_defaults() -> void:
	var p := ProgressManager.new()
	Assert.is_false(p.tutorial_done, "fresh profile has not done the tutorial")
	Assert.equals(p.hint_count("covered_card"), 0, "no hint shown yet")
	Assert.equals(p.medal_count(), 0, "no medals")
	Assert.equals(p.best_time("1"), -1.0, "no best time")
	Assert.equals(p.attempts("1"), 0, "no attempts")

func test_save_without_new_fields_loads_defaults() -> void:
	var p := ProgressManager.new()
	p.from_dict({"inventory": {"hold": 1}, "levels": {"1": {"completed": true, "stars": 3}}, "unlocked_level": 2})
	Assert.is_false(p.tutorial_done, "from_dict never derives tutorial_done (that is SaveManager.migrate)")
	Assert.equals(p.hints_seen, {}, "hints default to empty")
	Assert.equals(p.final_art_unlocked.size(), 0, "no final art")
	Assert.equals(p.best_combo("1"), 0, "best combo defaults to 0")
	Assert.is_false(p.has_medal("1"), "no medal on an old save")

func test_mistyped_fields_are_tolerated() -> void:
	var p := ProgressManager.new()
	p.from_dict({"tutorial_done": 1, "hints_seen": "oops", "final_art_unlocked": 7})
	Assert.is_true(p.tutorial_done, "1 reads as true")
	Assert.equals(p.hints_seen, {}, "a non-dictionary hints_seen becomes {}")
	Assert.equals(p.final_art_unlocked.size(), 0, "a non-array final_art_unlocked becomes []")
	p.from_dict({"hints_seen": {"covered_card": 2.0, "bad": "x"}})
	Assert.equals(p.hint_count("covered_card"), 2, "float counts read as int")
	Assert.equals(p.hint_count("bad"), 0, "non-numeric counts are dropped")

func test_round_trip_keeps_new_fields() -> void:
	var p := ProgressManager.new()
	p.tutorial_done = true
	p.note_hint("covered_card")
	p.record_victory("1", 3, [])
	p.record_result("1", 42.5, 4, ["no_powers"])
	p.record_failed_attempt("2")
	p.mark_final_art_shown("final_art_1")
	var q := ProgressManager.new()
	q.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	Assert.is_true(q.tutorial_done, "tutorial_done survives")
	Assert.equals(q.hint_count("covered_card"), 1, "hint count survives")
	Assert.equals(q.best_time("1"), 42.5, "best time survives")
	Assert.equals(q.best_combo("1"), 4, "best combo survives")
	Assert.equals(q.level_bonuses("1"), ["no_powers"] as Array[String], "bonuses survive")
	Assert.equals(q.attempts("2"), 1, "attempts survive")
	Assert.is_true(q.final_art_unlocked.has("final_art_1"), "final art survives")

func test_record_result_keeps_the_best() -> void:
	var p := ProgressManager.new()
	Assert.is_true(p.record_result("1", 50.0, 2, ["first_try"]), "first time is a record")
	Assert.is_false(p.record_result("1", 60.0, 5, ["no_powers"]), "slower is not a record")
	Assert.equals(p.best_time("1"), 50.0, "best time kept")
	Assert.equals(p.best_combo("1"), 5, "best combo is the max")
	Assert.equals(p.level_bonuses("1").size(), 2, "bonuses accumulate")
	Assert.is_true(p.record_result("1", 40.0, 1, []), "faster is a record")

func test_first_three_star_win_gives_card_and_medal() -> void:
	var p := ProgressManager.new()
	p.record_victory("1", 3, [])
	Assert.is_false(p.grant_hero_card("1", 3, CARD).is_empty(), "the card is granted")
	Assert.is_true(p.grant_medal("1", 3, CARD), "the same first 3-star win gives the medal (O-7)")

func test_one_medal_per_level_and_only_at_three_stars() -> void:
	var p := ProgressManager.new()
	Assert.is_true(p.grant_medal("1", 3, CARD), "3 stars gives the medal")
	Assert.is_false(p.grant_medal("1", 3, CARD), "only one medal per Level")
	Assert.equals(p.medal_count(), 1, "medal counted")
	Assert.is_false(p.grant_medal("2", 2, CARD), "2 stars never give a medal")
	Assert.is_false(p.grant_medal("3", 3, {}), "a Level without a hero card has no medal")

func test_migration_gives_medals_to_old_three_star_levels() -> void:
	var p := ProgressManager.new()
	p.from_dict({"levels": {"1": {"completed": true, "stars": 3}, "2": {"completed": true, "stars": 2},
		"3": {"completed": true, "stars": 3, "medal": true}, "99": {"completed": true, "stars": 3}}})
	var cards := {"1": CARD, "2": CARD, "3": CARD}   # "99" has no Hero Card
	Assert.equals(p.migrate_medals(cards), 1, "only Level 1 is new (2 has 2 stars, 3 already has it, 99 has no card)")
	Assert.is_true(p.has_medal("1"), "3 stars + card = medal")
	Assert.is_false(p.has_medal("2"), "2 stars = no medal")
	Assert.is_false(p.has_medal("99"), "no hero card = no medal")
	Assert.equals(p.migrate_medals(cards), 0, "idempotent")

func test_result_summary_bonuses() -> void:
	Assert.equals(ResultSummary.bonuses(0, 0, 3, 7), ["no_powers", "first_try", "zone_calm"], "clean run earns all three")
	Assert.equals(ResultSummary.bonuses(1, 0, 3, 7), ["first_try", "zone_calm"], "a power spent loses the first")
	Assert.equals(ResultSummary.bonuses(0, 1, 3, 7), ["no_powers", "zone_calm"], "a previous loss or restart loses first try")
	Assert.equals(ResultSummary.bonuses(0, 0, 6, 7), ["no_powers", "first_try"], "the zone at the warning (6 of 7) loses the third")
	Assert.equals(ResultSummary.bonuses(0, 0, 5, 7), ["no_powers", "first_try", "zone_calm"], "5 of 7 is still calm")
	Assert.equals(ResultSummary.format_time(42.9), "00:42", "time format")
	Assert.equals(ResultSummary.format_time(3725.0), "62:05", "minutes pass 59")
	Assert.is_true(ResultSummary.is_new_record(50.0, 40.0), "faster than the saved best")
	Assert.is_false(ResultSummary.is_new_record(-1.0, 40.0), "no saved best is not a record")
	Assert.is_false(ResultSummary.is_new_record(40.0, 40.0), "a tie is not a record")

func test_final_art_needs_the_threshold_and_shows_once() -> void:
	var p := ProgressManager.new()
	var rule := {"id": "final_art_1", "medals_required": 2}
	Assert.is_false(p.final_art_ready(rule, 15), "no medals yet")
	p.grant_medal("1", 3, CARD)
	Assert.is_false(p.final_art_ready(rule, 15), "1 of 2")
	p.grant_medal("2", 3, CARD)
	Assert.is_true(p.final_art_ready(rule, 15), "threshold reached")
	p.mark_final_art_shown("final_art_1")
	Assert.is_false(p.final_art_ready(rule, 15), "shown once")
	Assert.is_false(ProgressManager.new().final_art_ready({"medals_required": 1}, 15), "no id = no art")

# The medals unlock the art; the reveal is only the presentation (bug: 15 medals, reveal skipped, art locked).
func test_final_art_earned_by_medals_not_by_the_reveal() -> void:
	var p := ProgressManager.new()
	var rule := {"id": "final_art_1", "medals_required": 2}
	Assert.is_false(p.final_art_earned(rule, 15), "not earned without medals")
	p.grant_medal("1", 3, CARD)
	p.grant_medal("2", 3, CARD)
	Assert.is_true(p.final_art_earned(rule, 15), "earned at the threshold, reveal never shown")
	Assert.is_true(p.final_art_ready(rule, 15), "and its reveal is pending")
	p.mark_final_art_shown("final_art_1")
	Assert.is_true(p.final_art_earned(rule, 15), "still earned after the reveal")
	Assert.is_false(p.final_art_ready(rule, 15), "no longer pending")
	var migrated := ProgressManager.new()
	migrated.from_dict({"levels": {"1": {"completed": true, "stars": 3.0}, "2": {"completed": true, "stars": 3.0}}})
	migrated.migrate_medals({"1": CARD, "2": CARD})
	Assert.is_true(migrated.final_art_earned(rule, 15), "an old save migrated to the threshold earns the art")
	Assert.is_true(migrated.final_art_ready(rule, 15), "with its reveal pending")
	Assert.is_false(ProgressManager.new().final_art_earned({"medals_required": 1}, 15), "no id = no art")

func test_combo_pitch_climbs_a_major_scale() -> void:
	Assert.equals(AudioManagerScript().combo_pitch(1), 1.0, "x1 at the original pitch")
	Assert.is_true(AudioManagerScript().combo_pitch(3) > AudioManagerScript().combo_pitch(2), "pitch rises")
	Assert.equals(AudioManagerScript().combo_pitch(9), AudioManagerScript().combo_pitch(5), "capped at x5")
	Assert.is_true(absf(AudioManagerScript().combo_pitch(5) - pow(2.0, 7.0 / 12.0)) < 0.0001, "x5 is a fifth up")

func test_haptics_option_gates_vibration() -> void:
	# The Game autoload only exists when the runner is a SceneTree with the project's autoloads
	# (smoke_tutorial covers it there); a bare runner has no main loop, so skip instead of failing.
	var loop := Engine.get_main_loop() as SceneTree
	var game = loop.root.get_node_or_null("Game") if loop != null else null
	if game == null:
		Assert.is_true(true, "Game autoload not available in this runner: haptics gate checked elsewhere")
		return
	var was_enabled: bool = game.haptics_enabled()
	game.haptics_force = true
	game.set_haptics_enabled(false)
	var before: int = game.haptic_calls
	game.vibrate(game.HAPTIC_TRIO_MS)
	Assert.equals(game.haptic_calls, before, "off: nothing vibrates")
	game.set_haptics_enabled(true)
	game.vibrate(game.HAPTIC_TRIO_MS)
	Assert.equals(game.haptic_calls, before + 1, "on: one vibration")
	Assert.is_true(bool(game.settings.get("haptics")), "the choice is stored in settings")
	game.haptics_force = false
	if not game.haptics_supported():
		var desktop: int = game.haptic_calls
		game.vibrate(game.HAPTIC_TRIO_MS)
		Assert.equals(game.haptic_calls, desktop, "desktop never vibrates")
	game.set_haptics_enabled(was_enabled)

# ---- W4.3: MascotHints (pure)

func test_hint_idle_waits_eight_seconds_and_resets_on_action() -> void:
	var h := MascotHints.new()
	h.reset(0.0)
	Assert.equals(h.tick(5.0, {}, false), "", "quiet during the opening and before 8 s")
	Assert.equals(h.tick(7.9, {}, false), "", "not yet at 7.9 s")
	h.note_action(7.0)
	Assert.equals(h.tick(14.9, {}, false), "", "an action at 7 s restarts the count")
	Assert.equals(h.tick(15.1, {}, false), MascotHints.GENERIC_KEY, "8 s after the last action: a generic tip")

func test_hint_second_idle_needs_sixteen_seconds_and_twelve_gap() -> void:
	var h := MascotHints.new()
	h.reset(0.0)
	Assert.equals(h.tick(8.0, {}, false), MascotHints.GENERIC_KEY, "first idle hint")
	Assert.equals(h.tick(20.0, {}, false), "", "12 s later is still under the 16 s of stillness")
	Assert.equals(h.tick(24.1, {}, false), MascotHints.GENERIC_KEY, "16 s of stillness after the hint")

func test_hint_playing_without_pause_never_idles() -> void:
	var h := MascotHints.new()
	h.reset(0.0)
	var spoke := false
	for i in 60:
		h.note_action(float(i) * 2.0)  # a tap every 2 s
		if h.tick(float(i) * 2.0 + 0.5, {}, false) != "":
			spoke = true
	Assert.is_false(spoke, "an active player gets no idle hint")

func test_hint_picks_by_board_state() -> void:
	Assert.equals(MascotHints.choose_idle({"pair_third_free": true, "zone_size": 6}), MascotHints.KEY_PAIR, "pair + free third wins")
	Assert.equals(MascotHints.choose_idle({"zone_size": 5}), MascotHints.KEY_CLOG, "a filling Zone")
	Assert.equals(MascotHints.choose_idle({"trio_reachable": false, "deck_cards": 3}), MascotHints.KEY_DECKS, "stuck with deck cards: the decks")
	Assert.equals(MascotHints.choose_idle({"trio_reachable": false, "deck_cards": 0, "powers": {"undo": 2}}), "mascot_tip_4", "stuck, no decks: a power with stock")
	Assert.equals(MascotHints.choose_idle({"trio_reachable": false, "deck_cards": 0, "powers": {}}), "", "nothing specific: the generic bag")
	Assert.equals(MascotHints.choose_idle({"trio_reachable": true}), "", "a reachable trio, calm Zone: the generic bag")

func test_hint_covered_three_times_ever_and_global_gap() -> void:
	var h := MascotHints.new()
	h.reset(0.0)
	var seen := {}
	Assert.equals(h.on_error("covered", 2.0, seen, false), "", "not in the opening 3 s")
	Assert.equals(h.on_error("covered", 4.0, seen, false), MascotHints.KEY_COVERED, "first time")
	Assert.equals(h.on_error("covered", 8.0, seen, false), "", "under the 12 s gap")
	Assert.equals(h.on_error("covered", 17.0, seen, false), MascotHints.KEY_COVERED, "second time")
	Assert.equals(h.on_error("covered", 31.0, seen, false), MascotHints.KEY_COVERED, "third time")
	Assert.equals(h.on_error("covered", 50.0, seen, false), "", "never a fourth time")
	Assert.equals(int(seen.get("covered_card", 0)), 3, "the persisted counter")
	var fresh := MascotHints.new()
	fresh.reset(0.0)
	Assert.equals(fresh.on_error("covered", 40.0, seen, false), "", "the limit is across Levels (saved counter)")

func test_hint_deck_empty_once_per_level_and_cap_six() -> void:
	var h := MascotHints.new()
	h.reset(0.0)
	Assert.equals(h.on_error("deck_empty", 5.0, {}, false), MascotHints.KEY_DECK_EMPTY, "first empty-deck tap")
	Assert.equals(h.on_error("deck_empty", 30.0, {}, false), "", "once per Level")
	h.reset(0.0)
	Assert.equals(h.on_error("deck_empty", 5.0, {}, false), MascotHints.KEY_DECK_EMPTY, "new Level, new chance")
	var count := 1
	var t := 5.0
	for i in 20:
		t += 13.0
		if h.tick(t, {}, false) != "":
			count += 1
	Assert.equals(count, MascotHints.MAX_PER_LEVEL, "at most 6 hints a Level")
	Assert.equals(h.tick(t + 100.0, {}, true), "", "blocked (tutorial, pause, Help) says nothing")

func AudioManagerScript() -> GDScript:
	return load("res://scripts/core/audio_manager.gd")
