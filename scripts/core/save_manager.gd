class_name SaveManager
extends RefCounted

const DEFAULT_PATH := "user://save.json"

# Schema version stamped on every write ("version" at the root of the save).
#   v1: saves written before the field existed (no "version" key).
#   v2: progress.tutorial_done (bool) and progress.hints_seen ({hint_id: times shown}).
#   v3: progress.memory ({table: {completed, best_score, best_attempts, best_time}}).
const CURRENT_VERSION := 3
# Last good save, refreshed before every write; restored when the main file is corrupt.
const BACKUP_SUFFIX := ".bak"
# A corrupt main file is kept here (overwritten each time) instead of being thrown away.
const CORRUPT_SUFFIX := ".corrupt"

# Writes to a temp file first and swaps it in, so a crash mid-write never
# leaves a truncated save behind. The save being replaced is copied to the backup
# first, but only when it still parses, so a corrupt file never overwrites the last good backup.
static func save(data: Dictionary, path: String = DEFAULT_PATH) -> bool:
	var stamped := data.duplicate()
	stamped["version"] = CURRENT_VERSION
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: cannot write %s (error %d)" % [tmp_path, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(stamped, "	"))
	f.close()
	if FileAccess.file_exists(path) and _read(path) != null:
		var copy_err := DirAccess.copy_absolute(_global(path), _global(path + BACKUP_SUFFIX))
		if copy_err != OK:
			push_warning("SaveManager: cannot back up %s (error %d)" % [path, copy_err])
	var err := DirAccess.rename_absolute(_global(tmp_path), _global(path))
	if err != OK:
		push_error("SaveManager: cannot replace %s (error %d)" % [path, err])
		return false
	return true

# Returns the save migrated to CURRENT_VERSION, or {} when there is none.
# A missing file is a fresh profile (deleting the save is how progress is reset), so the backup
# is only used when the main file exists but is unreadable: the corrupt file is kept aside, the
# backup is copied back in place and loaded, so the player keeps their progress.
static func load(path: String = DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data = _read(path)
	if data != null:
		return migrate(data)
	var backup_path := path + BACKUP_SUFFIX
	var backup = _read(backup_path) if FileAccess.file_exists(backup_path) else null
	if backup == null:
		push_warning("SaveManager: ignoring unreadable save %s (no usable backup)" % path)
		return {}
	DirAccess.copy_absolute(_global(path), _global(path + CORRUPT_SUFFIX))
	var restore_err := DirAccess.copy_absolute(_global(backup_path), _global(path))
	if restore_err != OK:
		push_warning("SaveManager: cannot restore %s from its backup (error %d)" % [path, restore_err])
	push_warning("SaveManager: %s was unreadable; restored the backup (corrupt copy kept as %s)" % [path, path + CORRUPT_SUFFIX])
	return migrate(backup)

# Brings a parsed save up to CURRENT_VERSION in place. Missing fields get their defaults; values
# already present are never overwritten. A save from a newer build is returned unchanged.
static func migrate(data: Dictionary) -> Dictionary:
	var raw_version = data.get("version", 1)
	var version := int(raw_version) if (raw_version is int or raw_version is float) else 1
	if version < 2:
		var progress = data.get("progress")
		if progress is Dictionary:
			# Players who already finished a Level are not walked through the tutorial again.
			if not progress.has("tutorial_done"):
				progress["tutorial_done"] = _any_level_completed(progress.get("levels", {}))
			if not progress.has("hints_seen"):
				progress["hints_seen"] = {}
		version = 2
	if version < 3:
		var progress_v3 = data.get("progress")
		if progress_v3 is Dictionary and not progress_v3.has("memory"):
			progress_v3["memory"] = {}
		version = 3
	data["version"] = version
	return data

static func _any_level_completed(levels) -> bool:
	if not (levels is Dictionary):
		return false
	for key in levels:
		var entry = levels[key]
		if entry is Dictionary and bool(entry.get("completed", false)):
			return true
	return false

# The parsed root Dictionary, or null when the file cannot be read or is not a JSON object.
static func _read(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("SaveManager: cannot read %s (error %d)" % [path, FileAccess.get_open_error()])
		return null
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return null
	return json.data

static func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path)
