extends SceneTree

## F7 part 1 captures: the delivered final art in context, at 1080x2220 portrait and
## 2220x1080 landscape, saved in docs/qa/assets-f7/.
## Windowed (GPU) run, never --headless:
##   godot --path . --script res://tests/capture_assets_f7.gd [out_dir]
## Shots per view:
##  - level21_locks        real L21 (vine chains)
##  - level24_locks_orders real L24 (vine + stone chains, Hero Order)
##  - level26_gust         real L26 (gust counter)
##  - combo_start/peak/middle/end  four frames of the combo burst sheet over the L26 board
##  - invasion_warning      gust/invasion test Level after 3 plays (warning + landed invader)
##  - memory_table1        table 1: a matched pair, one face-up card, the rest card backs
##  - memory_table5        table 5: a matched pair and a Joker face up
##  - map_memory_button    world map with the Memory medallion
##  - collection_final_art2 / _open  Collection entry unlocked + the full final art
##  - crops/<tag>          1:1 detail crops (chains, order plate, gust medallion, invasion
##                        warning over the deck, map Memory button, Memory back and Joker),
##                        saved under docs/qa/assets-f7/crops/

const VIEWS := [
	{"tag": "portrait", "orientation": "portrait", "window": Vector2i(1080, 2220)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(2220, 1080)},
]
const OUT := "res://docs/qa/assets-f7"
const SAVE := "user://capture_assets_f7_save.json"
const MEMORY_SEED := 20261214
const LocksOrdersLevel := preload("res://tests/locks_orders_level.gd")
const GustInvasionLevel := preload("res://tests/gust_invasion_level.gd")

var _game: Node
var _out := ""
var _view_tag := ""
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_until(predicate: Callable, limit: int = 1800) -> bool:
	for i in limit:
		if predicate.call():
			return true
		await process_frame
	return false

func _wait_level() -> bool:
	return await _wait_until(func():
		return current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node_or_null("Game")
	if _game == null:
		printerr("CAPTURE ASSETS F7 FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate()
	_game.save_path = SAVE
	_game.progress = ProgressManager.new()
	LevelLoader.deterministic = true
	for view in VIEWS:
		await _set_view(view)
		_game.progress = ProgressManager.new()
		await _capture_levels()
		await _capture_memory()
		await _capture_map()
		await _capture_collection()
	LevelLoader.deterministic = false
	_game.settings = saved_settings
	_game.progress = saved_progress
	_game.save_path = saved_path
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if _failures.is_empty():
		print("CAPTURE ASSETS F7 OK dir=%s" % _out)
		quit(0)
		return
	for failure in _failures:
		printerr("CAPTURE ASSETS F7 FAIL: " + failure)
	quit(1)

func _set_view(view: Dictionary) -> void:
	_view_tag = str(view["tag"])
	_game.settings["orientation"] = str(view["orientation"])
	_game.apply_orientation()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(view["window"])
	root.size = view["window"]
	_game.sync_content_scale()
	await _frames(6)
	print("VIEW %s requested=%s viewport=%s" % [_view_tag, str(view["window"]), str(root.get_texture().get_size())])

func _shot(tag: String, dir: String = "") -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var base := dir if dir != "" else _out
	DirAccess.make_dir_recursive_absolute(base)
	var path := "%s/%s_%s.png" % [base, tag, _view_tag]
	var err := image.save_png(path)
	if err != OK:
		_failures.append("%s: could not save %s (err %d)" % [_view_tag, path, err])
	else:
		print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

# 1:1 detail crop of a control (no downscale), saved under docs/qa/assets-f7/crops/ (or `dir`).
func _crop_control(control: Control, tag: String, dir: String = "") -> void:
	if control == null or not is_instance_valid(control):
		_failures.append("%s: no control for crop %s" % [_view_tag, tag])
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var transform := root.get_final_transform()
	var rect := control.get_global_rect()
	var origin := transform * rect.position
	var k := transform.get_scale()
	var crop := Rect2i(Vector2i(roundi(origin.x), roundi(origin.y)),
		Vector2i(roundi(rect.size.x * k.x), roundi(rect.size.y * k.y)))
	crop = crop.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if crop.size.x <= 0 or crop.size.y <= 0:
		_failures.append("%s: empty crop for %s" % [_view_tag, tag])
		return
	var base := dir if dir != "" else "%s/crops" % _out
	DirAccess.make_dir_recursive_absolute(base)
	var path := "%s/%s_%s.png" % [base, tag, _view_tag]
	var err := image.get_region(crop).save_png(path)
	if err != OK:
		_failures.append("%s: could not save crop %s (err %d)" % [_view_tag, path, err])
	else:
		print("CROP %s %dx%d" % [path, crop.size.x, crop.size.y])

func _part2_dir() -> String:
	return "%s/part2" % _out

func _clean_level_ui(scene: Node) -> void:
	for node in scene.find_children("*", "Control", true, false):
		(node as Control).tooltip_text = ""
	if scene.get("_pause_open") == true:
		scene.call("_close_pause")
		await _frames(3)
	var mascot: Node = scene.find_child("Mascot", true, false)
	if mascot != null and mascot.has_method("hide_bubble"):
		mascot.call("hide_bubble", true)
	await _frames(4)

func _open_level(level_id: String, override: Dictionary = {}) -> Node:
	var level_script = load("res://scripts/ui/level_screen.gd")
	level_script.test_level_override = override
	_game.endless_run = null
	_game.tutorial_active = false
	_game.current_level_id = level_id
	change_scene_to_file("res://scenes/level.tscn")
	var loaded := await _wait_level()
	if not loaded:
		_failures.append("%s: Level %s did not open" % [_view_tag, level_id])
		level_script.test_level_override = {}
		return null
	var scene = current_scene
	var settled := await _wait_until(func():
		return not scene.is_dealing() and scene.find_child("IntroOverlay", true, false) == null)
	if not settled:
		_failures.append("%s: Level %s did not settle" % [_view_tag, level_id])
	await _frames(30)
	await _clean_level_ui(scene)
	return scene

func _capture_levels() -> void:
	var scene := await _open_level("21")
	if scene != null:
		await _shot("level21_locks")
		await _crop_control(_lock_overlay(scene, _first_locked_id(scene, "vine")), "chain_vine")
	scene = await _open_level("24")
	if scene != null:
		await _shot("level24_locks_orders")
		await _crop_control(_lock_overlay(scene, _first_locked_id(scene, "stone")), "chain_stone")
		await _crop_control(scene.find_child("OrderPlate", true, false) as Control, "order_plate")
		await _crop_control(scene.find_child("OrderPlate", true, false) as Control, "order_plate_after", _part2_dir())
	scene = await _open_level("26")
	if scene != null:
		await _shot("level26_gust")
		await _crop_control(scene.find_child("GustCounter", true, false) as Control, "gust_counter")
		await _capture_combo_frames(scene)
	scene = await _open_level("28", GustInvasionLevel.build())
	if scene != null:
		await _capture_invasion_warning(scene)
	var level_script = load("res://scripts/ui/level_screen.gd")
	level_script.test_level_override = {}

func _lock_overlay(scene: Node, card_id: String) -> Control:
	var node := (scene.get("_board_nodes") as Dictionary).get(card_id) as Button
	if node == null or node.get_child_count() == 0:
		return null
	var face := node.get_child(0) as Control
	return face.get_node_or_null("LockOverlay") as Control if face != null else null

func _first_locked_id(scene: Node, kind: String) -> String:
	var controller: GameController = scene.get("controller")
	for card in controller.board.active_cards():
		if card.lock_kind == kind:
			return card.id
	return ""

# Drives three card plays so the state shows the gust counter about to fire, the Deck B invasion
# warning and the first invader already landed (same recipe as capture_gust_invasion.gd).
func _capture_invasion_warning(scene: Node) -> void:
	scene.call("_on_card", "cat1")
	await _frames(30)
	scene.call("_on_card", "wolf1")
	await _wait_until(func():
		return int(scene.get("invasion_landings")) >= 1 and (scene.get("_deal_nodes") as Dictionary).is_empty())
	await _frames(20)
	scene.call("_on_card", "gem1")
	await _frames(40)
	await _clean_level_ui(scene)
	await _shot("invasion_warning")
	var mark := scene.find_child("InvasionWarning", true, false) as Control
	if mark != null:
		await _crop_control(mark.get_parent() as Control, "invasion_warning_deck")
		await _crop_control(mark.get_parent() as Control, "invasion_warning_deck_after", _part2_dir())

# --- combo burst frames -----------------------------------------------------------------------

# Frame indices shown: start, the brightest (peak) frame, the middle and the end.
func _combo_frame_indices() -> Array:
	var info := UiHelpers.combo_burst_info()
	var grid := Vector2i(int(info["hframes"]), int(info["vframes"]))
	var frames := int(info["frame_count"])
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/ui/fx/combo_burst/combo_burst.png")) != OK:
		return [0, frames / 3, frames * 2 / 3, frames - 1]
	var cell := Vector2i(image.get_width() / grid.x, image.get_height() / grid.y)
	var best := 0
	var best_sum := -1.0
	for f in frames:
		var origin := Vector2i(f % grid.x, f / grid.x) * cell
		var total := 0.0
		for y in range(0, cell.y, 8):
			for x in range(0, cell.x, 8):
				total += image.get_pixel(origin.x + x, origin.y + y).a
		if total > best_sum:
			best_sum = total
			best = f
	var middle := frames / 2
	if middle == best:
		middle = mini(frames - 1, best + 2)
	return [0, best, middle, frames - 1]

func _capture_combo_frames(scene: Node) -> void:
	var indices := _combo_frame_indices()
	var labels := ["combo_start", "combo_peak", "combo_middle", "combo_end"]
	var texture := UiHelpers.hires_texture("res://assets/ui/fx/combo_burst/combo_burst.png")
	var info := UiHelpers.combo_burst_info()
	var grid := Vector2i(int(info["hframes"]), int(info["vframes"]))
	var cell := texture.get_size() / Vector2(grid)
	var center: Vector2 = (scene.get("board_container") as Control).get_global_rect().get_center()
	var drawn: float = 130.0 / float(info["peak_span"])
	for i in indices.size():
		var frame := int(indices[i])
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(frame % grid.x, frame / grid.x) * cell, cell)
		var node := TextureRect.new()
		node.name = "ComboFrameCapture"
		node.texture = atlas
		node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		node.stretch_mode = TextureRect.STRETCH_SCALE
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.size = Vector2.ONE * drawn
		scene.call("_fx").add_child(node)
		node.global_position = center - node.size * 0.5
		await _frames(3)
		await _shot("%s_f%d" % [labels[i], frame])
		node.queue_free()
		await _frames(2)

# --- Memory, map and Collection -----------------------------------------------------------------

# Opens a scene in place of the previous one (nothing of the old screen stays under it) and
# waits for it to settle before any capture.
func _open_scene(path: String, scene_name: String) -> Node:
	change_scene_to_file(path)
	var opened := await _wait_until(func(): return current_scene != null and current_scene.name == scene_name)
	if not opened:
		_failures.append("%s: scene %s did not open" % [_view_tag, scene_name])
		return null
	await _frames(40)
	return current_scene

func _capture_memory() -> void:
	for table in [1, 5]:
		var scene := await _open_scene("res://scenes/memory.tscn", "MemoryScreen")
		if scene == null:
			continue
		scene.call("start_table", table, MEMORY_SEED)
		await _frames(3)
		var game: MemoryGame = scene.get("game")
		var pair := _find_memory_pair(game)
		if pair.size() == 2:
			for index in pair:
				var button := scene.find_child("Card_%d" % int(index), true, false) as Button
				if button != null:
					button.pressed.emit()
				await _frames(1)
			await _frames(3)
		# One single card stays face up next to the matched pair: the Joker on table 5 (so the
		# card back and the Joker face are both visible), a normal face on table 1.
		var single := -1
		for i in game.card_count():
			if game.card_state(i) != MemoryGame.CardState.DOWN:
				continue
			if (table == 5) == (game.card_type(i) == MemoryGame.JOKER_TYPE):
				single = i
				break
		if single >= 0:
			var single_button := scene.find_child("Card_%d" % single, true, false) as Button
			if single_button != null:
				single_button.pressed.emit()
		await _frames(33)
		if bool(scene.get("_paused")):
			scene.call("_close_pause")
			await _frames(3)
		var mascot: Node = scene.find_child("Mascot", true, false)
		if mascot != null and mascot.has_method("hide_bubble"):
			mascot.call("hide_bubble", true)
		await _frames(2)
		await _shot("memory_table%d" % table)
		if table == 1:
			await _capture_memory_burst_frames(scene)
		for i in game.card_count():
			if game.card_state(i) == MemoryGame.CardState.DOWN:
				await _crop_control(scene.find_child("Card_%d" % i, true, false) as Control, "memory_table%d_back" % table)
				break
		if table == 5:
			for i in game.card_count():
				if game.card_type(i) == MemoryGame.JOKER_TYPE:
					await _crop_control(scene.find_child("Card_%d" % i, true, false) as Control, "memory_table5_joker")
					break

func _find_memory_pair(game: MemoryGame) -> Array[int]:
	for i in game.card_count():
		if game.card_state(i) != MemoryGame.CardState.DOWN:
			continue
		var card_type := game.card_type(i)
		if card_type == MemoryGame.JOKER_TYPE:
			continue
		for j in range(i + 1, game.card_count()):
			if game.card_state(j) == MemoryGame.CardState.DOWN and game.card_type(j) == card_type:
				return [i, j]
	return []

# Four frames of the pair explosion (start, peak, middle, end) drawn over a Memory card, with the
# same drawn size the Memory screen uses (ComboBurstFx, peak covering the card).
func _capture_memory_burst_frames(scene: Node) -> void:
	var indices := _combo_frame_indices()
	var labels := ["memory_combo_start", "memory_combo_peak", "memory_combo_middle", "memory_combo_end"]
	var texture := UiHelpers.hires_texture("res://assets/ui/fx/combo_burst/combo_burst.png")
	var info := UiHelpers.combo_burst_info()
	var grid := Vector2i(int(info["hframes"]), int(info["vframes"]))
	var cell := texture.get_size() / Vector2(grid)
	var card := scene.find_child("Card_0", true, false) as Button
	if card == null:
		_failures.append("%s: no Memory card for the burst frames" % _view_tag)
		return
	var drawn: float = ComboBurstFx.peak_width_for_card(card.size.x) / float(info["peak_span"])
	var center := card.get_global_rect().get_center()
	var layout: Control = scene.get("_layout")
	for i in indices.size():
		var frame := int(indices[i])
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(frame % grid.x, frame / grid.x) * cell, cell)
		var node := TextureRect.new()
		node.texture = atlas
		node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		node.stretch_mode = TextureRect.STRETCH_SCALE
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.z_index = 1800
		node.size = Vector2.ONE * drawn
		layout.add_child(node)
		node.global_position = center - node.size * 0.5
		await _frames(3)
		await _shot(labels[i], _part2_dir())
		node.queue_free()
		await _frames(2)

func _capture_map() -> void:
	var map := await _open_scene("res://scenes/level_select.tscn", "LevelSelectMap")
	if map == null:
		return
	await _shot("map_memory_button")
	await _crop_control(map.find_child("MemoryButton", true, false) as Control, "map_memory_button")

func _capture_collection() -> void:
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rewards.json"))["final_art"]
	_game.progress = ProgressManager.new()
	for level in range(1, 31):
		var id := str(level)
		_game.progress.record_victory(id, 3, [])
		_game.progress.grant_hero_card(id, 3, LevelLoader.hero_card_for_level(id))
		_game.progress.grant_medal(id, 3, LevelLoader.hero_card_for_level(id))
	_game.progress.mark_final_art_shown(str(rule["id"]))
	_game.collection_highlight = ""
	_game.collection_return = "menu"
	change_scene_to_file("res://scenes/collection.tscn")
	var opened := await _wait_until(func():
		return current_scene != null and (current_scene.name == "Collection"
			or current_scene.find_child("CollectionGrid", true, false) != null))
	if not opened:
		_failures.append("%s: Collection did not open" % _view_tag)
		return
	await _frames(15)
	await _shot("collection_final_art2")
	var entry := current_scene.find_child("FinalArtEntry", true, false) as Button
	if entry != null:
		entry.pressed.emit()
		await _frames(5)
		await _shot("collection_final_art2_open")
		# Close the full-screen view again: it outlives the Collection scene and would sit over
		# the next view's map capture.
		var esc := InputEventAction.new()
		esc.action = "ui_cancel"
		esc.pressed = true
		current_scene.call("_unhandled_input", esc)
		await _frames(4)
