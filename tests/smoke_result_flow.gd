extends SceneTree

## W4.5: Game.complete_level end to end: first 3-star win = Hero Card and medal (O-7), a repeat gives none again,
## 2 stars = nothing, bonuses and records saved, the result card builds and its tally can be skipped.
## Run: godot --path . --headless --script res://tests/smoke_result_flow.gd

var _failed := false

func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failed = true
		print("SMOKE RESULT FLOW FAIL: ", msg)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_path: String = game.save_path
	game.save_path = "user://smoke_result_flow.json"
	game.progress = ProgressManager.new()
	game.current_level_id = "1"
	var result := {"seconds": 42.0, "combo": 3, "powers_used": 0, "zone_peak": 3, "zone_capacity": 7}

	game.complete_level(3, [], result)
	_check(not game.last_hero_card.is_empty(), "first 3-star win grants the Hero Card")
	_check(game.last_medal, "...and the medal in the same win (O-7)")
	_check(game.progress.medal_count() == 1, "one medal after the first 3-star win")
	_check(game.last_result.get("bonuses", []).size() == 3, "clean first run earns the 3 seals")
	_check(game.progress.best_combo("1") == 3, "best combo saved")
	_check(is_equal_approx(game.progress.best_time("1"), 42.0), "best time saved")

	game.complete_level(2, [], {"seconds": 50.0, "combo": 1, "powers_used": 2, "zone_peak": 6, "zone_capacity": 7})
	_check(not game.last_medal, "2 stars give no medal")
	_check(game.last_result.get("bonuses", []).size() == 1, "powers + zone warning leave only first_try (no loss yet)")
	_check(not bool(game.last_result.get("new_record", false)), "slower is not a record")

	game.complete_level(3, [], {"seconds": 40.0, "combo": 2, "powers_used": 0, "zone_peak": 2, "zone_capacity": 7})
	_check(not game.last_medal, "a repeat 3-star win does not give the medal again")
	_check(bool(game.last_result.get("new_record", false)), "faster is a record")
	_check(game.progress.medal_count() == 1, "one medal")
	game.complete_level(3, [], result)
	_check(not game.last_medal, "the medal is given once")
	_check(bool(game.last_result.get("medal_owned", false)), "and stays owned")

	# The card builds in both languages and a tap skips the tally.
	for lang in ["pt", "en"]:
		Localizer.current = lang
		for summary in [{"seconds": 71.0, "combo": 4, "bonuses": ["no_powers"], "new_record": true, "medal": true, "medal_owned": true, "medal_count": 4, "medal_total": 15},
				{"seconds": 9.0, "combo": 1, "bonuses": [], "new_record": false, "medal": false, "medal_owned": false}]:
			var size := ResultPanel.card_size(summary, 300.0)
			var panel := ResultPanel.create(summary, Rect2(Vector2.ZERO, size))
			root.add_child(panel)
			await process_frame
			var finished := [false]
			panel.tally_finished.connect(func(): finished[0] = true)
			panel.play()
			panel.skip()
			_check(finished[0] and panel.is_finished(), "skip ends the tally at once (%s)" % lang)
			panel.queue_free()

	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://smoke_result_flow.json"))
	game.progress = saved_progress
	game.save_path = saved_path
	if _failed:
		quit(1)
		return
	print("SMOKE RESULT FLOW OK")
	quit(0)
