extends SceneTree

## W2.4 probe: prints where the portrait footer pieces (Reserve tab, its count, decks, powers, zone)
## land against the visible viewport. Usage: godot --headless --path . --script tests/probe_footer_bounds.gd

const SIZES := [Vector2i(360, 640), Vector2i(360, 740), Vector2i(360, 800)]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var game = root.get_node("Game")
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true
	game.save_path = "user://probe_footer_bounds_save.json"
	game.settings["orientation"] = "portrait"
	for s in SIZES:
		root.size = s
		game.sync_content_scale()
		await _frames(3)
		game.current_level_id = "1"
		game.endless_run = null
		var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
		root.add_child(level)
		await _frames(30)
		var vis := root.get_visible_rect()
		print("== %s visible=%s" % [s, vis])
		print("  children=%d reserve=%s" % [level.get_child_count(), level.find_children("*Reserve*", "", true, false)])
		for n in ["ReserveTab", "ReserveTabCount", "ReserveTabGlyph", "Reserve", "ReserveArt", "ClearingZone", "ZoneSlots", "Powers"]:
			var node := level.find_child(n, true, false) as Control
			if node != null:
				print("  %s global=%s" % [n, node.get_global_rect()])
		level.queue_free()
		await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://probe_footer_bounds_save.json"))
	quit(0)
