extends SceneTree

## The desert (L9) gust over its bare background (no Board): a forced gust, 12 frames every 0.3 s,
## a contact sheet and the sprite state per frame. Usage (windowed, <= 30 s):
##   godot --path . --script tests/capture_gust_seq.gd -- <out_dir> [landscape|portrait] [art_path]

const FRAMES := 12
const STEP := 0.3

func _init() -> void:
	call_deferred("_run")

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/ambient"
	var orientation: String = args[1] if args.size() > 1 else "landscape"
	var portrait := orientation == "portrait"
	var bg_path: String = args[2] if args.size() > 2 else ("res://assets/ui/backgrounds/level_09_portrait.png" if portrait else "res://assets/ui/backgrounds/level_09.png")
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.save_path = "user://capture_ambient_save.json"
	game.settings["orientation"] = orientation
	var window := Vector2i(450, 800) if portrait else Vector2i(1280, 720)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(window)
	root.size = window
	game.sync_content_scale()
	await _wait(0.3)
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var background := UiHelpers.make_background(not portrait, 0, bg_path)
	host.add_child(background)
	var layer := AmbientLayer.attach(host, bg_path, background, 21)
	await _wait(1.0)
	print("GUST layer=", layer != null, " gusts=", layer != null and layer.profile.has_gusts(), " art=", layer.profile.gust_art if layer != null else "-", " size=", layer.size if layer != null else Vector2.ZERO)
	# A long gust, so the bell stays visible across the frames.
	layer.call("_on_gust_started", 1.0, FRAMES * STEP)
	var shots: Array[Image] = []
	for i in FRAMES:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		shots.append(image)
		image.save_png("%s/seq_gust_%s_%02d.png" % [out, orientation, i])
		var gust := layer.get_node_or_null("Gusts/Gust") as Sprite2D
		if gust != null:
			var shader_material := gust.material as ShaderMaterial
			print("GUST ", i, " pos=", gust.position, " scale=", gust.scale, " frame=", gust.frame, " tex=", gust.texture.resource_path.get_file(),
				" alpha=", snapped(float(shader_material.get_shader_parameter("alpha")), 0.01), " progress=", snapped(float(shader_material.get_shader_parameter("progress")), 0.01),
				" cell=", shader_material.get_shader_parameter("cell_size"))
		else:
			print("GUST ", i, " (no gust sprite)")
		await _wait(STEP)
	var cell := Vector2i(window.x / 3, window.y / 3) if not portrait else Vector2i(window.x / 2, window.y / 2)
	var cols := 4
	var sheet := Image.create(cell.x * cols, cell.y * ceili(float(FRAMES) / cols), false, Image.FORMAT_RGBA8)
	for i in shots.size():
		var small := shots[i].duplicate() as Image
		small.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
	sheet.save_png("%s/seq_gust_%s_sheet.png" % [out, orientation])
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_ambient_save.json"))
	quit(0)
