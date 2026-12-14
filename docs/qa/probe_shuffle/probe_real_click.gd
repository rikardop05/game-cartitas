extends SceneTree
# Prova com ENTRADA REAL (Input.parse_input_event), UM clique por execucao para nao alterar o tabuleiro:
# embaralha com a seed dada, escolhe a k-esima carta AVAILABLE do tipo pedido e clica no centro dela.
#   tipo "stolen": centro roubado por no mais alto na arvore e desenhado por baixo (z_index menor)
#   tipo "free"  : centro nao roubado (controle)
# godot --headless --path E:/Cartitas --script res://docs/qa/probe_shuffle/probe_real_click.gd -- <level> <seed> <stolen|free> <k>
var _game

func _init() -> void:
	call_deferred("_run")

func _tree_top_at(scene, p: Vector2) -> Button:
	var best: Button = null
	var best_idx := -1
	for id in scene._board_nodes:
		var n: Button = scene._board_nodes[id]
		if is_instance_valid(n) and n.is_visible_in_tree() and n.mouse_filter == Control.MOUSE_FILTER_STOP \
				and n.get_global_rect().has_point(p) and n.get_index() > best_idx:
			best_idx = n.get_index()
			best = n
	return best

func _click(canvas_at: Vector2) -> void:
	var at: Vector2 = root.get_final_transform() * canvas_at
	var m := InputEventMouseMotion.new()
	m.position = at; m.global_position = at
	Input.parse_input_event(m)
	await process_frame
	await process_frame
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = pressed; ev.position = at; ev.global_position = at
		Input.parse_input_event(ev)
		await process_frame
		await process_frame

func _run() -> void:
	_game = root.get_node_or_null("Game")
	var args := OS.get_cmdline_user_args()
	var level_id := args[0] if args.size() > 0 else "6"
	var seed_value := int(args[1]) if args.size() > 1 else 1000
	var kind := args[2] if args.size() > 2 else "stolen"
	var k := int(args[3]) if args.size() > 3 else 0
	root.size = Vector2i(720, 1280)
	_game.save_path = "user://probe_shuffle_save.json"
	_game.progress = ProgressManager.new()
	_game.endless_run = null
	_game.current_level_id = level_id
	LevelLoader.deterministic = true
	change_scene_to_file("res://scenes/level.tscn")
	var scene
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			scene = current_scene
			break
	var t0 := Time.get_ticks_msec()
	while scene.is_dealing() or CardImpactFx.live_count > 0:
		await process_frame
		if Time.get_ticks_msec() - t0 > 20000:
			break
	for i in 30:
		await process_frame
	var c: GameController = scene.controller
	c.powers.counts["refresh"] = 1
	c.rng.seed = seed_value
	scene._on_power("refresh")
	var t1 := Time.get_ticks_msec()
	while scene.get("_power_animation_active") and Time.get_ticks_msec() - t1 < 20000:
		await process_frame
	for i in 30:
		await process_frame
	var seen := 0
	for card in c.board.cards:
		if card.is_removed() or card.location != Card.Location.BOARD or card.state != Card.State.AVAILABLE:
			continue
		var node := scene._board_nodes[card.id] as Button
		var center := node.get_global_rect().get_center()
		var top := _tree_top_at(scene, center)
		var stolen := top != node and top != null and top.z_index < node.z_index
		if stolen != (kind == "stolen"):
			continue
		if seen < k:
			seen += 1
			continue
		var zone_n := c.zone.size()
		var blocked_before: int = scene.blocked_taps
		await _click(center)
		var played: bool = c.zone.size() != zone_n or card.location != Card.Location.BOARD
		print("RESULT tipo=%s carta=%s layer=%d state=AVAILABLE disabled=%s -> %s (blocked_taps +%d)" % [
			kind, card.id, card.layer, "n/a", "JOGOU" if played else "NAO RESPONDEU", scene.blocked_taps - blocked_before])
		break
	quit(0)
