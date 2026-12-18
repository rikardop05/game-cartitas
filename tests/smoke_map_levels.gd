extends SceneTree

# Map campaign level count: derived from the shipped Level files as the consecutive run from 1,
# capped at LEVEL_COUNT. Runs deferred so the Game autoload/global names are registered when the
# map script is loaded (same pattern as the other map smokes).

var _failures: Array[String] = []

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)

func _ids(from: int, to: int) -> Array:
	var ids: Array = []
	for i in range(from, to + 1):
		ids.append(str(i))
	return ids

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var map_script = load("res://scripts/ui/level_select_map.gd")
	_check(map_script != null, "level_select_map.gd loads")
	if map_script != null:
		_check(map_script.playable_level_count(_ids(1, 15)) == 15, "[1..15] -> 15")
		_check(map_script.playable_level_count(_ids(1, 17)) == 17, "[1..17] -> 17")
		var with_hole := _ids(1, 15)
		with_hole.append("17")
		_check(map_script.playable_level_count(with_hole) == 15, "gap at 16 stops at 15")
		_check(map_script.playable_level_count(["2", "3"]) == 0, "no Level 1 -> 0")
		_check(map_script.playable_level_count([]) == 0, "empty list -> 0")
		_check(map_script.playable_level_count(_ids(1, 30)) == 30, "[1..30] -> 30")
		_check(map_script.playable_level_count(_ids(1, 31)) == 30, "[1..31] capped at 30")
		_check(map_script.playable_level_count(_ids(1, 40)) == 30, "[1..40] capped at LEVEL_COUNT")
		var reversed := _ids(1, 16)
		reversed.reverse()
		_check(map_script.playable_level_count(reversed) == 16, "order does not matter")
		_check(map_script.playable_level_count([1, 2, 3]) == 3, "int ids work too")
		var with_junk := _ids(1, 15)
		with_junk.append("not_a_level")
		_check(map_script.playable_level_count(with_junk) == 15, "non-numeric ids are ignored")
		_check(map_script.playable_level_count(LevelLoader.load_all_level_ids()) == 30, "shipped Levels 1-30 give 30 playable")
	if _failures.is_empty():
		print("SMOKE MAP LEVELS OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)
