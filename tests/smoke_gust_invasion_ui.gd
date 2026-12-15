extends SceneTree

# F5b UI smoke: Vendaval HUD counter/effect/veil flip and Invasion warning/drop/touch order on
# the real LevelScreen, using the in-memory Level in tests/gust_invasion_level.gd.

const THROWAWAY_SAVE := "user://smoke_gust_invasion_ui_save.json"
const STEP_TIMEOUT_MS := 30000
const GustInvasionLevel := preload("res://tests/gust_invasion_level.gd")
const MechanicArt := preload("res://scripts/ui/mechanic_art.gd")
const CardBackArt := preload("res://scripts/ui/card_back_art.gd")

var _failures: Array[String] = []
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		_fail("Game autoload not available")
		_finish()
		return
	_game.save_path = THROWAWAY_SAVE
	_remove_throwaway_save()
	_game.progress = ProgressManager.new()
	# First-time mechanic tutorials are covered by smoke_mechanic_tutorials.gd.
	for key in ["tut_gust", "tut_invasion"]:
		_game.progress.note_hint(key)
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.tutorial_active = false
	_game.settings["orientation"] = "landscape"
	_game.settings["mascot"] = true
	_game.apply_orientation()
	root.size = Vector2i(640, 360)
	_game.sync_content_scale()
	_game.set_locale("pt")
	_game.current_level_id = "28"
	var level_script = load("res://scripts/ui/level_screen.gd")
	if level_script == null:
		_fail("could not load the Level screen script")
		_finish()
		return
	level_script.test_level_override = GustInvasionLevel.build()
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level(null)
	if scene != null:
		await _run_scenario(scene)
	level_script.test_level_override = {}
	LevelLoader.deterministic = false
	_game.save_path = SaveManager.DEFAULT_PATH
	_remove_throwaway_save()
	_finish()

func _run_scenario(scene) -> void:
	await _wait_until(func(): return not scene.is_dealing())
	await _wait_until(func(): return CardImpactFx.live_count == 0)
	_check(scene.find_child("Hud", true, false) != null, "the test Level screen is mounted")
	var controller: GameController = scene.controller
	await _check_counter_layout_views(scene)

	# Gust counter exists only with the gust mechanic and starts at the full cadence (4).
	var counter := scene.find_child("GustCounter", true, false) as Control
	_check(counter != null and counter.visible, "the gust counter is visible on a gust Level")
	if counter == null:
		return
	var number := counter.find_child("GustCounterNumber", true, false) as Label
	_check(number != null and number.text == "4", "the gust counter starts at 4 moves (%s)" % (number.text if number != null else "<none>"))
	_check(_first_texture(counter.find_child("GustCounterArt", true, false)) == MechanicArt.gust_counter_texture(),
		"the gust counter draws the bronze medallion placeholder")
	_check(number != null and number.get_theme_font_size("font_size") >= 10, "the gust counter number is legible")
	var counter_rect := counter.get_global_rect()
	for forbidden_name in ["ClockPill", "StarsPill", "DeckAButton", "DeckBButton"]:
		var node := scene.find_child(forbidden_name, true, false) as Control
		_check(node == null or not counter_rect.intersects(node.get_global_rect()),
			"the gust counter clears %s" % forbidden_name)
	_check(not counter_rect.intersects(scene._global_layout_rect("zone_cards")), "the gust counter clears the Clearing Zone")
	_check(scene.invasion_warning_deck == "" and scene.find_child("InvasionWarning", true, false) == null,
		"no invasion warning before the invasion streak reaches the warning move")

	# Move 1: counter 4 -> 3; the next invasion is on Deck A, which shakes and shows the mark.
	scene._on_card("cat1")
	await process_frame
	await process_frame
	_check(controller.get_game_state()["moves_until_gust"] == 3, "one card move leaves 3 moves until the gust")
	_check(number != null and number.text == "3", "the gust counter updates to 3")
	_check(not bool(controller.get_game_state()["gust_next"]) and scene.gust_counter_pulses == 0,
		"the counter does not pulse before the last move")
	_check(str(controller.get_game_state()["invasion_warning_deck"]) == "a", "the controller warns Deck A")
	_check(scene.invasion_warning_deck == "a" and scene.invasion_warning_shakes == 1,
		"the HUD shows and shakes the Deck A invasion warning")
	var warning := scene.find_child("InvasionWarning", true, false) as TextureRect
	_check(warning != null and warning.get_parent() != null and warning.get_parent().name == "DeckA",
		"the warning mark is attached to the Deck A slot")
	_check(warning != null and warning.texture == MechanicArt.invasion_warning_texture(),
		"the warning mark draws the red shield placeholder")
	var slot_a := warning.get_parent() as Control if warning != null else null
	_check(slot_a != null and bool(slot_a.get_meta("invasion_shaking", false)), "the Deck A slot starts shaking")
	_check(warning != null and bool(warning.get_meta("shaking", false)), "the warning mark shakes with the deck")
	var count_badge := slot_a.find_child("DeckCountBadge", true, false) as Control if slot_a != null else null
	_check(warning != null and count_badge != null and not warning.get_global_rect().intersects(count_badge.get_global_rect()),
		"the invasion shield does not cover the deck count")
	await _wait_until(func(): return scene.visuals_settled())

	# Move 2: the warning is due -> the invader leaves Deck A's top and lands on the board.
	scene._on_card("wolf1")
	_check(str(controller.get_game_state()["invasion_warning_deck"]) == "", "the warning clears after the invasion fires")
	_check(scene.find_child("InvasionWarning", true, false) == null and scene.invasion_warning_deck == "",
		"the warning mark is removed after the invasion")
	_check(controller.deck_a.remaining_count() == 1, "Deck A loses its top card to the invasion (remaining %d)" % controller.deck_a.remaining_count())
	var invader: Card = controller.board.get_card("invasion_1")
	_check(invader != null and invader.location == Card.Location.BOARD and invader.type == "owl",
		"the invader (owl) is on the board")
	if invader == null:
		return
	_check(invader.layer > 0, "the invader lands on a layer above the covered card(s) (layer %d)" % invader.layer)
	_check(scene.invasion_drops_started == 1, "the invasion drop starts")
	var ghost := scene.find_child("InvasionGhost", true, false) as Control
	_check(ghost != null and str(ghost.get_meta("invasion_card_id", "")) == "invasion_1",
		"the invader falls from the deck as a card ghost")
	var invader_node := scene._board_nodes.get("invasion_1") as Button
	_check(invader_node != null and invader_node.z_index == invader.layer,
		"the invader node uses the card's layer as z order")
	_check(invader_node != null and invader_node.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"the invader is inert while falling")
	var landed := await _wait_until(func(): return scene.invasion_landings >= 1)
	_check(landed, "the invader lands on the board")
	_check(invader_node != null and invader_node.is_visible_in_tree() and is_equal_approx(invader_node.modulate.a, 1.0),
		"the invader card becomes visible on landing")
	_check(invader_node != null and invader_node.mouse_filter == Control.MOUSE_FILTER_STOP,
		"the invader is tappable after landing")
	_check(scene.invasion_landings == 1 and bool(invader_node.get_meta("invasion_landed", false)),
		"the landing records the invasion impact")
	# Overlap touch order: the invader (higher layer) receives the tap, the covered card below does not.
	var covered := _find_covered_card(scene, invader)
	_check(covered != null and bool(scene._board_nodes.get(covered.id).disabled),
		"the card under the invader is blocked/disabled")
	if covered != null:
		var covered_node := scene._board_nodes.get(covered.id) as Button
		var overlap := invader_node.get_global_rect().intersection(covered_node.get_global_rect())
		var point := overlap.get_center()
		_check(_tree_top_at(scene.board_container, point) == invader_node,
			"the invader receives the tap over the covered card")
		_check(_tree_top_at(scene.board_container, point) != covered_node,
			"the covered card below does not steal the invader's tap")
	# A pending invasion whose drop node is gone must still free its ghost and clear the flag.
	if invader_node != null:
		var orphan_ghost := Control.new()
		orphan_ghost.name = "InvasionGhostOrphan"
		scene._fx().add_child(orphan_ghost)
		var gone_node := Button.new()
		gone_node.free()
		invader_node.set_meta("invasion_pending", true)
		scene._deal_nodes["invasion_1"] = {"node": gone_node, "final": Vector2.ZERO, "invasion": true, "ghost": orphan_ghost}
		scene._on_deal_landed("invasion_1", 0)
		_check(not invader_node.has_meta("invasion_pending"),
			"the pending invasion flag is cleared even when the drop node is gone")
		_check(orphan_ghost.is_queued_for_deletion(), "the orphaned invasion ghost is freed")
	_check(number != null and number.text == "2", "the gust counter updates to 2 after move 2")
	_check(not bool(controller.get_game_state()["gust_next"]) and scene.gust_counter_pulses == 0,
		"the counter still does not pulse at 2 moves left")
	await _wait_until(func(): return scene.visuals_settled())

	# Move 3: last move before the gust -> counter 1 pulses; this is the warning move for Deck B.
	scene._on_card("gem1")
	_check(int(controller.get_game_state()["moves_until_gust"]) == 1, "three moves leave 1 move until the gust")
	_check(bool(controller.get_game_state()["gust_next"]), "the controller flags the gust for the next move")
	_check(number != null and number.text == "1", "the gust counter shows 1")
	_check(scene.gust_counter_pulses == 1 and bool(counter.get_meta("pulsing", false)),
		"the gust counter pulses when the gust is next")
	_check(str(controller.get_game_state()["invasion_warning_deck"]) == "b", "the controller now warns Deck B")
	_check(scene.invasion_warning_deck == "b" and scene.invasion_warning_shakes == 2,
		"the HUD moves the warning to Deck B")
	var warning_b := scene.find_child("InvasionWarning", true, false) as TextureRect
	_check(warning_b != null and warning_b.get_parent() != null and warning_b.get_parent().name == "DeckB",
		"the warning mark is attached to the Deck B slot")
	_check(warning_b != null and warning_b.get_parent() != null
		and bool(warning_b.get_parent().get_meta("invasion_shaking", false)),
		"the Deck B slot starts shaking")
	_check(scene.gust_effects_played == 0, "the gust has not fired yet")
	await _wait_until(func(): return scene.visuals_settled())

	# Move 4: the invader itself is tappable; the gust fires and re-veils the selected free cards.
	scene._on_card("invasion_1")
	_check(controller.zone.size() == 4, "tapping the invader sends it to the Clearing Zone")
	_check(scene.gust_effects_played == 1 and scene.find_child("GustFx", true, false) != null,
		"the gust effect sweeps the board when gust_fired")
	_check(number != null and number.text == "4", "the gust counter resets to 4 after the gust")
	_check(not bool(controller.get_game_state()["gust_next"]), "the counter no longer flags the gust")
	var veiled: Array = controller.get_game_state()["veiled_cards"]
	_check(veiled.size() == 2, "the gust re-veils two free cards (got %d)" % veiled.size())
	var back := CardBackArt.back_texture()
	for raw_id in veiled:
		var id := str(raw_id)
		var card: Card = controller.board.get_card(id)
		_check(card != null and card.veiled and card.blind, "the gust re-veiled %s as blind" % id)
		_check(scene._veil_flip_pending.has(id), "the gust starts a back-facing flip for %s" % id)
		var node := scene._board_nodes.get(id) as Button
		_check(node != null and _first_texture(node) == UiHelpers.card_texture(card.type),
			"%s still shows its face during the first half of the reverse flip" % id)
	var flipped := await _wait_until(func():
		if not scene._veil_flip_pending.is_empty():
			return false
		for raw_id in veiled:
			var id := str(raw_id)
			var node := scene._board_nodes.get(id) as Button
			if node == null or _first_texture(node) != back or absf(node.scale.x - 1.0) >= 0.02:
				return false
		return true)
	_check(flipped, "the gust cards flip from their face to the card back")
	for raw_id in veiled:
		var node := scene._board_nodes.get(str(raw_id)) as Button
		if node != null:
			_check(bool(node.get_meta("veiled", false)), "%s ends face-down" % str(raw_id))
	await _wait_until(func(): return scene._deal_nodes.is_empty())
	await _wait_until(func(): return scene.visuals_settled())

func _check_counter_layout_views(scene) -> void:
	var views := [
		{"tag": "portrait_360x640", "orientation": "portrait", "size": Vector2i(360, 640)},
		{"tag": "portrait_360x800", "orientation": "portrait", "size": Vector2i(360, 800)},
		{"tag": "landscape_740x360", "orientation": "landscape", "size": Vector2i(740, 360)},
		{"tag": "landscape_640x360", "orientation": "landscape", "size": Vector2i(640, 360)},
	]
	for view in views:
		var orientation := str(view["orientation"])
		var size: Vector2i = view["size"]
		_game.settings["orientation"] = orientation
		_game.apply_orientation()
		root.size = size
		_game.sync_content_scale()
		var expected_landscape := orientation == "landscape"
		var settled := await _wait_until(func():
			var counter = scene.get("_gust_counter")
			if counter == null or not is_instance_valid(counter):
				return false
			if bool(scene.get("_is_landscape")) != expected_landscape:
				return false
			var vp: Vector2 = scene.get("_layout").get("viewport", Vector2.ZERO)
			return absf(vp.x - float(size.x)) <= 1.0 and absf(vp.y - float(size.y)) <= 1.0)
		await process_frame
		await process_frame
		await process_frame
		var tag := str(view["tag"])
		_check(settled, "%s: layout settles for the gust counter check" % tag)
		var counter := scene.find_child("GustCounter", true, false) as Control
		if counter == null:
			_fail("%s: gust counter missing" % tag)
			continue
		var rect := counter.get_global_rect()
		_check(rect.size.x >= 32.0 and rect.size.y >= 32.0,
			"%s: gust counter is at least 32 design px across (%.1f x %.1f)" % [tag, rect.size.x, rect.size.y])
		var number := counter.find_child("GustCounterNumber", true, false) as Label
		_check(number != null and number.get_theme_font_size("font_size") >= 12,
			"%s: gust counter number stays legible" % tag)
		var mascot = scene.get("mascot")
		if mascot == null or not is_instance_valid(mascot):
			_fail("%s: hero mascot unavailable for the overlap check" % tag)
		else:
			var hero_rect: Rect2 = mascot.get_global_rect()
			_check(not rect.intersects(hero_rect),
				"%s: gust counter does not overlap the hero rect (%s vs %s)" % [tag, str(rect), str(hero_rect)])
			var bubble_bounds: Rect2 = mascot.free_bounds
			if bubble_bounds.has_area():
				_check(not rect.intersects(bubble_bounds),
					"%s: gust counter does not overlap the hero bubble band" % tag)
			var bubble_rect: Rect2 = mascot.bubble_global_rect()
			if bubble_rect.has_area():
				_check(not rect.intersects(bubble_rect), "%s: gust counter does not overlap the hero bubble" % tag)
		for node_name in ["BackButton", "PauseButton", "SoundButton", "ClockPill", "StarsPill", "Logo"]:
			var node := scene.find_child(node_name, true, false) as Control
			if node != null and node.is_visible_in_tree():
				_check(not rect.intersects(node.get_global_rect()),
					"%s: gust counter does not overlap HUD %s" % [tag, node_name])
		_check(not rect.intersects(scene._global_layout_rect("zone_cards")),
			"%s: gust counter does not overlap the Clearing Zone" % tag)
		for deck_name in ["DeckA", "DeckB"]:
			var deck_node := scene.find_child(deck_name, true, false) as Control
			if deck_node != null:
				_check(not rect.intersects(deck_node.get_global_rect()),
					"%s: gust counter does not overlap %s" % [tag, deck_name])
		var order_plate = scene.get("_order_plate")
		if order_plate != null and is_instance_valid(order_plate) and order_plate.visible:
			_check(not rect.intersects(order_plate.get_global_rect()),
				"%s: gust counter does not overlap the Order plate" % tag)

func _find_covered_card(scene, invader: Card) -> Card:
	var invader_rect := invader.get_display_rect()
	var c: GameController = scene.controller
	for card in c.board.cards:
		if card.id == invader.id or card.is_removed() or card.location != Card.Location.BOARD:
			continue
		if card.layer < invader.layer and invader_rect.intersects(card.get_display_rect()):
			return card
	return null

func _tree_top_at(container: Control, p: Vector2) -> Control:
	var children := container.get_children()
	for i in range(children.size() - 1, -1, -1):
		var n := children[i] as Control
		if n == null or not n.is_visible_in_tree() or n.mouse_filter != Control.MOUSE_FILTER_STOP:
			continue
		if n.get_global_rect().has_point(p):
			return n
	return null

func _first_texture(node: Node) -> Texture2D:
	if node == null or not is_instance_valid(node):
		return null
	if node is TextureRect:
		return (node as TextureRect).texture
	for child in node.get_children():
		var found := _first_texture(child)
		if found != null:
			return found
	return null

func _wait_level(previous: Node):
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var scene := current_scene
		if scene != null and scene != previous and scene.name == "LevelScreen" and scene.get("controller") != null:
			return scene
	return null

func _wait_until(predicate: Callable) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		if predicate.call():
			return true
		await process_frame
	return false

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS " + message)
	else:
		_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
	printerr("SMOKE FAIL: " + message)

func _remove_throwaway_save() -> void:
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	quit(1)
