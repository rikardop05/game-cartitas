extends SceneTree
# Rascunho de diagnostico (QA). Verifica, para toda carta AVAILABLE do tabuleiro, se o clique cai nela.
# O picking de Control do Godot IGNORA z_index: quem recebe o clique e o ULTIMO filho na arvore (entre os
# Controls com mouse_filter STOP sob o ponto). O jogo so ordena visualmente por z_index = layer, e so cria
# os nos em ordem de layer na 1a renderizacao; depois nunca mais reordena os filhos de board_container.
# Uso: godot --headless --path E:/Cartitas --script res://docs/qa/probe_shuffle/probe_shuffle_click.gd -- <level> <n> <modo>
#   modo: refresh (default) | undo | none
var _game

func _init() -> void:
	call_deferred("_run")

# Alvo real do clique no ponto p: ultimo filho (maior get_index) entre os botoes de carta que contem p.
func _tree_top_at(scene, p: Vector2) -> Button:
	var best: Button = null
	var best_idx := -1
	for id in scene._board_nodes:
		var n: Button = scene._board_nodes[id]
		if not is_instance_valid(n) or not n.is_visible_in_tree() or n.mouse_filter != Control.MOUSE_FILTER_STOP:
			continue
		if not n.get_global_rect().has_point(p):
			continue
		if n.get_index() > best_idx:
			best_idx = n.get_index()
			best = n
	return best

func _card_of(scene, node: Button) -> String:
	for id in scene._board_nodes:
		if scene._board_nodes[id] == node:
			return str(id)
	return "?"

var bad_cards := 0
var checked := 0
var center_bad := 0
var pts_total := 0
var pts_stolen := 0

func _audit(scene, c: GameController, tag: String) -> void:
	for card in c.board.cards:
		if card.is_removed() or card.location != Card.Location.BOARD or card.state != Card.State.AVAILABLE:
			continue
		checked += 1
		var node := scene._board_nodes.get(card.id) as Button
		if node == null or node.disabled:
			print("BAD[%s] card=%s sem no ou disabled" % [tag, card.id])
			bad_cards += 1
			continue
		var r := node.get_global_rect()
		var stolen := 0
		var thieves := {}
		var total := 0
		for iy in 7:
			for ix in 7:
				var p := r.position + Vector2((ix + 0.5) / 7.0 * r.size.x, (iy + 0.5) / 7.0 * r.size.y)
				var top := _tree_top_at(scene, p)
				total += 1
				if top != node and top != null and top.z_index < node.z_index:
					stolen += 1
					thieves[_card_of(scene, top)] = top
		pts_total += total
		pts_stolen += stolen
		var ctop := _tree_top_at(scene, r.get_center())
		var center_stolen := ctop != node and ctop != null and ctop.z_index < node.z_index
		if center_stolen:
			center_bad += 1
		if stolen > 0:
			bad_cards += 1
			var desc: Array = []
			for tid in thieves:
				var t: Button = thieves[tid]
				var tc: Card = c.board.get_card(tid)
				desc.append("%s(layer=%d tree_idx=%d disabled=%s)" % [tid, tc.layer, t.get_index(), str(t.disabled)])
			print("BAD[%s] card=%s layer=%d tree_idx=%d: %d/%d pontos roubados%s por %s" % [tag, card.id, card.layer, node.get_index(), stolen, total, " (CENTRO roubado)" if center_stolen else "", str(desc)])

func _run() -> void:
	_game = root.get_node_or_null("Game")
	var args := OS.get_cmdline_user_args()
	var level_id := args[0] if args.size() > 0 else "6"
	var rounds := int(args[1]) if args.size() > 1 else 10
	var mode := args[2] if args.size() > 2 else "refresh"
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
	var c: GameController = scene.controller
	c.clearing_capacity = 40   # a zona nao enche durante o teste
	_audit(scene, c, "inicial")
	if mode == "undoall":
		# toca e desfaz CADA carta disponivel (uma por vez) e audita depois de cada undo
		var ids: Array = []
		for card in c.board.cards:
			if not card.is_removed() and card.location == Card.Location.BOARD and card.state == Card.State.AVAILABLE:
				ids.append(card.id)
		for id in ids:
			scene._on_card(id)
			var t3 := Time.get_ticks_msec()
			while not scene.visuals_settled() and Time.get_ticks_msec() - t3 < 8000:
				await process_frame
			c.powers.counts["undo"] = 1
			scene._on_power("undo")
			t3 = Time.get_ticks_msec()
			while scene.get("_power_animation_active") and Time.get_ticks_msec() - t3 < 20000:
				await process_frame
			await process_frame
			_audit(scene, c, "undo(%s)" % id)
		rounds = 0
	for s in rounds:
		if c.status != GameController.Status.PLAYING:
			break
		if mode == "refresh":
			c.powers.counts["refresh"] = 1
			c.rng.seed = 1000 + s
			scene._on_power("refresh")
		elif mode == "undo":
			# joga uma carta do tabuleiro (a mais baixa disponivel) e desfaz
			var pick: Card = null
			for card in c.board.cards:
				if not card.is_removed() and card.location == Card.Location.BOARD and card.state == Card.State.AVAILABLE:
					if pick == null or card.layer < pick.layer:
						pick = card
			if pick != null:
				scene._on_card(pick.id)
				var t2 := Time.get_ticks_msec()
				while not scene.visuals_settled() and Time.get_ticks_msec() - t2 < 8000:
					await process_frame
			c.powers.counts["undo"] = 1
			scene._on_power("undo")
		if mode != "none":
			var t1 := Time.get_ticks_msec()
			while scene.get("_power_animation_active") and Time.get_ticks_msec() - t1 < 20000:
				await process_frame
			await process_frame
		_audit(scene, c, "%s#%d" % [mode, s])
		# joga uma carta (qualquer disponivel) para o tabuleiro evoluir
		for card in c.board.cards:
			if not card.is_removed() and card.location == Card.Location.BOARD and card.state == Card.State.AVAILABLE:
				scene._on_card(card.id)
				break
		await process_frame
	print("PROBE level=%s modo=%s rodadas=%d cartas_disponiveis_auditadas=%d cartas_com_clique_roubado=%d centro_roubado=%d pontos_roubados=%d/%d" % [level_id, mode, rounds, checked, bad_cards, center_bad, pts_stolen, pts_total])
	quit(0)
