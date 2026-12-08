extends SceneTree

# Phase I card juice: only the active board/deck card owns a tilt material (blocked cards never
# do), it goes back to the shared material after release, and Clearing Zone cards sway with
# their own material. A tapped card still plays (tilt never eats clicks).

const THROWAWAY_SAVE := "user://smoke_card_juice_save.json"

var _errors: Array[String] = []
var _game
var _tilt_service
var _saved_gyro_enabled := true

func _init() -> void:
	call_deferred("_run")

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_ms(ms: int) -> void:
	var deadline := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < deadline:
		await process_frame

func _art(face: Control) -> TextureRect:
	for child in face.get_children():
		if child is TextureRect:
			return child
	return null

func _run() -> void:
	_game = root.get_node_or_null("Game")
	_tilt_service = root.get_node_or_null("DeviceTiltService")
	_game.save_path = THROWAWAY_SAVE
	_saved_gyro_enabled = _game.gyro_parallax_enabled()
	LevelLoader.deterministic = true
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	root.size = Vector2i(640, 360)
	_game.current_level_id = "6"
	change_scene_to_file("res://scenes/level.tscn")
	var scene = null
	for i in 120:
		await process_frame
		scene = current_scene
		if scene != null and scene.name == "LevelScreen" and scene.get("controller") != null:
			break
	if scene == null:
		_finish(["level did not load"])
		return
	await _frames(10)
	if OS.get_name() != "Android":
		_tilt_service.clear_availability_override_for_testing()
	var samples := {"gravity": Vector3(0.0, -1.0, 0.0), "gyroscope": Vector3.ZERO}
	_tilt_service.set_sensor_provider(func() -> Dictionary: return samples)
	_game.set_gyro_parallax_enabled(true)
	_tilt_service.set_availability_for_testing(true)
	_tilt_service._process(1.0 / 60.0)
	samples["gravity"] = Vector3(-0.7, -0.1, 0.7)
	for _i in 60:
		_tilt_service._process(1.0 / 60.0)
		await process_frame
	var shared_mat := scene.get("_gyro_card_material") as ShaderMaterial
	_check(shared_mat != null, "available board cards share one gyro ShaderMaterial")
	if shared_mat != null:
		_check(absf(float(shared_mat.get_shader_parameter("y_rot"))) > 1.0 and
			absf(float(shared_mat.get_shader_parameter("x_rot"))) > 1.0,
			"shared board material rotations follow fake device tilt")
	var depths: Dictionary = scene.call("_blocked_depths")
	var free: Button = null
	var blocked: Button = null
	for id in scene._board_nodes.keys():
		var btn := scene._board_nodes[id] as Button
		if int(depths.get(id, 0)) == 0 and free == null:
			free = btn
		elif int(depths.get(id, 0)) > 0 and blocked == null:
			blocked = btn
	_check(free != null and blocked != null, "level 6 has free and blocked cards")
	if free == null or blocked == null:
		_finish(_errors)
		return

	# Blocked cards never tilt.
	scene.call("_juice_follow", blocked, blocked.size * 0.8)
	_check(_art(blocked.get_child(0)).material == null, "a blocked card never gets a tilt material")

	# Pointer hover keeps its own material on top of the shared device-tilt material.
	scene.call("_juice_follow", free, free.size * Vector2(0.9, 0.1))
	await _wait_ms(250)
	var art := _art(free.get_child(0))
	var mat := art.material as ShaderMaterial
	_check(mat != null, "the active board card gets its own material")
	if mat != null:
		_check(absf(float(mat.get_shader_parameter("y_rot"))) > 5.0, "the card tilts about y")
		_check(absf(float(mat.get_shader_parameter("x_rot"))) > 5.0, "the card tilts about x")
		_check(absf(float(mat.get_shader_parameter("y_rot"))) <= scene.JUICE_MAX_TILT_DEG + 0.01, "tilt stays within the max angle")
	_check(free.get_child(0).scale.x > 1.0, "the active card pops in scale")
	var carriers := 0
	for id in scene._board_nodes.keys():
		var other := _art(scene._board_nodes[id].get_child(0))
		if other != null and other.material is ShaderMaterial and other.material.shader == scene.JUICE_SHADER:
			carriers += 1
	_check(carriers == 1, "only the hovered board card has an individual hover material (%d)" % carriers)
	var shared_faces := 0
	for id in scene._board_nodes.keys():
		var face := scene._board_nodes[id].get_child(0) as Control
		if face.material == shared_mat:
			shared_faces += 1
	_check(shared_faces > 1, "multiple available board cards reference the same shared material")
	# Moving to another card hands the material over.
	scene.call("_juice_release", free)
	await _wait_ms(500)
	_check(art.material == null and free.get_child(0).material == shared_mat and
		is_equal_approx(free.get_child(0).scale.x, 1.0),
		"released card returns to the shared gyro material and rest scale")
	_game.set_gyro_parallax_enabled(false)
	scene.render()
	await _frames(2)
	var available_face: Control
	for id in scene._board_nodes.keys():
		var node := scene._board_nodes[id] as Button
		if not node.disabled:
			available_face = node.get_child(0) as Control
			break
	_check(available_face != null and available_face.material != shared_mat,
		"setting off removes the shared device material from available board cards")
	_game.set_gyro_parallax_enabled(true)
	scene.render()
	await _frames(2)

	# Deck top card.
	var deck: Button = scene.deck_a_btn
	var rect: Rect2 = deck.get_meta("face_rect")
	var expected_deck_card := Vector2(48.3, 48.3)
	_check(deck.size.is_equal_approx(expected_deck_card),
		"landscape deck hit area is the 1.25x face card (%s)" % str(deck.size))
	_check(rect.position.is_zero_approx() and rect.size.is_equal_approx(deck.size),
		"landscape deck hit area matches only the visible top card")
	var deck_stack := deck.get_meta("deck_stack") as Control
	var deck_slot := deck.get_parent() as Control
	_check(deck_stack != null and deck_slot != null and
		deck_slot.get_global_rect().encloses(deck_stack.get_global_rect()),
		"enlarged back-card stack remains on its table")
	_check(deck_stack != null and deck_stack.size.is_equal_approx(Vector2(62.1, 48.3)),
		"landscape pile offsets scale with the enlarged cards and leave a table margin")
	scene.call("_juice_follow", deck, rect.position + rect.size * Vector2(0.2, 0.8))
	var deck_art := _art(deck.get_meta("face"))
	_check(deck_art != null and deck_art.material is ShaderMaterial, "the deck's top card tilts too")
	scene.call("_juice_release", deck)
	await _wait_ms(500)

	# Clicks go through: a tilted free card is still taken by a tap.
	var free_id := ""
	for id in scene._board_nodes.keys():
		if scene._board_nodes[id] == free:
			free_id = id
	scene.call("_juice_follow", free, free.size * 0.5)
	var before: int = scene.controller.zone.cards.size()
	free.pressed.emit()
	await _wait_ms(900)
	_check(scene.controller.zone.cards.size() == before + 1, "a tilted card is still taken by a tap")
	_check(not scene._board_nodes.has(free_id), "the taken card left the board")

	# Zone cards sway with their own material.
	var swaying := 0
	for key in scene._zone_nodes.keys():
		if str(key).begins_with("card:"):
			var zart := _art(scene._zone_nodes[key])
			if zart != null and zart.material is ShaderMaterial and float(zart.material.get_shader_parameter("sway_amount")) > 0.0:
				swaying += 1
	_check(swaying >= 1, "Clearing Zone cards carry the sway/holo material")
	await _check_portrait_deck(_game)
	_finish(_errors)

func _check_portrait_deck(game) -> void:
	game.settings["orientation"] = "portrait"
	game.apply_orientation()
	root.size = Vector2i(360, 640)
	game.current_level_id = "7"
	change_scene_to_file("res://scenes/level.tscn")
	var scene = null
	for _i in 120:
		await process_frame
		scene = current_scene
		if scene != null and scene.name == "LevelScreen" and scene.get("controller") != null:
			break
	if scene == null or scene.name != "LevelScreen":
		_check(false, "portrait deck regression check loads the level")
		return
	await _frames(6)
	var deck: Button = scene.deck_a_btn
	var stack := deck.get_meta("deck_stack") as Control
	# The portrait decks are big now: the pile (42 face + 3 x 4 edge, at scale 1) is scaled by the
	# layout's "deck_card_scale" to fill the 92 px table, keeping the same proportions.
	var k := float(scene._layout["deck_card_scale"])
	_check(k > 1.4, "portrait deck cards are much bigger than before (scale %.2f)" % k)
	_check(deck.size.is_equal_approx(Vector2(54.0, 42.0) * k),
		"portrait deck pile hit area scales with the layout (%s)" % str(deck.size))
	var portrait_face: Rect2 = deck.get_meta("face_rect")
	_check(portrait_face.size.is_equal_approx(Vector2(42.0, 42.0) * k),
		"portrait face is 42 x scale (%s)" % str(portrait_face.size))
	_check(stack != null and stack.size.is_equal_approx(Vector2(54.0, 42.0) * k),
		"portrait deck stack keeps its proportions (4 px edge step x scale)")

func _finish(errors: Array) -> void:
	LevelLoader.deterministic = false
	if _game != null:
		_game.settings["gyro_parallax"] = _saved_gyro_enabled
		_tilt_service.set_enabled(_saved_gyro_enabled)
		_game.save_path = SaveManager.DEFAULT_PATH
	if _tilt_service != null:
		_tilt_service.set_sensor_provider(Callable())
		_tilt_service.clear_availability_override_for_testing()
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if errors.is_empty():
		print("SMOKE CARD JUICE OK")
		quit(0)
		return
	for e in errors:
		printerr("SMOKE CARD JUICE FAIL: " + e)
	quit(1)
