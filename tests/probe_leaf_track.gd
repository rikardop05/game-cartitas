extends SceneTree

## Tracks ONE front leaf from spawn until it leaves the screen, in the real Level (windowed, <= 30 s).
## Only the background and the ambient layer stay visible, the other leaf layers are hidden and the
## front layer emits a single leaf; every 0.2 s the leaf's bounding box is found by differencing the
## frame against the empty background. Prints "TRACK t y_center top bottom width alpha_max" rows and a
## verdict: the leaf must stay visible (no vanish) until its top edge is past the bottom edge.
## Usage: godot --path . --script tests/probe_leaf_track.gd -- <out_dir> [level_id] [landscape|portrait] [layer]

const STEP := 0.2
const MAX_SEC := 9.0

func _init() -> void:
	call_deferred("_run")

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame

func _diff_box(base: Image, now: Image) -> Dictionary:
	var min_x := 99999
	var max_x := -1
	var min_y := 99999
	var max_y := -1
	var strongest := 0.0
	var step := 2
	for y in range(0, base.get_height(), step):
		for x in range(0, base.get_width(), step):
			var a := base.get_pixel(x, y)
			var b := now.get_pixel(x, y)
			var d := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			if d > 0.12:
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
				min_y = mini(min_y, y)
				max_y = maxi(max_y, y)
				strongest = maxf(strongest, d)
	return {"min_x": min_x, "max_x": max_x, "min_y": min_y, "max_y": max_y, "strength": strongest}

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/ambient"
	var level_id: String = args[1] if args.size() > 1 else "1"
	var orientation: String = args[2] if args.size() > 2 else "landscape"
	var layer_name: String = args[3] if args.size() > 3 else "LeavesFront"
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.save_path = "user://capture_ambient_save.json"
	game.progress = ProgressManager.new()
	LevelLoader.deterministic = true
	var portrait := orientation == "portrait"
	var window := Vector2i(450, 800) if portrait else Vector2i(1280, 720)
	game.settings["orientation"] = orientation
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(window)
	root.size = window
	game.sync_content_scale()
	await _wait(0.3)
	game.current_level_id = level_id
	game.endless_run = null
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
	root.add_child(level)
	await _wait(1.0)
	var layer := level.find_child("AmbientLayer", true, false) as AmbientLayer
	if layer == null:
		print("TRACK no ambient layer")
		quit(1)
		return
	# Keep only the background and the ambient layer visible.
	for child in level.get_children():
		if child != layer and not str(child.name).to_lower().contains("background") and child is CanvasItem:
			(child as CanvasItem).visible = false
	for emitter in layer.leaf_emitters:
		var gpu := emitter as GPUParticles2D
		gpu.emitting = false
		gpu.visible = str(gpu.name) == layer_name
	var small := layer.small_emitter as GPUParticles2D
	if small != null:
		small.visible = false
	var gusts := layer.get_node_or_null("Gusts") as Node2D
	if gusts != null:
		gusts.visible = false
	await _wait(0.4)
	await RenderingServer.frame_post_draw
	var base := root.get_texture().get_image()
	var tracked: GPUParticles2D
	for emitter in layer.leaf_emitters:
		if str(emitter.name) == layer_name:
			tracked = emitter
	if args.size() > 4 and args[4] == "noturb":
		(tracked.process_material as ParticleProcessMaterial).turbulence_enabled = false
	# Spawn near the middle so the leaf is always on screen (the real layer spawns across the width).
	(tracked.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(10.0, 4.0, 1.0)
	tracked.amount = 1
	tracked.preprocess = 0.0
	tracked.amount_ratio = 1.0
	tracked.one_shot = true
	tracked.explosiveness = 1.0
	tracked.visible = true
	tracked.emitting = false
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	base = root.get_texture().get_image()
	tracked.restart()
	tracked.emitting = true
	print("TRACK image=", base.get_size(), " layer_global_rect=", layer.get_global_rect(), " visible_rect=", root.get_visible_rect())
	var height := layer.get_global_rect().end.y * float(base.get_width()) / maxf(root.get_visible_rect().size.x, 1.0)
	var started := Time.get_ticks_msec()
	var seen_rows := 0
	var last_top := -1
	var last_bottom := -1
	var last_strength := 0.0
	var shots: Array[Image] = []
	var t := 0.0
	print("TRACK layer=", layer_name, " window=", window, " lifetime=", tracked.lifetime, " layer_size=", layer.size, " scale=", root.content_scale_factor)
	while t < MAX_SEC:
		await RenderingServer.frame_post_draw
		t = float(Time.get_ticks_msec() - started) / 1000.0
		var image := root.get_texture().get_image()
		var box := _diff_box(base, image)
		if int(box["max_y"]) >= 0:
			seen_rows += 1
			last_top = int(box["min_y"])
			last_bottom = int(box["max_y"])
			last_strength = float(box["strength"])
			print("TRACK t=%.1f y=%d..%d (h=%d) x=%d..%d w=%d strength=%.2f" % [t, last_top, last_bottom,
				last_bottom - last_top, int(box["min_x"]), int(box["max_x"]), int(box["max_x"]) - int(box["min_x"]), last_strength])
			shots.append(image)
		else:
			print("TRACK t=%.1f (nothing visible)" % t)
		await _wait(STEP)
	var exited := last_top >= height * 0.93
	print("TRACK verdict: last_seen_top=", last_top, " last_seen_bottom=", last_bottom, " screen_h=", int(height),
		" exits_through_bottom=", exited, " last_strength=", snapped(last_strength, 0.01))
	# Contact sheet of the sightings, the tracked leaf outlined in red.
	if shots.size() > 0:
		var cols := 6
		var cell := Vector2i(window.x / 4, window.y / 4)
		var picks: Array[Image] = []
		var every := maxi(1, shots.size() / 12)
		for i in range(0, shots.size(), every):
			picks.append(shots[i])
		var rows := ceili(float(picks.size()) / cols)
		var sheet := Image.create(cell.x * cols, cell.y * rows, false, Image.FORMAT_RGBA8)
		for i in picks.size():
			var small_image := picks[i].duplicate() as Image
			var box := _diff_box(base, small_image)
			for x in range(int(box["min_x"]), int(box["max_x"]) + 1):
				for edge_y in [int(box["min_y"]), int(box["max_y"])]:
					small_image.set_pixel(clampi(x, 0, small_image.get_width() - 1), clampi(edge_y, 0, small_image.get_height() - 1), Color.RED)
			for y in range(int(box["min_y"]), int(box["max_y"]) + 1):
				for edge_x in [int(box["min_x"]), int(box["max_x"])]:
					small_image.set_pixel(clampi(edge_x, 0, small_image.get_width() - 1), clampi(y, 0, small_image.get_height() - 1), Color.RED)
			small_image.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(small_image, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
		sheet.save_png("%s/seq_track_%s_%s_%s.png" % [out, layer_name, level_id, orientation])
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_ambient_save.json"))
	quit(0)
