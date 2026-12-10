extends RefCounted

# W4.4: ComboTracker rules without a scene tree. The clock is game time handed in by the caller.

func test_first_match_is_x1_and_a_fast_one_chains() -> void:
	var c := ComboTracker.new()
	Assert.equals(c.level_at(0.0), 0, "no combo before the first trio")
	Assert.equals(c.register_match(10.0), 1, "the first trio starts at 1")
	Assert.equals(c.register_match(12.0), 2, "a trio inside the window raises the combo")
	Assert.equals(c.register_match(13.5), 3, "and again")
	Assert.equals(c.combo_count, 2, "two trios were made at level 2 or more")

func test_window_is_seven_seconds_inclusive() -> void:
	Assert.equals(ComboTracker.COMBO_WINDOW_S, 7.0, "the window is 7 s")
	var c := ComboTracker.new()
	c.register_match(0.0)
	Assert.equals(c.register_match(7.0), 2, "exactly at the edge still chains")
	Assert.equals(c.register_match(14.01), 1, "past the window starts again at x1")
	Assert.equals(c.best_level, 2, "the best sequence is remembered")

func test_multiplier_caps_at_x5_but_the_sequence_keeps_counting() -> void:
	var c := ComboTracker.new()
	var level := 0
	for i in 8:
		level = c.register_match(float(i))
	Assert.equals(level, 8, "the eighth trio in a row is level 8")
	Assert.equals(c.multiplier(), 5, "the multiplier stops at x5")
	Assert.equals(c.best_level, 8, "the statistic keeps all 8")
	Assert.equals(ComboTracker.multiplier_for(1), 1, "x1 for a single trio")
	Assert.equals(ComboTracker.multiplier_for(4), 4, "x4")
	Assert.equals(ComboTracker.multiplier_for(9), 5, "capped")
	Assert.equals(ComboTracker.multiplier_for(0), 1, "never below x1")

func test_level_at_expires_with_game_time() -> void:
	var c := ComboTracker.new()
	c.register_match(5.0)
	c.register_match(6.0)
	Assert.equals(c.level_at(12.0), 2, "alive inside the window")
	Assert.equals(c.level_at(13.1), 0, "gone after it")

func test_a_pause_does_not_break_the_combo() -> void:
	# A pause freezes the game clock, so the caller keeps handing in the same time.
	var c := ComboTracker.new()
	c.register_match(20.0)
	var frozen := 20.0 + 3.0
	Assert.equals(c.level_at(frozen), 1, "still alive while the game clock is frozen")
	Assert.equals(c.register_match(frozen + 2.0), 2, "the trio after the pause continues the combo")

func test_reset_clears_everything() -> void:
	var c := ComboTracker.new()
	c.register_match(1.0)
	c.register_match(2.0)
	c.reset()
	Assert.equals(c.best_level, 0, "best cleared")
	Assert.equals(c.combo_count, 0, "count cleared")
	Assert.equals(c.register_match(3.0), 1, "starts over")

func test_endless_points_follow_the_multiplier() -> void:
	var run := EndlessRun.new()
	var p1 := run.record_match(3, 1)
	var p3 := run.record_match(3, 3)
	var p9 := run.record_match(3, ComboTracker.multiplier_for(9))
	Assert.equals(p3, p1 * 3, "x3 triples the trio")
	Assert.equals(p9, p1 * 5, "the cap applies to the points")
	Assert.equals(run.score, p1 + p3 + p9, "the score is one number")
	Assert.equals(run.record_match(3), p1, "the default multiplier is x1")

func test_pitch_rises_by_step_and_other_sounds_stay_neutral() -> void:
	var previous := 0.0
	for level in range(1, 6):
		var pitch := AudioManager.combo_pitch(level)
		Assert.is_true(pitch > previous, "pitch rises at x%d" % level)
		previous = pitch
	Assert.is_true(absf(AudioManager.combo_pitch(1) - 1.0) < 0.0001, "x1 is the plain pitch")
	Assert.equals(AudioManager.combo_pitch(9), AudioManager.combo_pitch(5), "x5 is the top step")
