extends SceneTree

## Windowed (GPU) probe of hero render quality. Prints, per view, the on-screen size of the hero
## expression in PHYSICAL pixels against its source visible box (magnification), measures the
## import loss of every expression frame (decoded texture vs source PNG) and saves 1:1 crops of
## the hero from the real Level screen, plus an ideal reference (the source PNG resampled once,
## with Lanczos, to the same on-screen size).
## Usage: godot --path . --script tests/probe_hero_quality.gd -- <out_dir_absolute> [prefix] [level]
## Keep a short timeout when running it.

const SAVE := "user://probe_hero_quality_save.json"
const VIEWS := [
	{"tag": "640x360", "design": Vector2i(640, 360), "scale": 1, "orientation": "landscape"},
	{"tag": "640x360_x3", "design": Vector2i(640, 360), "scale": 3, "orientation": "landscape"},
	{"tag": "640x360_x4", "design": Vector2i(640, 360), "scale": 4, "orientation": "landscape"},
	{"tag": "360x800", "design": Vector2i(360, 800), "scale": 1, "orientation": "portrait"},
	{"tag": "360x800_x2", "design": Vector2i(360, 800), "scale": 2, "orientation": "portrait"},
]

var _out := ""
var _prefix := ""
var _level := "1"
var _game: Node

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(60)
			return current_scene
	return null

# PSNR of the decoded texture against the source, on alpha-premultiplied RGB, plus the worst
# alpha error. Both images RGBA8, same size.
func _import_loss(path: String) -> String:
	var texture := load(path) as Texture2D
	var decoded := texture.get_image()
	if decoded.is_compressed():
		decoded.decompress()
	decoded.convert(Image.FORMAT_RGBA8)
	var had_mipmaps := decoded.has_mipmaps()
	decoded.clear_mipmaps()
	var source := Image.load_from_file(ProjectSettings.globalize_path(path))
	source.convert(Image.FORMAT_RGBA8)
	var a := decoded.get_data()
	var b := source.get_data()
	if a.size() != b.size():
		return "%s size mismatch %s vs %s" % [path, decoded.get_size(), source.get_size()]
	var se := 0.0
	var n := 0
	var worst_alpha := 0
	var worst_rgb := 0
	var i := 0
	while i < a.size():
		var aa := a[i + 3]
		var ba := b[i + 3]
		worst_alpha = maxi(worst_alpha, absi(aa - ba))
		if ba > 8:
			for c in 3:
				var d := float(a[i + c]) * aa / 255.0 - float(b[i + c]) * ba / 255.0
				se += d * d
				worst_rgb = maxi(worst_rgb, absi(a[i + c] - b[i + c]))
			n += 3
		i += 4
	var mse := se / maxf(1.0, float(n))
	var psnr := 99.0 if mse <= 0.0 else 10.0 * log(255.0 * 255.0 / mse) / log(10.0)
	return "LOSS %s psnr=%.2fdB worst_rgb=%d worst_alpha=%d mipmaps=%s" % [path, psnr, worst_rgb, worst_alpha, had_mipmaps]

# The same Mascot box the landscape Level uses (276x360 logical), fully on screen over a flat
# grey, at 1x/3x/4x physical scale: a clean 1:1 crop to diff against the Lanczos ideal.
func _isolated(hero: String) -> void:
	_game.settings["orientation"] = "landscape"
	_game.apply_orientation()
	unload_current_scene()
	await _frames(2)
	for scale in [1, 2, 3, 4]:
		var window: Vector2i = Vector2i(640, 360) * int(scale)
		DisplayServer.window_set_size(window)
		root.size = window
		await _frames(4)
		var bg := ColorRect.new()
		bg.color = Color(0.5, 0.5, 0.5)
		bg.size = Vector2(640, 360)
		root.add_child(bg)
		var m = load("res://scripts/ui/mascot.gd").new()
		m.idle_tips = false
		m.character = hero
		m.size = Vector2(276.0247, 360.0)
		m.position = Vector2(180.0, 0.0)
		bg.add_child(m)
		m.set_mood(0)
		await _frames(12)
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		var k := float(shot.get_height()) / 360.0
		var tex: Texture2D = m._expression_texture
		var draw_rect: Rect2 = m._expression_rect(tex)
		var bounds: Rect2i = m._expression_bounds
		var vis := Rect2(
			m.position + draw_rect.position + Vector2(bounds.position) * draw_rect.size / tex.get_size(),
			Vector2(bounds.size) * draw_rect.size / tex.get_size())
		var px := Rect2i(Vector2i((vis.position * k).round()), Vector2i((vis.size * k).round()))
		shot.get_region(px).save_png("%s/%sisolated_x%d_game.png" % [_out, _prefix, scale])
		var source := Image.load_from_file(ProjectSettings.globalize_path(m._expression_path))
		var ideal := source.get_region(bounds)
		ideal.resize(px.size.x, px.size.y, Image.INTERPOLATE_LANCZOS)
		var flat := Image.create(px.size.x, px.size.y, false, Image.FORMAT_RGBA8)
		flat.fill(Color(0.5, 0.5, 0.5))
		flat.blend_rect(ideal, Rect2i(Vector2i.ZERO, px.size), Vector2i.ZERO)
		flat.save_png("%s/%sisolated_x%d_ideal.png" % [_out, _prefix, scale])
		print("ISOLATED x%d crop=%s frame=%s texel_scale=%.3f filter=%d final_scale=%s" % [scale, px, m._expression_path,
			float(px.size.y) / float(bounds.size.y), m.texture_filter, root.get_final_transform().get_scale()])
		# Same Mascot with trilinear mipmaps forced at every scale (the pre-fix filter), for an A/B.
		m.mipmap_below_scale = INF
		m.queue_redraw()
		await _frames(4)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(px).save_png("%s/%sisolated_x%d_mipfilter.png" % [_out, _prefix, scale])
		bg.queue_free()
		await _frames(2)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/tmp_audit/hero_quality"
	_prefix = args[1] if args.size() > 1 else ""
	_level = args[2] if args.size() > 2 else "1"
	DirAccess.make_dir_recursive_absolute(_out)
	print("SCREEN ", DisplayServer.screen_get_size(), " filter_default=", ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"))
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_orientation = _game.settings.get("orientation", "portrait")
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	_game.progress = ProgressManager.new()
	var hero := HeroRoster.hero_for(_level)
	for mood in 4:
		print(_import_loss(HeroRoster.expression_for(hero, mood)))
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
		_game.apply_orientation()
		var window: Vector2i = view["design"] * int(view["scale"])
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(window)
		root.size = window
		await _frames(4)
		_game.endless_run = null
		_game.current_level_id = _level
		change_scene_to_file("res://scenes/level.tscn")
		var scene = await _wait_level()
		if scene == null:
			print("LEVEL FAIL ", view["tag"])
			continue
		var mascot = scene.mascot
		mascot.idle_tips = false
		mascot.set_mood(0)
		await _frames(10)
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		var screen_xform: Transform2D = mascot.get_global_transform_with_canvas()
		var physical := shot.get_size()
		var k := float(physical.y) / float(root.get_visible_rect().size.y)
		var tex: Texture2D = mascot._expression_texture
		var draw_rect: Rect2 = mascot._expression_rect(tex)
		var bounds: Rect2i = mascot._expression_bounds
		var on_screen_visible_h := float(bounds.size.y) * draw_rect.size.y / tex.get_size().y * k
		print("VIEW %s window=%s logical=%s phys_per_logical=%.3f mascot=%s frame=%s src=%s visible_src_h=%d visible_screen_h=%.1fpx magnification=%.3f" % [
			view["tag"], physical, root.get_visible_rect().size, k, mascot.get_global_rect(),
			mascot._expression_path, tex.get_size(), bounds.size.y, on_screen_visible_h,
			on_screen_visible_h / float(bounds.size.y)])
		# 1:1 crop of the visible hero box on screen.
		var vis := Rect2(
			draw_rect.position + Vector2(bounds.position) * draw_rect.size / tex.get_size(),
			Vector2(bounds.size) * draw_rect.size / tex.get_size())
		var screen_rect := Rect2((screen_xform * vis.position) * k, vis.size * k)
		var crop_rect := Rect2i(screen_rect).intersection(Rect2i(Vector2i.ZERO, physical))
		var crop := shot.get_region(crop_rect)
		crop.save_png("%s/%s%s_game.png" % [_out, _prefix, view["tag"]])
		# Ideal: the source visible box resampled once to the same size (what a perfect pipeline shows).
		var source := Image.load_from_file(ProjectSettings.globalize_path(mascot._expression_path))
		var ideal := source.get_region(bounds)
		ideal.resize(maxi(1, int(round(screen_rect.size.x))), maxi(1, int(round(screen_rect.size.y))), Image.INTERPOLATE_LANCZOS)
		ideal.save_png("%s/%s%s_ideal.png" % [_out, _prefix, view["tag"]])
		shot.save_png("%s/%s%s_full.png" % [_out, _prefix, view["tag"]])
		print("CROP %s rect=%s" % [view["tag"], crop_rect])
	await _isolated(hero)
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings["orientation"] = saved_orientation
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("PROBE HERO QUALITY DONE")
	quit(0)
