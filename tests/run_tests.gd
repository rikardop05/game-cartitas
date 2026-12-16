extends SceneTree

const SUITE_PATHS := [
	"res://tests/test_card.gd",
	"res://tests/test_clearing_zone.gd",
	"res://tests/test_board.gd",
	"res://tests/test_deck.gd",
	"res://tests/test_game_controller.gd",
	"res://tests/test_refresh.gd",
	"res://tests/test_timer_manager.gd",
	"res://tests/test_move_result.gd",
	"res://tests/test_level_snapshot.gd",
	"res://tests/test_progress.gd",
	"res://tests/test_save_versioning.gd",
	"res://tests/test_hero_cards.gd",
	"res://tests/test_level.gd",
	"res://tests/test_level_mechanics.gd",
	"res://tests/test_level_mechanics_f3.gd",
	"res://tests/test_level_mechanics_f4.gd",
	"res://tests/test_level_mechanics_f5.gd",
	"res://tests/test_joker_fairness.gd",
	"res://tests/test_integration.gd",
	"res://tests/test_layout.gd",
	"res://tests/test_difficulty_profile.gd",
	"res://tests/test_progression.gd",
	"res://tests/test_envelope.gd",
	"res://tests/test_level_boards.gd",
	"res://tests/test_board_pipeline.gd",
	"res://tests/test_board_scatter.gd",
	"res://tests/test_board_seed_split.gd",
	"res://tests/test_board_solvability_solver.gd",
	"res://tests/test_endless.gd",
	"res://tests/test_mascot_lines.gd",
	"res://tests/test_mascot_heroes.gd",
	"res://tests/test_card_art.gd",
	"res://tests/test_card_render_3d.gd",
	"res://tests/test_card_render_3d_alpha.gd",
	"res://tests/test_shadow_blur.gd",
	"res://tests/test_backgrounds.gd",
	"res://tests/test_star_thresholds.gd",
	"res://tests/test_audio.gd",
	"res://tests/test_screen_shake.gd",
	"res://tests/test_combo_tracker.gd",
	"res://tests/test_defeat_screen.gd",
	"res://tests/test_level_layout.gd",
	"res://tests/test_asset_references.gd",
	"res://tests/test_window_sizing.gd",
	"res://tests/test_nine_patch_sharpness.gd",
	"res://tests/test_volume_row.gd",
	"res://tests/test_help_panel.gd",
	"res://tests/test_hero_card_art.gd",
	"res://tests/test_board_envelope.gd",
	"res://tests/test_board_spread.gd",
	"res://tests/test_gameplay_wave4.gd",
	"res://tests/test_memory_game.gd",
	"res://tests/test_memory_progress.gd",
	"res://tests/test_localizer.gd",
]

const THROWAWAY_SAVE := "user://run_tests_throwaway_save.json"

func _init() -> void:
	# Suites that drive the Game autoload (powers, settings) persist through Game.save_path:
	# keep every write off the player's real save, then put the path back.
	var game = root.get_node_or_null("Game")
	var real_save_path := ""
	if game != null:
		real_save_path = game.save_path
		game.save_path = THROWAWAY_SAVE
	var total := 0
	var failed := 0
	var load_failures := 0
	for path in SUITE_PATHS:
		var suite_name: String = path.get_file().get_basename()
		var suite_script: GDScript = load(path)
		if suite_script == null or not suite_script.can_instantiate():
			load_failures += 1
			failed += 1
			print("ERROR  %s - failed to load/compile suite script" % suite_name)
			continue
		var suite: RefCounted = suite_script.new()
		if suite == null or not is_instance_valid(suite):
			load_failures += 1
			failed += 1
			print("ERROR  %s - suite could not be instantiated" % suite_name)
			continue
		var test_methods: Array[String] = []
		for method in suite.get_method_list():
			var mname: String = String(method["name"])
			if mname.begins_with("test_"):
				test_methods.append(mname)
		if test_methods.is_empty():
			load_failures += 1
			failed += 1
			print("ERROR  %s - no test_ methods found (invalid suite)" % suite_name)
			continue
		for mname in test_methods:
			Assert.clear()
			total += 1
			suite.call(mname)
			if Assert.failures.is_empty():
				print("PASS  %s.%s" % [suite_name, mname])
			else:
				failed += 1
				for f in Assert.failures:
					print("FAIL  %s.%s - %s" % [suite_name, mname, f])
	print("")
	if load_failures > 0:
		print("ERROR: %d suite(s) failed to load" % load_failures)
	print("RESULTS: %d tests, %d failed" % [total, failed])
	if game != null and is_instance_valid(game):
		game.save_path = real_save_path
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	quit(1 if failed > 0 else 0)
