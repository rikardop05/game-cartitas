extends SceneTree

## Runs only the Memory game and save/progression suites.

const SUITE_PATHS := [
	'res://tests/test_memory_game.gd',
	'res://tests/test_memory_progress.gd',
]
const THROWAWAY_SAVE := 'user://run_memory_tests_throwaway_save.json'

func _init() -> void:
	var game := root.get_node_or_null('Game')
	var old_save_path := ''
	if game != null:
		old_save_path = game.save_path
		game.save_path = THROWAWAY_SAVE
	var total := 0
	var failed := 0
	var load_failures := 0
	for path in SUITE_PATHS:
		var suite_name: String = str(path).get_file().get_basename()
		var suite_script := load(path) as GDScript
		if suite_script == null or not suite_script.can_instantiate():
			printerr('ERROR %s - failed to load/compile suite' % suite_name)
			failed += 1
			load_failures += 1
			continue
		var suite := suite_script.new() as RefCounted
		var methods: Array[String] = []
		for method in suite.get_method_list():
			var method_name := String(method['name'])
			if method_name.begins_with('test_'):
				methods.append(method_name)
		if methods.is_empty():
			printerr('ERROR %s - no tests found' % suite_name)
			failed += 1
			load_failures += 1
			continue
		for method_name in methods:
			Assert.clear()
			total += 1
			suite.call(method_name)
			if Assert.failures.is_empty():
				print('PASS %s.%s' % [suite_name, method_name])
			else:
				failed += 1
				for failure in Assert.failures:
					printerr('FAIL %s.%s - %s' % [suite_name, method_name, failure])
	print('MEMORY TESTS: %d tests, %d failed, %d load failures' % [total, failed, load_failures])
	if game != null and is_instance_valid(game):
		game.save_path = old_save_path
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	quit(1 if failed > 0 else 0)
