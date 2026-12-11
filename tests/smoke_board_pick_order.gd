extends SceneTree

## Regression: a free board card must receive its own tap after Refresh (Embaralhar) and Undo.
## Godot picks the tapped Control by tree order (last child wins), not by z_index, while board cards
## are drawn by z_index = layer. Refresh reassigns layers on the same nodes and Undo recreates a node
## at the end of the tree, so without reordering a covered card could steal the tap of a free card
## drawn above it (docs/qa/bug-shuffle-click.md).
## Per level: Undo alone (fresh board), then Refresh with several seeds, each followed by an Undo.
## Checks, after every Refresh and every Undo:
##   1. the card children of board_container have a non-decreasing z_index in tree order;
##   2. the centre of every AVAILABLE card is hit (tree-order pick) by that card itself.

const STEP_TIMEOUT_MS := 20000
const THROWAWAY_SAVE := "user://smoke_board_pick_order_save.json"
const LEVELS := ["3", "6", "10", "15"]
const REFRESH_SEEDS := [1000, 1001, 1002, 1003]
const UNDO_CARDS_PER_LEVEL := 6

var _failures: Array[String] = []
var _game
var _checks := 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = root.get_node_or_null("Game")
	if _game == null:
		_fail("Game autoload not available")
		_finish()
		return
	_game.save_path = THROWAWAY_SAVE
	LevelLoader.deterministic = true
	for level_id in LEVELS:
		await _run_level(level_id)
	_finish()

func _run_level(level_id: String) -> void:
	_game.progress = ProgressManager.new()
	_game.endless_run = null
	_game.current_level_id = level_id
	var previous = current_scene
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level(level_id, previous)
	if scene == null:
		return
	await _wait_until(func(): return not scene.is_dealing() and CardImpactFx.live_count == 0)
	var c: GameController = scene.controller
	c.clearing_capacity = 40  # the zone never fills during the test
	_audit(scene, "L%s initial" % level_id)
	# (b) Undo on its own, before any Refresh: tap and undo available cards one at a time
	# (the undone card's node is recreated at the end of the tree).
	var ids: Array = []
	for card in c.board.cards:
		if _is_available(card) and ids.size() < UNDO_CARDS_PER_LEVEL:
			ids.append(card.id)
	for id in ids:
		var card: Card = c.board.get_card(id)
		if card != null and _is_available(card):
			await _tap_and_undo(scene, card, "L%s undo(%s)" % [level_id, id])
	# (a) Refresh with several seeds; a card is played between refreshes so the board evolves.
	for seed in REFRESH_SEEDS:
		if c.status != GameController.Status.PLAYING:
			break
		c.powers.counts["refresh"] = 1
		c.rng.seed = seed
		scene._on_power("refresh")
		await _wait_power(scene)
		_audit(scene, "L%s refresh(seed %d)" % [level_id, seed])
		# (b) Undo right after the Refresh: tap the lowest available card, then undo it.
		await _tap_and_undo(scene, _lowest_available(c), "L%s refresh(seed %d)+undo" % [level_id, seed])
		var any := _lowest_available(c)
		if any != null and c.status == GameController.Status.PLAYING:
			scene._on_card(any.id)
			await _wait_settled(scene)

func _tap_and_undo(scene, card: Card, tag: String) -> void:
	var c: GameController = scene.controller
	if card == null or c.status != GameController.Status.PLAYING:
		return
	scene._on_card(card.id)
	await _wait_settled(scene)
	if c.status != GameController.Status.PLAYING:
		return
	c.powers.counts["undo"] = 1
	scene._on_power("undo")
	await _wait_power(scene)
	_audit(scene, tag)

func _audit(scene, tag: String) -> void:
	_checks += 1
	var container: Control = scene.board_container
	# 1. Tree order follows layer order.
	var last_z := -2147483648
	for child in container.get_children():
		var node := child as Control
		if node == null or not node.has_meta("card_type"):
			continue
		if node.z_index < last_z:
			_fail("%s: board children out of layer order (z %d after %d, index %d)" % [tag, node.z_index, last_z, node.get_index()])
			break
		last_z = node.z_index
	# 2. Each free card receives a tap at its centre.
	var c: GameController = scene.controller
	for card in c.board.cards:
		if not _is_available(card):
			continue
		var node := scene._board_nodes.get(card.id) as Button
		if node == null or node.disabled:
			_fail("%s: available card %s has no enabled node" % [tag, card.id])
			continue
		var top := _tree_top_at(container, node.get_global_rect().get_center())
		if top != node:
			var thief := "none"
			if top != null:
				thief = "%s(z=%d idx=%d disabled=%s)" % [_card_of(scene, top), top.z_index, top.get_index(), str(top is Button and top.disabled)]
			_fail("%s: centre of card %s (z=%d idx=%d) is picked by %s" % [tag, card.id, node.z_index, node.get_index(), thief])

## Godot's Control picking among siblings: the last child (highest index) under the point that stops
## the mouse wins, whatever its z_index.
func _tree_top_at(container: Control, p: Vector2) -> Control:
	var children := container.get_children()
	for i in range(children.size() - 1, -1, -1):
		var n := children[i] as Control
		if n == null or not n.is_visible_in_tree() or n.mouse_filter != Control.MOUSE_FILTER_STOP:
			continue
		if n.get_global_rect().has_point(p):
			return n
	return null

func _card_of(scene, node: Control) -> String:
	for id in scene._board_nodes:
		if scene._board_nodes[id] == node:
			return str(id)
	return "?"

func _is_available(card: Card) -> bool:
	return not card.is_removed() and card.location == Card.Location.BOARD and card.state == Card.State.AVAILABLE

func _lowest_available(c: GameController) -> Card:
	var pick: Card = null
	for card in c.board.cards:
		if _is_available(card) and (pick == null or card.layer < pick.layer):
			pick = card
	return pick

func _wait_power(scene) -> void:
	await _wait_until(func(): return not bool(scene.get("_power_animation_active")))
	await process_frame

func _wait_settled(scene) -> void:
	await _wait_until(func(): return scene.visuals_settled())

func _wait_level(level_id: String, previous):
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		await process_frame
		var scene = current_scene
		if scene != null and scene != previous and is_instance_valid(scene) and scene.name == "LevelScreen" \
				and scene.get("controller") != null and str(_game.current_level_id) == level_id:
			return scene
	_fail("level %s scene did not load" % level_id)
	return null

func _wait_until(condition: Callable) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < STEP_TIMEOUT_MS:
		if condition.call():
			return true
		await process_frame
	return false

func _fail(message: String) -> void:
	_failures.append(message)
	printerr("FAIL " + message)

func _finish() -> void:
	LevelLoader.deterministic = false
	if _game != null:
		_game.save_path = SaveManager.DEFAULT_PATH
	for path in [THROWAWAY_SAVE, THROWAWAY_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _failures.is_empty():
		print("SMOKE BOARD PICK ORDER OK (%d audits)" % _checks)
		quit(0)
		return
	printerr("SMOKE BOARD PICK ORDER FAIL: %d problem(s) in %d audits" % [_failures.size(), _checks])
	quit(1)
