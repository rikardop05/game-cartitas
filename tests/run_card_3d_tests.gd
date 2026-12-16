extends SceneTree

## Runs only the two requested CardRender3D suites, without the full test battery.

const SUITE_PATHS := [
	"res://tests/test_card_render_3d.gd",
	"res://tests/test_card_render_3d_alpha.gd",
]

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var total := 0
	var failed := 0
	for path in SUITE_PATHS:
		var suite_name: String = path.get_file().get_basename()
		var suite_script := load(path) as GDScript
		if suite_script == null or not suite_script.can_instantiate():
			failed += 1
			printerr("ERROR %s - failed to load/compile suite" % suite_name)
			continue
		var suite := suite_script.new() as RefCounted
		for method in suite.get_method_list():
			var method_name: String = String(method["name"])
			if not method_name.begins_with("test_"):
				continue
			total += 1
			Assert.clear()
			suite.call(method_name)
			if Assert.failures.is_empty():
				print("PASS %s.%s" % [suite_name, method_name])
			else:
				failed += 1
				for failure in Assert.failures:
					printerr("FAIL %s.%s - %s" % [suite_name, method_name, failure])
	print("CARD 3D TESTS: %d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 else 0)
