extends SceneTree

## Round 7 captures and bottom-contact measurement for the production 12 degree character tilt.

const OUT_DIR := "res://docs/qa/card-3d/round7"
const SIZE := 512
const GAP := 12
const CHARACTER_ANGLE := 12.0
const CARD_TILT := 14.0
const CONTACT_BAND_PX := 32
const CONTACT_X_MIN := 112
const CONTACT_X_MAX := 400
const CROP_RECT := Rect2i(80, 360, 352, 112)
const DISPLAY_FACES: Array[String] = ["cat", "rhino", "duck"]
const METER_FACES: Array[String] = ["cat", "rhino", "duck", "back"]
const TILTS: Array[Vector2] = [
	Vector2(CARD_TILT, CARD_TILT),
	Vector2(CARD_TILT, -CARD_TILT),
	Vector2(-CARD_TILT, CARD_TILT),
	Vector2(-CARD_TILT, -CARD_TILT),
]

var _renderer: Node
var _out := ""
var _gap_lines: PackedStringArray = []

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = ProjectSettings.globalize_path(OUT_DIR)
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	if _renderer == null or not _renderer.call("can_render"):
		printerr("ROUND7 FAIL: a real CardRender3D renderer is required")
		quit(1)
		return
	_renderer.set("character_forward_tilt_degrees", CHARACTER_ANGLE)
	await _renderer.call("prewarm_all")
	await _capture_rest()
	await _capture_tilts_and_measure()
	_write_measurement()
	print("ROUND7 OK dir=%s" % _out)
	quit(0)

func _flat(face: String) -> Image:
	var texture: Texture2D = UiHelpers.hires_texture("res://assets/cards/card_%s.png" % face)
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	return image

func _texture_image(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	if image.get_width() != SIZE or image.get_height() != SIZE:
		image.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	return image

func _save(image: Image, name: String) -> void:
	var path := "%s/%s.png" % [_out, name]
	var error := image.save_png(path)
	if error != OK:
		printerr("ROUND7 FAIL: could not save %s (%d)" % [path, error])
		return
	print("SHOT %s %dx%d" % [path, image.get_width(), image.get_height()])

func _side_by_side(left: Image, right: Image) -> Image:
	var sheet := Image.create_empty(left.get_width() + GAP + right.get_width(), SIZE, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.10, 0.11, 0.15))
	sheet.blit_rect(left, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	sheet.blit_rect(right, Rect2i(0, 0, SIZE, SIZE), Vector2i(SIZE + GAP, 0))
	return sheet

func _overlay(left: Image, right: Image) -> Image:
	var mixed := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var a := left.get_pixel(x, y)
			var b := right.get_pixel(x, y)
			mixed.set_pixel(x, y, Color((a.r + b.r) * 0.5, (a.g + b.g) * 0.5,
				(a.b + b.b) * 0.5, maxf(a.a, b.a)))
	return mixed

func _over_checker(image: Image) -> Image:
	var checker := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var light := ((x / 32) + (y / 32)) % 2 == 0
			checker.set_pixel(x, y, Color(0.86, 0.86, 0.86) if light else Color(0.42, 0.42, 0.46))
	checker.blend_rect(image, Rect2i(Vector2i.ZERO, Vector2i(SIZE, SIZE)), Vector2i.ZERO)
	return checker

func _capture_view(view: CardLiveView) -> Image:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image: Image = view.viewport.get_texture().get_image()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image

func _capture_rest() -> void:
	for face in METER_FACES:
		var view: CardLiveView = _renderer.call("acquire_live", face, Vector2i(SIZE, SIZE))
		view.set_tilt(0.0, 0.0)
		view.set_character_forward_tilt(0.0)
		var reference_rest := await _capture_view(view)
		view.set_character_forward_tilt(CHARACTER_ANGLE)
		var tilted_rest := await _capture_view(view)
		var flat := _flat(face)
		var rendered := _texture_image(_renderer.call("static_texture", face))
		_save(_side_by_side(flat, rendered), "rest_%s_flat_vs_3d" % face)
		if DISPLAY_FACES.has(face):
			_save(_overlay(flat, rendered), "rest_%s_overlay50" % face)
		var maximum := 0
		var total := 0
		var count := 0
		var over_ten := 0
		var alpha_maximum := 0
		for y in SIZE:
			for x in SIZE:
				var a := reference_rest.get_pixel(x, y)
				var b := tilted_rest.get_pixel(x, y)
				var channels_a: Array[float] = [a.r, a.g, a.b]
				var channels_b: Array[float] = [b.r, b.g, b.b]
				var pixel_maximum := 0
				for channel_index in 3:
					var difference := int(round(absf(channels_a[channel_index] - channels_b[channel_index]) * 255.0))
					maximum = maxi(maximum, difference)
					pixel_maximum = maxi(pixel_maximum, difference)
					total += difference
					count += 1
				if pixel_maximum > 10:
					over_ten += 1
				alpha_maximum = maxi(alpha_maximum, int(round(absf(a.a - b.a) * 255.0)))
		var projection_pass := maximum <= 10 and alpha_maximum <= 2 and over_ten == 0
		_gap_lines.append("rest_projection_%s max_rgb=%d/255 mean_rgb=%.4f/255 pixels_gt10=%d max_alpha=%d/255 PASS=%s" % [
			face, maximum, float(total) / float(maxi(1, count)), over_ten, alpha_maximum,
			"yes" if projection_pass else "no"])
		_renderer.call("release_live", view)

func _capture_tilts_and_measure() -> void:
	for face in DISPLAY_FACES:
		var view: CardLiveView = _renderer.call("acquire_live", face, Vector2i(SIZE, SIZE))
		if view == null:
			printerr("ROUND7 FAIL: could not acquire %s view" % face)
			continue
		for pose_index in TILTS.size() + 1:
			var tilt := Vector2.ZERO if pose_index == 0 else TILTS[pose_index - 1]
			var tag := "rest" if pose_index == 0 else "tilt_x%+d_y%+d" % [int(tilt.x), int(tilt.y)]
			view.set_tilt(tilt.x, tilt.y)
			view.set_character_forward_tilt(CHARACTER_ANGLE)
			if pose_index > 0:
				var rendered := await _capture_view(view)
				var checker := _over_checker(rendered)
				_save(checker, "hover_%s_%s_checker" % [face, tag])
				var crop := checker.get_region(CROP_RECT)
				crop.resize(CROP_RECT.size.x * 2, CROP_RECT.size.y * 2, Image.INTERPOLATE_NEAREST)
				_save(crop, "bottom_bar_%s_%s_crop2x" % [face, tag])
			var frame_mask := await _capture_frame_mask(view, tilt)
			var char_mask := await _capture_character_mask(view, face, tilt)
			var result := _measure_contact_gap(view.card, view.viewport.get_camera_3d(), frame_mask, char_mask, face)
			_gap_lines.append("%s %s: paper_gap=%d px / %d target pixels, max=%d px, PASS=%s" % [
				face, tag, result["gap_pixels"], result["target_pixels"], result["max_gap"],
				"yes" if result["gap_pixels"] == 0 and result["target_pixels"] > 0 else "no"])
			if not result["samples"].is_empty():
				_gap_lines.append("  missing source->screen: %s" % ", ".join(result["samples"]))
		_renderer.call("release_live", view)

func _capture_character_mask(view: CardLiveView, face: String, tilt: Vector2) -> Image:
	var card := view.card
	var frame: MeshInstance3D = card._frame
	var paper: MeshInstance3D = card._paper
	var back: MeshInstance3D = card._char_back
	var front: MeshInstance3D = card._char_front
	var shadow := card.get_node_or_null("Model/PaperSoftShadow") as MeshInstance3D
	var visibility: Array[bool] = [frame.visible, paper.visible, back.visible, front.visible]
	if shadow != null:
		visibility.append(shadow.visible)
	var saved_back_material: Material = back.material_override
	var saved_front_material: Material = front.material_override
	frame.visible = false
	paper.visible = false
	back.visible = true
	front.visible = true
	if shadow != null:
		shadow.visible = false
	var mask_material := StandardMaterial3D.new()
	mask_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mask_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mask_material.albedo_texture = load("res://assets/cards/layers/card_%s_char.png" % face) as Texture2D
	mask_material.albedo_color = Color.WHITE
	mask_material.render_priority = 10
	mask_material.no_depth_test = true
	mask_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mask_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mask_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	back.material_override = mask_material
	front.material_override = mask_material
	view.set_character_forward_tilt(CHARACTER_ANGLE)
	view.set_tilt(tilt.x, tilt.y)
	var image := await _capture_view(view)
	frame.visible = visibility[0]
	paper.visible = visibility[1]
	back.visible = visibility[2]
	front.visible = visibility[3]
	if shadow != null:
		shadow.visible = visibility[4]
	back.material_override = saved_back_material
	front.material_override = saved_front_material
	return image

func _capture_frame_mask(view: CardLiveView, tilt: Vector2) -> Image:
	var card := view.card
	var frame: MeshInstance3D = card._frame
	var paper: MeshInstance3D = card._paper
	var back: MeshInstance3D = card._char_back
	var front: MeshInstance3D = card._char_front
	var shadow := card.get_node_or_null("Model/PaperSoftShadow") as MeshInstance3D
	var visibility: Array[bool] = [frame.visible, paper.visible, back.visible, front.visible]
	if shadow != null:
		visibility.append(shadow.visible)
	frame.visible = true
	paper.visible = false
	back.visible = false
	front.visible = false
	if shadow != null:
		shadow.visible = false
	view.set_character_forward_tilt(CHARACTER_ANGLE)
	view.set_tilt(tilt.x, tilt.y)
	var image := await _capture_view(view)
	frame.visible = visibility[0]
	paper.visible = visibility[1]
	back.visible = visibility[2]
	front.visible = visibility[3]
	if shadow != null:
		shadow.visible = visibility[4]
	return image

func _alpha_image(texture_path: String) -> Image:
	var texture := load(texture_path) as Texture2D
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	if image.get_width() != SIZE or image.get_height() != SIZE:
		image.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	return image

func _project_character_point(card: Card3D, camera: Camera3D, local_point: Vector3) -> Vector2:
	var mesh := card._char_front.mesh as ArrayMesh
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var segments := Card3D.CHARACTER_TILT_SUBDIVISIONS
	var row_length := segments + 1
	var bottom_left := uvs[0]
	var bottom_right := uvs[segments]
	var top_left := uvs[segments * row_length]
	var fx := (local_point.x - card._char_front_rest_mesh.get_aabb().position.x) \
		/ card._char_front_rest_mesh.get_aabb().size.x
	var fy := (local_point.y - card._char_front_rest_mesh.get_aabb().position.y) \
		/ card._char_front_rest_mesh.get_aabb().size.y
	var x_cell := clampi(int(floor(fx * segments)), 0, segments - 1)
	var y_cell := clampi(int(floor(fy * segments)), 0, segments - 1)
	var tx := clampf(fx * segments - float(x_cell), 0.0, 1.0)
	var ty := clampf(fy * segments - float(y_cell), 0.0, 1.0)
	var lower_left := y_cell * row_length + x_cell
	var lower_right := lower_left + 1
	var upper_left := lower_left + row_length
	var upper_right := upper_left + 1
	var bottom_uv := bottom_left.lerp(bottom_right, fx)
	var top_uv := top_left.lerp(uvs[segments * row_length + segments], fx)
	var target_uv := bottom_uv.lerp(top_uv, fy)
	var uv_denominator := bottom_right.x - bottom_left.x
	var uv_fy_denominator := top_left.y - bottom_left.y
	var source_fx := (target_uv.x - bottom_left.x) / uv_denominator
	var source_fy := (target_uv.y - bottom_left.y) / uv_fy_denominator
	x_cell = clampi(int(floor(source_fx * segments)), 0, segments - 1)
	y_cell = clampi(int(floor(source_fy * segments)), 0, segments - 1)
	tx = clampf(source_fx * segments - float(x_cell), 0.0, 1.0)
	ty = clampf(source_fy * segments - float(y_cell), 0.0, 1.0)
	lower_left = y_cell * row_length + x_cell
	lower_right = lower_left + 1
	upper_left = lower_left + row_length
	upper_right = upper_left + 1
	var point_local: Vector3
	if tx + ty <= 1.0:
		point_local = vertices[lower_left] * (1.0 - tx - ty) + vertices[lower_right] * tx \
			+ vertices[upper_left] * ty
	else:
		point_local = vertices[lower_right] * (1.0 - ty) + vertices[upper_right] * (tx + ty - 1.0) \
			+ vertices[upper_left] * (1.0 - tx)
	return camera.unproject_position(card.global_transform * card._char_front_mesh_to_card * point_local)

func _measure_contact_gap(card: Card3D, camera: Camera3D, frame_mask: Image,
		actual_character: Image, face: String) -> Dictionary:
	var frame_alpha := _alpha_image("res://assets/cards/3d/moldura_3d.png")
	var character_alpha := _alpha_image("res://assets/cards/layers/card_%s_char.png" % face)
	var character_mesh := card._char_front_rest_mesh as ArrayMesh
	var arrays := character_mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bounds := character_mesh.get_aabb()
	var center := bounds.get_center()
	var corner_uvs: Dictionary = {"bl": Vector2.ZERO, "br": Vector2.ZERO, "tl": Vector2.ZERO, "tr": Vector2.ZERO}
	for index in vertices.size():
		var is_left := vertices[index].x < center.x
		var is_bottom := vertices[index].y < center.y
		var key := ("b" if is_bottom else "t") + ("l" if is_left else "r")
		corner_uvs[key] = uvs[index]
	var bottom_left: Vector2 = corner_uvs["bl"]
	var bottom_right: Vector2 = corner_uvs["br"]
	var top_left: Vector2 = corner_uvs["tl"]
	var target_pixels := 0
	var gap_pixels := 0
	var max_gap := 0
	var samples: PackedStringArray = []
	for source_x in range(CONTACT_X_MIN, CONTACT_X_MAX):
		var bar_y := -1
		for source_y in range(330, 486):
			if frame_alpha.get_pixel(source_x, source_y).a >= 0.5:
				bar_y = source_y
				break
		if bar_y < 0:
			continue
		var contact_y := -1
		for source_y in range(bar_y - 1, maxi(-1, bar_y - CONTACT_BAND_PX - 1), -1):
			if frame_alpha.get_pixel(source_x, source_y).a < 0.5 and character_alpha.get_pixel(source_x, source_y).a >= 0.98:
				contact_y = source_y
				break
		if contact_y < 0 or bar_y - contact_y - 1 > 1:
			continue
		var source_uv := Vector2((float(source_x) + 0.5) / float(SIZE),
			(float(contact_y) + 0.5) / float(SIZE))
		var fx := (source_uv.x - bottom_left.x) / (bottom_right.x - bottom_left.x)
		var fy := (source_uv.y - bottom_left.y) / (top_left.y - bottom_left.y)
		var local_point := Vector3(lerpf(bounds.position.x, bounds.end.x, fx),
			lerpf(bounds.position.y, bounds.end.y, fy), center.z)
		var screen_point := _project_character_point(card, camera, local_point)
		var screen_x := int(round(screen_point.x))
		if screen_x < 0 or screen_x >= SIZE:
			continue
		var screen_y := -1
		for y in range(330, 486):
			if frame_mask.get_pixel(screen_x, y).a >= 0.5:
				screen_y = y
				break
		if screen_y < 0:
			continue
		target_pixels += 1
		var visible_bottom := -1
		for y in range(mini(SIZE - 1, screen_y + CONTACT_BAND_PX),
			maxi(-1, screen_y - CONTACT_BAND_PX - 1), -1):
			if actual_character.get_pixel(screen_x, y).a >= 0.01:
				visible_bottom = y
				break
		var gap := CONTACT_BAND_PX if visible_bottom < 0 else maxi(0, screen_y - visible_bottom - 1)
		if gap > 0:
			gap_pixels += gap
			max_gap = maxi(max_gap, gap)
			if samples.size() < 16:
				samples.append("%d,%d->%d,%d gap%d" % [source_x, contact_y, screen_x, screen_y, gap])
	return {"gap_pixels": gap_pixels, "target_pixels": target_pixels, "max_gap": max_gap, "samples": samples}

func _write_measurement() -> void:
	var all_pass := true
	for line in _gap_lines:
		if line.contains("PASS=no"):
			all_pass = false
	_gap_lines.append("OVERALL %s" % ("PASS" if all_pass else "FAIL"))
	var file := FileAccess.open("%s/character_bar_measure.txt" % _out, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_gap_lines) + "\n")
	print("\n".join(_gap_lines))
