extends SceneTree

# Windowed captures of tables 5 and 1 (portrait + landscape) for visual review, saved in
# docs/qa/memory/.
# Usage: godot --path . --script res://tests/capture_memory.gd [out_dir]

const VIEWS := [
	{"tag": "portrait", "orientation": "portrait", "window": Vector2i(540, 960)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(1280, 720)},
]
const CAPTURE_SEED := 20261214

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _find_pair(game: MemoryGame) -> Array[int]:
	for i in game.card_count():
		if game.card_state(i) != MemoryGame.CardState.DOWN:
			continue
		var t := game.card_type(i)
		if t == MemoryGame.JOKER_TYPE:
			continue
		for j in range(i + 1, game.card_count()):
			if game.card_state(j) == MemoryGame.CardState.DOWN and game.card_type(j) == t:
				return [i, j]
	return []

func _find_joker(game: MemoryGame) -> int:
	for i in game.card_count():
		if game.card_type(i) == MemoryGame.JOKER_TYPE and game.card_state(i) == MemoryGame.CardState.DOWN:
			return i
	return -1

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/memory"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_settings: Dictionary = game.settings.duplicate()
	game.save_path = "user://capture_memory_save.json"
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		for table in [5, 1]:
			var scene := (load("res://scenes/memory.tscn") as PackedScene).instantiate()
			root.add_child(scene)
			await _frames(5)
			scene.call("start_table", table, CAPTURE_SEED)
			await _frames(3)
			var g: MemoryGame = scene.get("game")
			# Show one matched pair, one face-up card and (table 5) one joker; the rest stay face down.
			var pair := _find_pair(g)
			if pair.size() == 2:
				var b0 := scene.find_child("Card_%d" % pair[0], true, false) as Button
				var b1 := scene.find_child("Card_%d" % pair[1], true, false) as Button
				if b0 != null:
					b0.pressed.emit()
				await _frames(1)
				if b1 != null:
					b1.pressed.emit()
				await _frames(2)
			var joker := _find_joker(g)
			if joker >= 0:
				var bj := scene.find_child("Card_%d" % joker, true, false) as Button
				if bj != null:
					bj.pressed.emit()
				await _frames(2)
			await _frames(30)
			# A window focus-out in the capture environment can auto-pause the screen; close it for the shot.
			if bool(scene.get("_paused")):
				scene.call("_close_pause")
				await _frames(3)
			var mascot: Node = scene.find_child("Mascot", true, false)
			if mascot != null and mascot.has_method("hide_bubble"):
				mascot.call("hide_bubble", true)
			await _frames(2)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/memory_table%d_%s.png" % [out, table, str(view["tag"])])
			scene.queue_free()
			await process_frame
	# Map captures showing the dedicated Memory button (portrait + landscape).
	var saved_progress = game.progress
	game.progress = ProgressManager.new()
	for view in VIEWS:
		game.settings["orientation"] = view["orientation"]
		game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		await _frames(4)
		var map := (load("res://scenes/level_select.tscn") as PackedScene).instantiate()
		root.add_child(map)
		await _frames(12)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/memory_map_%s.png" % [out, str(view["tag"])])
		map.queue_free()
		await process_frame
	game.progress = saved_progress
	game.settings = saved_settings
	if FileAccess.file_exists("user://capture_memory_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_memory_save.json"))
	quit(0)
