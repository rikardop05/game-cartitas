extends SceneTree

# F3b UI smoke: veil (buried + blind) and Joker on the real LevelScreen, using an in-memory
# explicit-card Level (tests/veil_joker_level.gd, no file under levels/).

const THROWAWAY_SAVE := "user://smoke_veil_joker_ui_save.json"
const STEP_TIMEOUT_MS := 30000
const VeilJokerLevel := preload("res://tests/veil_joker_level.gd")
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
	LevelLoader.deterministic = true
	_game.endless_run = null
	_game.tutorial_active = false
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	root.size = Vector2i(640, 360)
	_game.sync_content_scale()
	_game.current_level_id = "16"
	var level_script = load("res://scripts/ui/level_screen.gd")
	if level_script == null:
		_fail("could not load the Level screen script")
		_finish()
		return
	level_script.test_level_override = VeilJokerLevel.build()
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
	var back := CardBackArt.back_texture()
	var joker_tex := CardBackArt.joker_texture()
	var owl_face := UiHelpers.card_texture("owl")
	var wolf_face := UiHelpers.card_texture("wolf")
	var cat_face := UiHelpers.card_texture("cat")
	_check(back != null and joker_tex != null, "placeholder back and Joker textures exist")
	_check(scene.find_child("Hud", true, false) != null, "the test Level screen is mounted")

	# 1. Veiled cards show the back and never their type; the Joker shows its Joker face.
	var buried_node := scene._board_nodes.get("owl_buried") as Button
	var blind_node := scene._board_nodes.get("wolf_blind") as Button
	var joker_node := scene._board_nodes.get("joker") as Button
	_check(buried_node != null and blind_node != null and joker_node != null,
		"veiled cards and the Joker have board nodes")
	if buried_node == null or blind_node == null or joker_node == null:
		return
	_check(_first_texture(buried_node) == back, "buried veiled owl draws the card back")
	_check(_first_texture(blind_node) == back, "blind wolf draws the card back before entering the Zone")
	_check(blind_node.tooltip_text == "" and buried_node.tooltip_text == "",
		"veiled cards expose no tooltip")
	_check(_visible_texts(buried_node).find("owl") == -1 and _visible_texts(buried_node).find(CardTypeRegistry.symbol("owl")) == -1,
		"a veiled card shows no type symbol or text")
	_check(_first_texture(joker_node) == joker_tex, "Joker draws the Joker face texture")
	_check(bool(joker_node.get_meta("veiled", false)) == false, "Joker is face-up")

	# 2. Freeing the buried owl (selecting its cover) reveals it with the back->face flip.
	scene._on_card("owl_cover")
	_check(scene._reveal_flip_pending.has("owl_buried"), "freeing the owl starts its reveal flip")
	_check(_first_texture(buried_node) == back, "the owl still shows the back during the first half of the flip")
	var revealed := await _wait_until(func():
		return not scene._reveal_flip_pending.has("owl_buried") \
			and _first_texture(buried_node) == owl_face \
			and absf(buried_node.scale.x - 1.0) < 0.02)
	_check(revealed, "the freed owl flips from the back to its owl face")
	_check(not scene.controller.board.get_card("owl_buried").veiled, "controller cleared the buried veil")
	await _wait_until(func(): return scene.visuals_settled())

	# 3. The blind wolf stays veiled until it enters the Zone, then flips on the flight.
	_check(_first_texture(blind_node) == back and scene.controller.board.get_card("wolf_blind").veiled,
		"the blind wolf is still veiled before being selected")
	scene._on_card("wolf_blind")
	_check(scene._flights.has("wolf_blind"), "selecting the blind wolf launches its Zone flight")
	var flight_ghost: Control = scene._flights["wolf_blind"].ghost if scene._flights.has("wolf_blind") else null
	_check(flight_ghost != null and _first_texture(flight_ghost) == back,
		"the blind card flies veiled while leaving the board")
	var flipped_in_flight := false
	if flight_ghost != null:
		flipped_in_flight = await _wait_until(func():
			return is_instance_valid(flight_ghost) and _first_texture(flight_ghost) == wolf_face)
	_check(flipped_in_flight, "the blind card flips to its wolf face on the way to the Zone")
	await _wait_until(func(): return scene.visuals_settled())
	var zone_node := scene._zone_nodes.get("card:wolf_blind") as Control
	_check(zone_node != null and _first_texture(zone_node) == wolf_face,
		"the blind card shows its face in the Zone slot")
	var blind_card: Card = scene.controller.board.get_card("wolf_blind")
	_check(not blind_card.veiled and not blind_card.blind and blind_card.location == Card.Location.CLEARING_ZONE,
		"the blind card is revealed and in the Zone")

	# 4. Undo returns the blind card to the board already revealed.
	scene.controller.powers.counts["undo"] = 1
	scene._on_power("undo")
	await _wait_until(func(): return not bool(scene.get("_power_animation_active")))
	await _wait_until(func(): return scene.visuals_settled())
	var returned_node := scene._board_nodes.get("wolf_blind") as Button
	_check(returned_node != null and _first_texture(returned_node) == wolf_face,
		"Undo returns the blind card to the board revealed")
	_check(bool(returned_node.get_meta("veiled", true)) == false, "the returned board card is face-up")
	_check(not blind_card.veiled and not blind_card.blind and blind_card.location == Card.Location.BOARD,
		"the undone blind card stays revealed in the controller")

	# 5. Pair + Joker: chameleon effect (observable state/meta), then the normal burst and removal.
	scene._on_card("cat1")
	await _wait_until(func(): return scene.visuals_settled())
	scene._on_card("cat2")
	await _wait_until(func(): return scene.visuals_settled())
	var effects_before: int = scene.chameleon_effects.size()
	scene._on_card("joker")
	_check(not _zone_has(scene, "cat1") and not _zone_has(scene, "cat2") and not _zone_has(scene, "joker"),
		"pair + Joker closes the trio immediately")
	_check(scene.controller.board.get_card("cat1").state == Card.State.REMOVED
		and scene.controller.board.get_card("cat2").state == Card.State.REMOVED
		and scene.controller.board.get_card("joker").state == Card.State.REMOVED,
		"the three matched cards are removed")
	var chameleon_started := await _wait_until(func():
		return scene.chameleon_effects.size() == effects_before + 1)
	_check(chameleon_started, "the Joker match records the chameleon effect")
	if chameleon_started:
		var effect: Dictionary = scene.chameleon_effects[effects_before]
		_check(str(effect.get("joker_id", "")) == "joker", "the chameleon effect names the Joker card")
		_check(str(effect.get("joker_as_type", "")) == "cat", "the Joker assumes the paired cat type")
		_check(scene.chameleon_active_type == "cat", "the active chameleon state holds 'cat' during the hold")
		var chameleon_node := _find_meta_node(scene, "chameleon_as_type", "cat")
		_check(chameleon_node != null, "the matched Joker overlay carries the chameleon meta")
		if chameleon_node != null:
			_check(_first_texture(chameleon_node) == cat_face, "the matched Joker draws the assumed cat face")
	await _wait_until(func():
		return scene.chameleon_active_type == "" and scene.match_flashes >= 1 and scene.visuals_settled())
	_check(scene.match_flashes == 1, "the normal burst/flash runs once after the chameleon hold")
	_check(not _zone_has(scene, "cat1") and not _zone_has(scene, "cat2") and not _zone_has(scene, "joker"),
		"the matched cards stay out of the Zone after the burst")

func _zone_has(scene, card_id: String) -> bool:
	for card in scene.controller.zone.cards:
		if card.id == card_id:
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

func _visible_texts(node: Node) -> String:
	var out := ""
	if node is Label:
		out += (node as Label).text + " "
	for child in node.get_children():
		out += _visible_texts(child)
	return out.to_lower()

func _find_meta_node(node: Node, key: String, value) -> Node:
	if node.has_meta(key) and node.get_meta(key) == value:
		return node
	for child in node.get_children():
		var found := _find_meta_node(child, key, value)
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
