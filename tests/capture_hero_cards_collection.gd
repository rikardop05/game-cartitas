extends SceneTree

## Windowed visual evidence for the Hero Card Collection + menu button. Requires a GPU renderer.
## godot --path . --script res://tests/capture_hero_cards_collection.gd

const OUT_DIR := "res://docs/visual-reference/hero_cards"
const LANDSCAPE := Vector2i(1280, 720)
const PORTRAIT := Vector2i(720, 1280)
const THROWAWAY_SAVE := "user://hero_cards_capture_save.json"

var _game: Node
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("Game autoload unavailable")
		quit(1)
		return
	_game.save_path = THROWAWAY_SAVE
	_game.set_locale("pt")
	_seed_progress()
	for orientation in ["landscape", "portrait"]:
		await _set_window(orientation, LANDSCAPE if orientation == "landscape" else PORTRAIT)
		await _capture_menu(orientation)
		await _capture_collection(orientation)
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	quit(0 if _failures.is_empty() else 1)

# 6 Levels won: cards at L1/L2/L3/L5 (L2 already seen), L4 and L6 won with fewer stars.
func _seed_progress() -> void:
	_game.progress = ProgressManager.new()
	for level in [1, 2, 3, 4, 5, 6]:
		var stars := 2 if level == 4 else (1 if level == 6 else 3)
		_game.progress.record_victory(str(level), stars, [])
		_game.progress.grant_hero_card(str(level), stars, LevelLoader.hero_card_for_level(str(level)))
	_game.progress.mark_seen("l02_wolf_ranger")

func _capture_menu(orientation: String) -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_for("PlayButton")
	await _frames(8)
	await _shot("menu_%s" % orientation)

func _capture_collection(orientation: String) -> void:
	_game.open_collection("l05_owl", "menu")
	await _wait_for("CollectionGrid")
	await _frames(14)
	await _shot("collection_%s" % orientation)
	var slot := current_scene.find_child("Slot_l01_cat", true, false) as BaseButton
	if slot != null:
		slot.pressed.emit()
		await _frames(6)
		await _shot("collection_detail_%s" % orientation)

func _wait_for(child_name: String) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 15000:
		await process_frame
		if current_scene != null and current_scene.find_child(child_name, true, false) != null:
			return
	_failures.append("timeout waiting for %s" % child_name)

func _set_window(orientation: String, window_size: Vector2i) -> void:
	_game.settings["orientation"] = orientation
	_game.apply_orientation()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(window_size)
	root.size = window_size
	await _frames(3)

func _shot(shot_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, shot_name]
	if image.save_png(path) != OK:
		_failures.append("could not save %s" % path)
	else:
		print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

func _frames(count: int) -> void:
	for _i in count:
		await process_frame
