extends SceneTree

# F4b UI smoke: chains (vine/stone) and Hero Orders on the real LevelScreen, using an
# in-memory explicit-card Level (tests/locks_orders_level.gd, no file under levels/).

const THROWAWAY_SAVE := "user://smoke_locks_orders_ui_save.json"
const STEP_TIMEOUT_MS := 30000
const LocksOrdersLevel := preload("res://tests/locks_orders_level.gd")
const MechanicArt := preload("res://scripts/ui/mechanic_art.gd")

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
	# Keep this F4b UI smoke focused on locks/orders (the first-time mechanic tutorials are
	# covered by smoke_mechanic_tutorials.gd).
	for key in ["tut_lock_vine", "tut_lock_stone", "tut_order"]:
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
	_game.current_level_id = "23"
	var level_script = load("res://scripts/ui/level_screen.gd")
	if level_script == null:
		_fail("could not load the Level screen script")
		_finish()
		return
	level_script.test_level_override = LocksOrdersLevel.build()
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level(null)
	if scene != null:
		await _run_scenario(scene)
		await _run_failure_scenario(level_script)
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
	_check(controller.get_active_order().get("type", "") == "cat", "the first order is active")
	var plate := scene.find_child("OrderPlate", true, false) as Control
	_check(plate != null and plate.visible, "the Hero Order plate is visible")
	if plate == null:
		return
	var progress := plate.find_child("OrderProgress", true, false) as Label
	var moves := plate.find_child("OrderMoves", true, false) as Label
	_check(progress != null and progress.text == "0/2", "the order plate starts at 0/2 (%s)" % (progress.text if progress != null else "<none>"))
	_check(moves != null and not moves.visible, "an order without a move limit hides the moves line")
	_check(plate.find_child("OrderPlateArt", true, false) is TextureRect, "the plate draws parchment + metal frame art")
	# The plate stays clear of the HUD, the Clearing Zone, the decks and the hero bubble band.
	var plate_rect := plate.get_global_rect()
	for forbidden_name in ["ClockPill", "StarsPill", "DeckAButton", "DeckBButton"]:
		var node := scene.find_child(forbidden_name, true, false) as Control
		_check(node == null or not plate_rect.intersects(node.get_global_rect()),
			"the order plate clears %s" % forbidden_name)
	_check(not plate_rect.intersects(scene._global_layout_rect("zone_cards")), "the order plate clears the Clearing Zone")

	# F7c: the rim hints sit on the painted stone strips, and the 0/2 stays inside the parchment.
	var strip_source := "res://assets/ui/hud/info_strip.png"
	var star_strip := scene.find_child("StarTimeStrip", true, false) as NinePatchRect
	var progress_strip := scene.find_child("LevelProgressStrip", true, false) as NinePatchRect
	_check(star_strip != null and str(star_strip.get_meta("plate_source", "")) == strip_source, "the star-time hint draws the painted stone strip")
	_check(progress_strip != null and str(progress_strip.get_meta("plate_source", "")) == strip_source, "the cards-left hint draws the painted stone strip")
	_check(star_strip != null and star_strip.visible and progress_strip != null and progress_strip.visible,
		"both rim strips are visible behind their hints")
	var plaque := scene.find_child("StarsPill", true, false) as Control
	for raw_strip in [star_strip, progress_strip]:
		var strip := raw_strip as NinePatchRect
		if strip == null:
			continue
		var strip_rect: Rect2 = strip.get_global_rect()
		_check(strip_rect.size.x > 0.0 and strip_rect.size.y > 0.0, "the rim strip has a real box (%s)" % str(strip_rect))
		if plaque != null:
			_check(not strip_rect.intersects(plaque.get_global_rect()), "the rim strip stays clear of the stars plaque")
	var progress_label := plate.find_child("OrderProgress", true, false) as Label
	var inner: Rect2 = scene.ORDER_PLATE_INNER
	var plate_rect_global := plate.get_global_rect()
	var parchment := Rect2(plate_rect_global.position + plate_rect_global.size * inner.position, plate_rect_global.size * inner.size)
	_check(progress_label != null and parchment.encloses(progress_label.get_global_rect()),
		"the 0/2 text sits inside the parchment window")

	# Initial order request, spoken by the hero after the Level-name intro.
	var announced := await _wait_until(func(): return scene.order_announcements.size() >= 1)
	_check(announced, "the initial order request is announced")
	_check(scene.last_order_speech == "2 trios de gato", "the pt request uses plural (%s)" % scene.last_order_speech)
	_check(Localizer.t("order_trios_one") % Localizer.t("order_type_cat") == "1 trio de gato",
		"the pt request has a singular trio form")

	# Chains: vine and stone draw their placeholder chain + lock badge; stone shows its number.
	var vine_overlay := _lock_overlay(scene, "cat6")
	var stone_overlay := _lock_overlay(scene, "gem3")
	_check(vine_overlay != null and str(vine_overlay.get_meta("lock_kind", "")) == "vine",
		"the vine-locked cat draws a LockOverlay(vine)")
	_check(stone_overlay != null and str(stone_overlay.get_meta("lock_kind", "")) == "stone",
		"the stone-locked gem draws a LockOverlay(stone)")
	if vine_overlay == null or stone_overlay == null:
		return
	_check(_first_texture(vine_overlay.find_child("LockChains", true, false)) == MechanicArt.chain_texture("vine"),
		"the vine chain uses the vine chain texture")
	_check(_first_texture(vine_overlay.find_child("LockBadgeArt", true, false)) == MechanicArt.lock_badge_texture("vine"),
		"the vine lock badge uses the green lock placeholder")
	_check(_first_texture(stone_overlay.find_child("LockChains", true, false)) == MechanicArt.chain_texture("stone"),
		"the stone chain uses the stone chain texture")
	_check(_first_texture(stone_overlay.find_child("LockBadgeArt", true, false)) == MechanicArt.lock_badge_texture("stone"),
		"the stone lock badge uses the grey lock placeholder")
	var stone_number := stone_overlay.find_child("LockNumber", true, false) as Label
	_check(stone_number != null and stone_number.text == "2", "the stone lock shows its initial number 2")
	_check(stone_number != null and stone_number.get_theme_font_size("font_size") >= 10,
		"the stone number is legible at card size")

	# Tapping a locked card changes nothing, shakes the lock badge and makes the hero worried.
	scene._on_card("cat6")
	_check(scene.locked_taps == 1, "a tap on the vine-locked card is reported as a locked tap")
	_check(scene.last_lock_shake.get("card_id", "") == "cat6" and scene.last_lock_shake.get("kind", "") == "vine",
		"the locked tap records the shaken card and lock kind")
	_check(controller.zone.size() == 0 and controller.board.get_card("cat6").state == Card.State.AVAILABLE,
		"the locked tap leaves the game state untouched")
	var badge := vine_overlay.find_child("LockBadge", true, false) as Control
	_check(badge != null and bool(badge.get_meta("shaking", false)), "the vine lock badge starts shaking")
	_check(scene.hero_bad_choice_reactions == 1, "the hero reacts with bad_choice on a locked tap")
	if scene.mascot != null:
		_check(int(scene.mascot.mood) == 2, "the hero portrait switches to the worried/bad_choice mood")
	await create_timer(0.45).timeout
	_check(badge != null and not bool(badge.get_meta("shaking", true)), "the lock shake ends after ~0.3 s")
	scene._on_card("gem3")
	_check(scene.locked_taps == 2 and scene.last_lock_shake.get("kind", "") == "stone",
		"tapping the stone-locked card triggers the stone lock feedback")
	_check(controller.zone.size() == 0 and controller.board.get_card("gem3").lock_kind == "stone",
		"the stone lock also leaves the state untouched")
	_check(stone_number != null and stone_number.text == "2", "the stone number stays 2 after a refused tap")
	await create_timer(0.4).timeout

	# First cat trio: opens the vine lock, decrements the stone counter, progresses the order.
	_select_three(scene, ["cat1", "cat2", "cat3"])
	await _wait_until(func(): return scene.visuals_settled())
	_check(controller.zone.size() == 0, "the first cat trio clears from the Zone")
	_check(_lock_overlay(scene, "cat6") == null and not controller.board.get_card("cat6").is_locked(),
		"the vine lock opens and its overlay is removed")
	_check(_has_lock_break(scene, "cat6", "vine"), "the vine unlock records its break effect")
	_check(_lock_overlay(scene, "gem3") != null and controller.board.get_card("gem3").lock_trios_left == 1,
		"the stone lock stays closed with one trio left")
	var stone_overlay_after := _lock_overlay(scene, "gem3")
	var stone_number_after := stone_overlay_after.find_child("LockNumber", true, false) as Label if stone_overlay_after != null else null
	_check(stone_number_after != null and stone_number_after.text == "1",
		"the stone number updates to 1 after the first trio")
	_check(progress != null and progress.text == "1/2", "the order plate progresses to 1/2")
	_check(controller.get_orders_completed() == 0, "the first order is not complete yet")

	# Second cat trio: completes the first order (advancing the plate), opens the stone lock, +10 s bonus.
	_select_three(scene, ["cat4", "cat5", "cat6"])
	_check(controller.get_orders_completed() == 1, "the cat-2 order completes on the second cat trio")
	_check(scene.order_plate_flashes == 1, "the order plate flashes gold on completion")
	_check(scene.order_bonus_popups == 1 and scene.last_order_bonus_text == "+10 s",
		"completing the order shows the short +10 s popup")
	_check(scene.last_order_speech == Localizer.t("order_done"), "the hero says order_done on completion")
	if scene.mascot != null:
		_check(int(scene.mascot.mood) == 1, "the hero is happy after the order completes")
	_check(_lock_overlay(scene, "gem3") == null and not controller.board.get_card("gem3").is_locked(),
		"the stone lock opens after its second trio")
	_check(_has_lock_break(scene, "gem3", "stone"), "the stone unlock records its break effect")
	_check(str(plate.get_meta("order_type", "")) == "any_hero", "the plate advances to the next order")
	_check(progress != null and progress.text == "0/1", "the next order starts at 0/1")
	_check(moves != null and moves.visible and moves.text == "6 jogadas",
		"the within order shows its remaining moves (%s)" % (moves.text if moves != null else "<none>"))
	# The next order request is spoken after the short done line.
	var announced_next := await _wait_until(func(): return scene.order_announcements.size() >= 2)
	_check(announced_next, "the next order request is announced")
	_check(scene.last_order_speech == "1 trio de qualquer herói em 6 jogadas",
		"the any_hero within request is localised (%s)" % scene.last_order_speech)

	# Star hint with the +10 s order bonus: 65 s real time minus 10 s = 55 s, still 3 stars for 5 s.
	controller.timer.set_elapsed_seconds(65.0)
	var expected_hint := "5 s"
	await _wait_until(func(): return scene._star_hint_time != null and scene._star_hint_time.text == expected_hint)
	_check(controller.calculate_stars(65.0) == 3, "calculate_stars counts the order bonus")
	_check(scene._star_hint_count.text == "3", "the HUD star hint still shows 3 stars with the bonus")
	_check(scene._star_hint_time.text == expected_hint,
		"the compact HUD star hint counts the adjusted clock (%s)" % scene._star_hint_time.text)
	_check(scene._star_hint.tooltip_text == Localizer.t("hud_star_time") % expected_hint,
		"the star strip keeps the full localized explanation in its tooltip")
	var cards_count := scene.find_child("LevelProgressCount", true, false) as Label
	var slots_count := scene.find_child("LevelProgressFree", true, false) as Label
	var cards_icon := scene.find_child("LevelProgressCardIcon", true, false) as TextureRect
	var slots_icon := scene.find_child("LevelProgressSlotsIcon", true, false) as TextureRect
	_check(cards_count != null and cards_count.text == str(scene._cards_left())
		and slots_count != null and slots_count.text == str(controller.clearing_capacity - controller.zone.size()),
		"the narrow progress strip shows the remaining-card and free-slot counts")
	_check(cards_icon != null and cards_icon.texture != null and slots_icon != null and slots_icon.texture != null,
		"the compact progress counts keep their card and free-slot icons")

	# The within order counts card moves (I-8: one card = one move) and updates its moves line.
	scene._on_card("mouse1")
	await _wait_until(func(): return scene.visuals_settled())
	_check(moves != null and moves.text == "5 jogadas", "the moves line drops to 5 after one card move")
	scene._on_card("mouse2")
	await _wait_until(func(): return scene.visuals_settled())
	_check(moves != null and moves.text == "4 jogadas", "the moves line drops to 4 after two card moves")
	_check(progress != null and progress.text == "0/1", "non-trio moves do not advance the order progress")
	# The order bonus can give a star back (D-O1): 131 s - 10 s = 121 s is 1 star, and completing
	# the any_hero order takes another 10 s off the star clock, back to 2 stars.
	controller.timer.set_elapsed_seconds(131.0)
	await process_frame
	await process_frame
	_check(scene.stars_shown == 1, "the plaque drops to 1 star past the two-star limit (%d)" % scene.stars_shown)
	# any_hero completes with an owl trio (owl1/owl2 are moves 3 and 4 of the limit; owl3 closes it).
	scene._on_card("owl1")
	scene._on_card("owl2")
	scene._on_card("owl3")
	_check(controller.get_orders_completed() == 2, "the any_hero order completes with the owl trio")
	await process_frame
	await process_frame
	_check(scene.stars_shown == 2, "the plaque goes back up to 2 stars after the order bonus (%d)" % scene.stars_shown)
	_check(scene.stars_base.texture == UiHelpers.hud_texture("stars_2"),
		"the plaque shows the 2-star base art again")
	_check(scene._star_burn_state == 2 and scene.stars_overlay.visible,
		"the burn overlay is re-armed for the 2 stars")
	_check(str(plate.get_meta("order_type", "")) == "mouse", "the plate advances to the mouse order")
	_check(moves != null and moves.visible and moves.text == "1 jogada",
		"the one-move left label is singular (%s)" % (moves.text if moves != null else "<none>"))
	await _wait_until(func(): return scene.order_announcements.size() >= 3)
	_check(scene.last_order_speech == "1 trio de rato em 1 jogada",
		"the one-move request uses the singular form (%s)" % scene.last_order_speech)
	# The mouse trio completes the final order in one move; the plate flashes then hides.
	scene._on_card("mouse3")
	_check(controller.get_orders_completed() == 3 and controller.get_active_order().is_empty(),
		"the final mouse order completes")
	_check(scene.order_plate_flashes == 3 and scene.order_bonus_popups == 3,
		"every completed order flashes the plate and shows +10 s")
	var hidden := await _wait_until(func(): return not plate.visible)
	_check(hidden, "the order plate hides after the final order completes")
	controller.timer.set_elapsed_seconds(65.0)
	await process_frame
	await process_frame
	_check(scene._star_seconds_left(3) == 25, "three completed orders add 30 s to the star clock")
	await _wait_until(func(): return scene.visuals_settled())

func _run_failure_scenario(level_script) -> void:
	var failing: Dictionary = LocksOrdersLevel.build()
	failing["mechanics"]["orders"] = [{"type": "mouse", "trios": 1, "within": 1}]
	level_script.test_level_override = failing
	_game.current_level_id = "23"
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level(current_scene)
	if scene == null:
		_fail("the failure-scenario Level did not load")
		return
	await _wait_until(func(): return not scene.is_dealing())
	await _wait_until(func(): return scene.order_announcements.size() >= 1)
	_check(scene.last_order_speech == "1 trio de rato em 1 jogada",
		"the failure scenario opens with the singular within request")
	var controller: GameController = scene.controller
	scene._on_card("wolf1")
	_check(scene.order_speech_log.has(Localizer.t("order_failed")),
		"missing the within order makes the hero say order_failed")
	_check(controller.get_active_order().is_empty() and controller.zone.size() == 1,
		"a failed order advances without any penalty")
	var plate := scene.find_child("OrderPlate", true, false) as Control
	if plate != null:
		await _wait_until(func(): return not plate.visible)
		_check(not plate.visible, "the plate hides after the last order fails")

func _select_three(scene, ids: Array) -> void:
	for id in ids:
		scene._on_card(str(id))

func _lock_overlay(scene, card_id: String) -> Control:
	var node := scene._board_nodes.get(card_id) as Button
	if node == null or not is_instance_valid(node) or node.get_child_count() == 0:
		return null
	var face := node.get_child(0) as Control
	if face == null:
		return null
	return face.get_node_or_null("LockOverlay") as Control

func _has_lock_break(scene, card_id: String, kind: String) -> bool:
	for entry in scene.lock_breaks:
		if str(entry.get("card_id", "")) == card_id and str(entry.get("kind", "")) == kind:
			return true
	return false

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
