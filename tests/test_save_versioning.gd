extends RefCounted

# W3.5: versioned save, v1 -> v2 migration and backup/rollback when the save is corrupt.

const PATH := "user://test_save_versioning.json"

func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _read_raw(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""

func _cleanup() -> void:
	for suffix in ["", SaveManager.BACKUP_SUFFIX, SaveManager.CORRUPT_SUFFIX, ".tmp"]:
		var p: String = PATH + suffix
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _v1_save(completed: bool) -> Dictionary:
	return {
		"progress": {
			"inventory": {"hold": 3, "undo": 3, "refresh": 2},
			"levels": {"1": {"completed": completed, "stars": 2 if completed else 0}},
			"unlocked_level": 2 if completed else 1,
			"endless_best": 0,
			"endless_best_rounds": 0,
			"collection": {},
		},
		"settings": {"locale": "pt"},
	}

func test_save_stamps_the_current_version() -> void:
	_cleanup()
	Assert.is_true(SaveManager.save({"settings": {}}, PATH), "save written")
	var on_disk = JSON.parse_string(_read_raw(PATH))
	Assert.equals(int(on_disk.get("version", -1)), SaveManager.CURRENT_VERSION, "version field on disk")
	var data := {"a": 1}
	SaveManager.save(data, PATH)
	Assert.is_false(data.has("version"), "the caller's dictionary is not modified")
	_cleanup()

func test_v1_save_with_progress_migrates_to_tutorial_done() -> void:
	_cleanup()
	_write_raw(PATH, JSON.stringify(_v1_save(true)))
	var loaded := SaveManager.load(PATH)
	Assert.equals(loaded.get("version"), SaveManager.CURRENT_VERSION, "migrated to the current version")
	Assert.equals(loaded["progress"].get("tutorial_done"), true, "a player with a completed Level skips the tutorial")
	Assert.equals(loaded["progress"].get("hints_seen"), {}, "hints_seen defaults to empty")
	Assert.equals(int(loaded["progress"].get("unlocked_level")), 2, "existing progress is kept")
	_cleanup()

func test_v1_save_without_progress_gets_tutorial() -> void:
	_cleanup()
	_write_raw(PATH, JSON.stringify(_v1_save(false)))
	var loaded := SaveManager.load(PATH)
	Assert.equals(loaded["progress"].get("tutorial_done"), false, "no completed Level: the tutorial still runs")
	_cleanup()

func test_migration_never_overwrites_present_fields() -> void:
	var data := _v1_save(true)
	data["progress"]["tutorial_done"] = false
	data["progress"]["hints_seen"] = {"covered_card": 2}
	var migrated := SaveManager.migrate(data)
	Assert.equals(migrated["progress"]["tutorial_done"], false, "tutorial_done kept")
	Assert.equals(migrated["progress"]["hints_seen"], {"covered_card": 2}, "hints_seen kept")

func test_migration_tolerates_odd_shapes() -> void:
	Assert.equals(SaveManager.migrate({}), {"version": SaveManager.CURRENT_VERSION}, "empty save")
	Assert.equals(SaveManager.migrate({"progress": [1, 2]})["progress"], [1, 2], "non-dict progress left alone")
	var odd := SaveManager.migrate({"version": "x", "progress": {"levels": [1]}})
	Assert.equals(odd["progress"]["tutorial_done"], false, "non-dict levels count as none completed")
	var future := SaveManager.migrate({"version": 99, "progress": {}})
	Assert.equals(future["version"], 99, "a newer save keeps its version")
	Assert.is_false(future["progress"].has("tutorial_done"), "a newer save is not migrated")

func test_progress_manager_loads_a_v1_save() -> void:
	_cleanup()
	_write_raw(PATH, JSON.stringify(_v1_save(true)))
	var p := ProgressManager.new()
	p.from_dict(SaveManager.load(PATH)["progress"])
	Assert.is_true(p.is_level_completed(1), "v1 progress loads through ProgressManager")
	_cleanup()

func test_save_keeps_a_backup_of_the_previous_save() -> void:
	_cleanup()
	SaveManager.save({"n": 1}, PATH)
	Assert.is_false(FileAccess.file_exists(PATH + SaveManager.BACKUP_SUFFIX), "first save has nothing to back up")
	SaveManager.save({"n": 2}, PATH)
	var backup = JSON.parse_string(_read_raw(PATH + SaveManager.BACKUP_SUFFIX))
	Assert.equals(int(backup.get("n", -1)), 1, "backup holds the previous save")
	_cleanup()

func test_corrupt_save_restores_the_backup() -> void:
	_cleanup()
	SaveManager.save(_v1_save(true), PATH)
	SaveManager.save(_v1_save(true), PATH)  # backup now holds a good save
	_write_raw(PATH, "{\"progress\": {\"levels\": ")  # truncated write
	var loaded := SaveManager.load(PATH)
	Assert.equals(int(loaded.get("progress", {}).get("unlocked_level", -1)), 2, "progress comes back from the backup")
	Assert.is_true(FileAccess.file_exists(PATH + SaveManager.CORRUPT_SUFFIX), "corrupt file kept aside")
	Assert.equals(_read_raw(PATH + SaveManager.CORRUPT_SUFFIX), "{\"progress\": {\"levels\": ", "corrupt copy is the broken file")
	Assert.equals(int(SaveManager.load(PATH).get("progress", {}).get("unlocked_level", -1)), 2, "main file repaired on disk")
	_cleanup()

func test_corrupt_save_never_overwrites_the_backup() -> void:
	_cleanup()
	SaveManager.save({"n": 1}, PATH)
	SaveManager.save({"n": 2}, PATH)  # backup = n1
	_write_raw(PATH, "[not a dict]")
	SaveManager.save({"n": 3}, PATH)  # the corrupt main file must not become the backup
	var backup = JSON.parse_string(_read_raw(PATH + SaveManager.BACKUP_SUFFIX))
	Assert.equals(int(backup.get("n", -1)), 1, "backup still holds the last good save")
	Assert.equals(int(SaveManager.load(PATH).get("n", -1)), 3, "new save written")
	_cleanup()

func test_corrupt_save_without_backup_falls_back_to_empty() -> void:
	_cleanup()
	_write_raw(PATH, "{broken")
	Assert.equals(SaveManager.load(PATH), {}, "no backup: fresh profile, no crash")
	_cleanup()

func test_missing_save_does_not_resurrect_the_backup() -> void:
	_cleanup()
	SaveManager.save({"n": 1}, PATH)
	SaveManager.save({"n": 2}, PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	Assert.equals(SaveManager.load(PATH), {}, "deleting the save resets progress")
	_cleanup()
