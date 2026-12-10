extends SceneTree
## Lupa: lista os Controls visiveis que cobrem o retangulo escuro a esquerda do tabuleiro no tutorial (1280x720).
func _init() -> void:
	call_deferred("_run")
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _walk(n: Node, area: Rect2, depth: int) -> void:
	if n is CanvasItem and (n as CanvasItem).is_visible_in_tree() and n is Control:
		var c := n as Control
		var r := c.get_global_rect()
		if r.size.x > 0 and r.intersects(area):
			var extra := ""
			if c is ColorRect: extra = " color=%s" % str((c as ColorRect).color)
			if c is TextureRect: extra = " tex=%s" % str((c as TextureRect).texture.resource_path if (c as TextureRect).texture else "")
			if c is Panel or c is PanelContainer: extra = " style=%s" % str(c.get_theme_stylebox("panel"))
			print("%s%s [%s] rect=%s mod=%s selfmod=%s z=%d%s" % ["  ".repeat(depth), c.name, c.get_class(), r, c.modulate, c.self_modulate, c.z_index, extra])
	for ch in n.get_children():
		_walk(ch, area, depth + 1)
func _run() -> void:
	var game = root.get_node("Game")
	LoadingScreen._test_minimum_seconds = 0.1
	game.set_locale("pt")
	game.progress.reset()
	await _frames(6)
	var previous := current_scene
	game.start_tutorial(false, false)
	var scene = null
	for i in 1200:
		await process_frame
		var s := current_scene
		if s != null and s != previous and s.name == "LevelScreen" and s.get("controller") != null:
			scene = s
			break
	await _frames(120)
	print("WINDOW ", DisplayServer.window_get_size(), " scale=", root.content_scale_factor, " canvas=", root.get_final_transform())
	# 1280x720 px rect x40-185,y135-185 -> canvas via the final transform
	var inv := root.get_final_transform().affine_inverse()
	var a: Vector2 = inv * Vector2(40, 135)
	var b: Vector2 = inv * Vector2(185, 185)
	var area := Rect2(a, b - a)
	print("AREA canvas ", area)
	_walk(root, area, 0)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("E:/Cartitas/docs/qa/tutorial_pc_fresh/probe_dark_rect_tutorial.png")
	quit(0)
