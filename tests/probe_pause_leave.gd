extends SceneTree

## Diagnostic (not in the battery): opens a Level, the pause menu, taps "Quit" twice and reports
## which scene is current afterwards. Usage: godot --path . --script res://tests/probe_pause_leave.gd

const SAVE := "user://probe_pause_leave_save.json"

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var game: Node = root.get_node("Game")
	var saved_path: String = game.save_path
	game.save_path = SAVE
	LoadingScreen._test_minimum_seconds = 0.1
	var p := ProgressManager.new()
	p.tutorial_done = true
	game.progress = p
	game.start_level("1", false)
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen":
			break
	var level := current_scene
	for i in 1200:
		await process_frame
		if level != null and bool(level.get("deal_complete")):
			break
	await _frames(10)
	print("PROBE scene=", level.name if level else "null")
	level.call("_open_pause")
	await _frames(10)
	print("PROBE pause_open=", level.get("_pause_open"), " tree_paused=", paused)
	level.call("_on_pause_leave")
	await _frames(5)
	print("PROBE armed=", level.get("_pause_armed"))
	level.call("_on_pause_leave")
	await _frames(120)
	print("PROBE after_leave scene=", current_scene.name if current_scene else "null", " tree_paused=", paused)
	game.save_path = saved_path
	for suffix in ["", ".bak", ".corrupt"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	quit(0)
