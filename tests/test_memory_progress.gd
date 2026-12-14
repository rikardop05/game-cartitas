extends RefCounted

# F1b: Modo Memoria save block (v3 migration), records and table unlock rules.
# Headless pure tests, no scene tree.

const PATH := "user://test_memory_progress.json"

func _cleanup() -> void:
	for suffix in ["", SaveManager.BACKUP_SUFFIX, SaveManager.CORRUPT_SUFFIX, ".tmp"]:
		var p: String = PATH + suffix
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _write_raw(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()

func _v2_save() -> Dictionary:
	return {
		"version": 2,
		"progress": {
			"inventory": {"hold": 4, "undo": 2, "refresh": 1},
			"levels": {
				"1": {"completed": true, "stars": 3},
				"15": {"completed": true, "stars": 1},
			},
			"unlocked_level": 15,
			"endless_best": 900,
			"endless_best_rounds": 4,
			"collection": {},
			"tutorial_done": true,
			"hints_seen": {"covered_card": 2},
			"final_art_unlocked": [],
		},
		"settings": {"locale": "pt", "orientation": "portrait"},
	}

func test_current_version_is_3() -> void:
	Assert.equals(SaveManager.CURRENT_VERSION, 3, "save schema version 3")

func test_v2_save_migrates_to_v3_with_empty_memory_block() -> void:
	_cleanup()
	_write_raw(PATH, _v2_save())
	var loaded := SaveManager.load(PATH)
	Assert.equals(int(loaded.get("version", -1)), 3, "v2 save migrates to v3")
	var progress: Dictionary = loaded["progress"]
	Assert.equals(progress.get("memory"), {}, "migration creates the empty memory block")
	var p := ProgressManager.new()
	p.from_dict(progress)
	Assert.is_true(p.is_level_completed(1), "Level 1 stays completed")
	Assert.equals(p.get_stars(1), 3, "stars stay intact")
	Assert.is_true(p.is_level_completed(15), "Level 15 stays completed")
	Assert.equals(p.get_unlocked_level(), 15, "unlocked_level stays intact")
	Assert.equals(p.endless_best, 900, "endless best stays intact")
	Assert.equals(p.endless_best_rounds, 4, "endless rounds stay intact")
	Assert.equals(p.inventory, {"hold": 4, "undo": 2, "refresh": 1}, "inventory stays intact")
	Assert.is_true(p.tutorial_done, "tutorial_done stays intact")
	Assert.equals(p.hints_seen, {"covered_card": 2}, "hints_seen stays intact")
	Assert.is_true(p.is_endless_unlocked(), "Endless stays unlocked after migration")
	Assert.equals(p.memory, {}, "ProgressManager loads the empty memory block")
	Assert.is_true(p.is_memory_table_unlocked(1), "table 1 is unlocked from the start")
	Assert.is_false(p.is_memory_table_unlocked(2), "table 2 starts locked")
	Assert.equals(loaded["settings"], {"locale": "pt", "orientation": "portrait"}, "settings untouched")
	_cleanup()

func test_v1_save_migrates_all_the_way_to_v3() -> void:
	_cleanup()
	_write_raw(PATH, {
		"progress": {"levels": {"1": {"completed": true, "stars": 2}}, "unlocked_level": 2},
	})
	var loaded := SaveManager.load(PATH)
	Assert.equals(int(loaded.get("version", -1)), 3, "v1 save lands at v3")
	Assert.equals(loaded["progress"].get("tutorial_done"), true, "v1 tutorial_done still derived")
	Assert.equals(loaded["progress"].get("hints_seen"), {}, "v1 hints_seen still added")
	Assert.equals(loaded["progress"].get("memory"), {}, "v1 memory block added empty")
	_cleanup()

func test_migration_keeps_existing_memory_data() -> void:
	var data := {
		"version": 2,
		"progress": {"memory": {"1": {"completed": true, "best_score": 800, "best_attempts": 5, "best_time": 21.0}}},
	}
	var migrated := SaveManager.migrate(data)
	Assert.equals(int(migrated.get("version")), 3, "version upgraded")
	Assert.equals(migrated["progress"]["memory"]["1"]["best_score"], 800, "existing memory data is never overwritten")

func test_new_progress_and_round_trip_have_memory_block() -> void:
	var p := ProgressManager.new()
	Assert.equals(p.to_dict().get("memory"), {}, "a new profile serializes an empty memory block")
	p.record_memory_result(1, 1200, 7, 33.5)
	SaveManager.save({"progress": p.to_dict(), "settings": {}}, PATH)
	var loaded := SaveManager.load(PATH)
	Assert.equals(int(loaded.get("version")), 3, "save stamped v3")
	Assert.equals(loaded["progress"]["memory"]["1"],
		{"completed": true, "best_score": 1200, "best_attempts": 7, "best_time": 33.5},
		"memory block on disk")
	var p2 := ProgressManager.new()
	p2.from_dict(loaded["progress"])
	Assert.equals(p2.memory_best(1), p.memory_best(1), "memory record survives round trip")
	Assert.is_true(p2.memory_completed(1), "completed survives")
	_cleanup()

func test_record_memory_result_best_rules() -> void:
	var p := ProgressManager.new()
	Assert.equals(p.memory_best(1), {"completed": false, "best_score": 0, "best_attempts": 0, "best_time": 0.0},
		"empty table defaults")
	Assert.is_true(p.record_memory_result(1, 500, 8, 30.5), "first result is a new record")
	Assert.equals(p.memory_best(1), {"completed": true, "best_score": 500, "best_attempts": 8, "best_time": 30.5},
		"first record stored")
	Assert.is_false(p.record_memory_result(1, 300, 4, 12.0), "lower score is not a record")
	Assert.equals(p.memory_best(1), {"completed": true, "best_score": 500, "best_attempts": 8, "best_time": 30.5},
		"lower score keeps the record's attempts and time")
	Assert.is_false(p.record_memory_result(1, 500, 6, 20.0), "equal score is not a new record")
	Assert.equals(p.memory_best(1)["best_attempts"], 8, "equal score keeps record stats")
	Assert.is_true(p.record_memory_result(1, 900, 10, 44.0), "higher score is a new record")
	Assert.equals(p.memory_best(1), {"completed": true, "best_score": 900, "best_attempts": 10, "best_time": 44.0},
		"new record replaces score and its attempts/time")
	# Returned dictionary is a copy: callers cannot alter the save state.
	var copy := p.memory_best(1)
	copy["best_score"] = 1
	Assert.equals(p.memory_best(1)["best_score"], 900, "memory_best returns a copy")

func test_memory_table_unlock_chain() -> void:
	var p := ProgressManager.new()
	Assert.is_true(p.is_memory_table_unlocked(1), "table 1 unlocked from the start")
	for table in range(2, 6):
		Assert.is_false(p.is_memory_table_unlocked(table), "table %d starts locked" % table)
	Assert.is_false(p.is_memory_table_unlocked(0), "table 0 invalid")
	Assert.is_false(p.is_memory_table_unlocked(6), "table 6 invalid")
	p.record_memory_result(1, 100, 1, 1.0)
	Assert.is_true(p.is_memory_table_unlocked(2), "completing table 1 unlocks table 2")
	Assert.is_false(p.is_memory_table_unlocked(3), "table 3 still locked")
	p.record_memory_result(2, 200, 2, 2.0)
	Assert.is_true(p.is_memory_table_unlocked(3), "completing table 2 unlocks table 3")
	Assert.is_false(p.is_memory_table_unlocked(4), "table 4 still locked")
	Assert.is_false(p.record_memory_result(9, 999, 1, 1.0), "invalid table ignored")
	Assert.is_false(p.memory.has("9"), "invalid table never enters the save")
