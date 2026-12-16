class_name Card3D
extends Node3D

# One real 3D card: the approved frame mesh (assets/cards/3d/card_3d.glb) with the painted face
# split into the paper background and the cut-out character on planes inside it. The frame is lit
# and textured with the baked albedo/normal/ORM maps; the planes stay unshaded so the painting is
# preserved. Shine and foil run in a next_pass shader on both (see card_3d_fx.gdshader).
#
# The API is fixed (docs/spec-card-3d-layers.md): set_face, set_tilt, set_shine, set_holo,
# set_sway, flip_to. CardRender3D drives it; nothing here touches the 2D screens.

const FRAME_LIT := "res://assets/cards/3d/frame_lit.png"
const FRAME_NORMAL := "res://assets/cards/3d/frame_normal.png"
const FRAME_ORM := "res://assets/cards/3d/frame_orm.png"
const FRAME_ALPHA_TEXTURE := preload("res://assets/cards/3d/moldura_3d.png")
const LAYERS_DIR := "res://assets/cards/layers/"
const FLAT_DIR := "res://assets/cards/"
const FX_SHADER := preload("res://scripts/ui/cards/card_3d_fx.gdshader")
const FRAME_SHADER := preload("res://scripts/ui/cards/card_3d_frame.gdshader")
const PAPER_SHADOW_SHADER := preload("res://scripts/ui/cards/card_3d_paper_shadow.gdshader")
const FRAME_COLOR_SCALE := 0.96    # one shared frame scale, measured with the pass-isolated frame render
const CARD_EXTENT := 1.914          # metres of the 1914 px art square (1 m = 1000 px)
const PAPER_ART_COLOR_SCALE := 0.97 # shared correction to match the flattened art's paper luminance
const FRAME_FRONT_Z := 0.2259
const PAPER_Z := -0.040
const FRAME_PAPER_DEPTH := FRAME_FRONT_Z - PAPER_Z
const PAPER_SHADOW_STRENGTH := 0.35
const PAPER_SHADOW_MASK_SIZE := 512
const PAPER_SHADOW_RADIUS_PX := 19
const CHARACTER_MAX_FORWARD_TILT := 16.0
const CHARACTER_TILT_SUBDIVISIONS := 64
const CHARACTER_PIVOT_BLEND_HEIGHT := 0.35
const CHARACTER_REST_PIVOT_Y := -0.553
const CHARACTER_REST_PIVOT_Z := 0.2259
const CHARACTER_HINGE_PIVOT_Y := -0.556027
const CHARACTER_HINGE_PIVOT_Z := 0.057784
const CHARACTER_HINGE_RAMP_DEGREES := 1.0
const INNER_STRENGTH := 0.3         # shine/foil on the painted planes (frame is full strength)
const TILT_DIVISOR := 20.0          # same tilt normalisation as card_juice.gdshader

static var _shared_frame_shadow_mask: Texture2D
static var _forward_tilt_mesh_cache: Dictionary = {}

@onready var _frame: MeshInstance3D = $Model/Frame
@onready var _paper: MeshInstance3D = $Model/Paper
@onready var _char_back: MeshInstance3D = $Model/CharBack
@onready var _char_front: MeshInstance3D = $Model/CharFront

# Last face requested (set_face may run before _ready when CardRender3D builds the card).
var face := ""
@export_range(0.0, CHARACTER_MAX_FORWARD_TILT, 0.1) var character_forward_tilt_degrees: float = 12.0:
	set(value):
		character_forward_tilt_degrees = clampf(value, 0.0, CHARACTER_MAX_FORWARD_TILT)
		_apply_character_forward_tilt()
var _tilt := Vector2.ZERO           # degrees: x around X, y around Y
var _flip_angle := 0.0:             # radians, added to the Y rotation during flip_to
	set(value):
		_flip_angle = value
		_apply_rotation()
var _sway_amount := 0.0
var _sway_phase := 0.0
var _sway_speed := 1.4
var _sway_time := 0.0
var _shine := 0.0
var _holo := 0.0
var _holo_phase := 0.0
var _paper_mat: StandardMaterial3D
var _paper_shadow: MeshInstance3D
var _paper_shadow_mat: ShaderMaterial
var _char_back_mat: StandardMaterial3D
var _char_front_mat: StandardMaterial3D
var _char_back_rest_mesh: Mesh
var _char_front_rest_mesh: Mesh
var _char_back_mesh_to_card := Transform3D.IDENTITY
var _char_front_mesh_to_card := Transform3D.IDENTITY
var _character_pivot_z := CHARACTER_REST_PIVOT_Z
var _character_pivot_y := CHARACTER_REST_PIVOT_Y
var _character_hinge_blend := 0.0
var _character_applied_tilt_degrees := -1.0
var _frame_mat: ShaderMaterial
var _frame_fx: ShaderMaterial
var _key_light_rotation := Vector3(-22.0, -25.0, 0.0)
var _paper_fx: ShaderMaterial
var _char_back_fx: ShaderMaterial
var _char_front_fx: ShaderMaterial
var _fx_materials: Array[ShaderMaterial] = []
var _flip_tween: Tween
var _camera_distance := 0.0
var _focus_z := 0.1

func _ready() -> void:
	_build_materials()
	_apply_plane_compensation()
	set_process(_sway_amount > 0.0)
	if not face.is_empty():
		set_face(face)
	set_tilt(_tilt.x, _tilt.y)
	set_shine(_shine)
	set_holo(_holo, _holo_phase)
	set_sway(_sway_amount, _sway_phase, _sway_speed)

# Called by CardRender3D with its perspective camera distance: the planes sit at different
# depths, so at rest their perspective magnification is undone by scaling x and y around the
# camera axis by (d - z) / (d - focus_z), landing them on the flattened art's pixels.
func setup_camera(distance: float, focus_z: float = 0.1) -> void:
	_camera_distance = distance
	_focus_z = focus_z
	_apply_plane_compensation()
	_align_char_planes()
	_cache_character_rest_geometry()
	_apply_character_forward_tilt()

# Build the two non-rest hinge variants while the renderer warms its live pool. A flip then only
# swaps shared ArrayMesh references; it never generates a 65x65 grid on the input frame.
func prewarm_character_forward_tilt() -> void:
	if _camera_distance <= 0.0 or not is_node_ready():
		return
	var saved_tilt := _tilt
	set_tilt(saved_tilt.x, 90.0)
	set_tilt(saved_tilt.x, 0.1)
	set_tilt(saved_tilt.x, 0.0)

func _apply_plane_compensation() -> void:
	if _camera_distance <= 0.0 or not is_node_ready():
		return
	for plane in [_paper, _char_back, _char_front]:
		if plane == null or plane.mesh == null:
			continue
		var z: float = plane.position.z + plane.mesh.get_aabb().get_center().z
		var factor: float = (_camera_distance - z) / (_camera_distance - _focus_z)
		plane.scale = Vector3(factor, factor, 1.0)
		plane.position.x *= factor
		plane.position.y *= factor

func _build_materials() -> void:
	# Layered transparent pass, ordered by render priority (the planes can overlap in depth
	# without a seam): paper -2, CharBack -1, frame 0, CharFront 1.
	#
	# Frame: the approved lighting is baked in frame_lit, so its shader just draws that colour
	# (calibrated) with a bounded relative light factor from the normal map. Opaque (alpha 1) but
	# drawn in the transparent pass so its priority orders it after CharBack; it always writes
	# depth so the paper behind stays covered.
	_frame_mat = ShaderMaterial.new()
	_frame_mat.shader = FRAME_SHADER
	_frame_mat.set_shader_parameter("albedo_tex", UiHelpers.hires_texture(FRAME_LIT))
	_frame_mat.set_shader_parameter("normal_tex", UiHelpers.hires_texture(FRAME_NORMAL))
	_frame_mat.set_shader_parameter("orm_tex", UiHelpers.hires_texture(FRAME_ORM))
	_frame_mat.set_shader_parameter("color_scale", FRAME_COLOR_SCALE)
	_frame_mat.set_shader_parameter("tilt_deg", Vector2.ZERO)
	_frame_mat.render_priority = 0
	_update_key_light()
	_frame_fx = _make_fx(1.0, false)
	_frame_mat.next_pass = _frame_fx
	_frame.material_override = _frame_mat
	# The frame shadow is painted softly onto the paper from its alpha mask; no mesh shadow caster
	# or real-time shadow map is used. The character's shadow remains baked into the paper texture.
	_frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# The paper art is unshaded so unshadowed pixels retain the approved painted colour. A separate
	# overlay applies only the soft frame edge to the paper alpha.
	_paper_mat = _make_paper_material()
	_paper_fx = _make_fx(INNER_STRENGTH, true)
	_paper_mat.next_pass = _paper_fx
	_paper.material_override = _paper_mat
	_paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paper_shadow = MeshInstance3D.new()
	_paper_shadow.name = "PaperSoftShadow"
	_paper_shadow.mesh = _paper.mesh
	_paper_shadow.transform = _paper.transform
	_paper_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paper_shadow_mat = _make_paper_shadow_material()
	_paper_shadow.material_override = _paper_shadow_mat
	_paper.add_sibling(_paper_shadow)

	# Character planes: same depth (no seam when tilted), order decided by priority.
	_char_back_mat = _make_plane_material(-1)
	_char_front_mat = _make_plane_material(1)
	_char_back_fx = _make_fx(INNER_STRENGTH, true)
	_char_front_fx = _make_fx(INNER_STRENGTH, true)
	_char_back_mat.next_pass = _char_back_fx
	_char_front_mat.next_pass = _char_front_fx
	_char_back.material_override = _char_back_mat
	_char_front.material_override = _char_front_mat
	_char_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_char_front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_materials = [_paper_fx, _char_back_fx, _frame_fx, _char_front_fx]
	# The character planes share one depth (the CharFront's): no seam between them when the
	# card tilts, then the priorities above decide which one covers the other.
	_align_char_planes()

# The key light the frame's relative light factor is computed against (set by CardRender3D,
# which owns the lights).
func set_key_light_rotation(rotation_degrees: Vector3) -> void:
	_key_light_rotation = rotation_degrees
	_update_key_light()

func _update_key_light() -> void:
	if _frame_mat == null:
		return
	var basis := Basis.from_euler(Vector3(deg_to_rad(_key_light_rotation.x),
		deg_to_rad(_key_light_rotation.y), deg_to_rad(_key_light_rotation.z)))
	# Toward the light: a DirectionalLight3D shines along -z of its basis.
	_frame_mat.set_shader_parameter("light_dir", basis.z.normalized())

# Moves CharBack onto CharFront's plane, keeping both meshes where they are in x and y.
func _align_char_planes() -> void:
	if _char_back == null or _char_front == null or _char_back.mesh == null or _char_front.mesh == null:
		return
	var back_z: float = _char_back.position.z + _char_back.mesh.get_aabb().get_center().z
	var front_z: float = _char_front.position.z + _char_front.mesh.get_aabb().get_center().z
	_char_back.position.z += front_z - back_z

# The paper keeps its lit material and is the first layer drawn in the transparent pass.
func _make_paper_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(PAPER_ART_COLOR_SCALE, PAPER_ART_COLOR_SCALE, PAPER_ART_COLOR_SCALE, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = -2
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.roughness = 1.0
	return mat

func _make_paper_shadow_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PAPER_SHADOW_SHADER
	mat.set_shader_parameter("frame_shadow_mask_tex", _get_frame_edge_mask())
	mat.set_shader_parameter("shadow_strength", PAPER_SHADOW_STRENGTH)
	mat.set_shader_parameter("shadow_uv_offset", Vector2.ZERO)
	mat.render_priority = -1
	return mat

static func _get_frame_edge_mask() -> Texture2D:
	if _shared_frame_shadow_mask != null:
		return _shared_frame_shadow_mask
	var source_image := FRAME_ALPHA_TEXTURE.get_image()
	if source_image == null or source_image.is_empty():
		push_error("Card3D could not read the approved frame alpha mask")
		return null
	var image := source_image.duplicate() as Image
	if image == null or image.is_empty():
		push_error("Card3D could not copy the approved frame alpha mask")
		return null
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(PAPER_SHADOW_MASK_SIZE, PAPER_SHADOW_MASK_SIZE, Image.INTERPOLATE_BILINEAR)
	var pixel_count := PAPER_SHADOW_MASK_SIZE * PAPER_SHADOW_MASK_SIZE
	var distances := PackedInt32Array()
	distances.resize(pixel_count)
	distances.fill(1000000)
	for y in PAPER_SHADOW_MASK_SIZE:
		for x in PAPER_SHADOW_MASK_SIZE:
			var index := y * PAPER_SHADOW_MASK_SIZE + x
			if image.get_pixel(x, y).a >= 0.5:
				distances[index] = 0
	# Two chamfer passes approximate Euclidean distance from the opaque frame at 1 px resolution.
	for y in PAPER_SHADOW_MASK_SIZE:
		for x in PAPER_SHADOW_MASK_SIZE:
			var index := y * PAPER_SHADOW_MASK_SIZE + x
			var best := distances[index]
			if x > 0:
				best = mini(best, distances[index - 1] + 3)
			if y > 0:
				best = mini(best, distances[index - PAPER_SHADOW_MASK_SIZE] + 3)
				if x > 0:
					best = mini(best, distances[index - PAPER_SHADOW_MASK_SIZE - 1] + 4)
				if x + 1 < PAPER_SHADOW_MASK_SIZE:
					best = mini(best, distances[index - PAPER_SHADOW_MASK_SIZE + 1] + 4)
			distances[index] = best
	for y in range(PAPER_SHADOW_MASK_SIZE - 1, -1, -1):
		for x in range(PAPER_SHADOW_MASK_SIZE - 1, -1, -1):
			var index := y * PAPER_SHADOW_MASK_SIZE + x
			var best := distances[index]
			if x + 1 < PAPER_SHADOW_MASK_SIZE:
				best = mini(best, distances[index + 1] + 3)
			if y + 1 < PAPER_SHADOW_MASK_SIZE:
				best = mini(best, distances[index + PAPER_SHADOW_MASK_SIZE] + 3)
				if x > 0:
					best = mini(best, distances[index + PAPER_SHADOW_MASK_SIZE - 1] + 4)
				if x + 1 < PAPER_SHADOW_MASK_SIZE:
					best = mini(best, distances[index + PAPER_SHADOW_MASK_SIZE + 1] + 4)
			distances[index] = best
	var radius_units := PAPER_SHADOW_RADIUS_PX * 3
	var rgba := PackedByteArray()
	rgba.resize(pixel_count * 4)
	for index in pixel_count:
		var t := clampf(float(distances[index]) / float(radius_units), 0.0, 1.0)
		var fade := 1.0 - t * t * (3.0 - 2.0 * t)
		var alpha := int(round(fade * 255.0))
		var offset := index * 4
		rgba[offset] = 255
		rgba[offset + 1] = 255
		rgba[offset + 2] = 255
		rgba[offset + 3] = alpha
	var shadow_image := Image.create_from_data(PAPER_SHADOW_MASK_SIZE, PAPER_SHADOW_MASK_SIZE,
		false, Image.FORMAT_RGBA8, rgba)
	_shared_frame_shadow_mask = ImageTexture.create_from_image(shadow_image)
	return _shared_frame_shadow_mask

func _cache_character_rest_geometry() -> void:
	if _char_back == null or _char_front == null or _char_back.mesh == null or _char_front.mesh == null:
		return
	_char_back_rest_mesh = _char_back.mesh
	_char_front_rest_mesh = _char_front.mesh
	var card_inverse := global_transform.affine_inverse()
	_char_back_mesh_to_card = card_inverse * _char_back.global_transform
	_char_front_mesh_to_card = card_inverse * _char_front.global_transform
	_character_pivot_y = CHARACTER_REST_PIVOT_Y
	_character_pivot_z = CHARACTER_REST_PIVOT_Z

func _apply_character_forward_tilt() -> void:
	if _camera_distance <= 0.0 or not is_node_ready():
		return
	if _char_back_rest_mesh == null or _char_front_rest_mesh == null:
		_cache_character_rest_geometry()
	if _char_back_rest_mesh == null or _char_front_rest_mesh == null:
		return
	# The reverse-side emblem is not a character and stays flat when cards flip.
	var angle := 0.0 if face == "back" else clampf(character_forward_tilt_degrees,
		0.0, CHARACTER_MAX_FORWARD_TILT)
	if _char_back_fx != null:
		_char_back_fx.set_shader_parameter("use_uv_card_coords", angle > 0.001)
	if _char_front_fx != null:
		_char_front_fx.set_shader_parameter("use_uv_card_coords", angle > 0.001)
	if angle <= 0.001:
		_character_hinge_blend = 0.0
		_character_applied_tilt_degrees = angle
		_char_back.mesh = _char_back_rest_mesh
		_char_front.mesh = _char_front_rest_mesh
		return
	var current_rotation := Vector2(absf(rad_to_deg(rotation.x)), absf(rad_to_deg(rotation.y)))
	var tilt_amount := clampf(maxf(current_rotation.x, current_rotation.y) / CHARACTER_HINGE_RAMP_DEGREES,
		0.0, 1.0)
	var next_hinge_blend := smoothstep(0.0, 1.0, tilt_amount)
	# Flip tweens update rotation every frame, but the hinge is already fully blended above one
# degree. Keep the exact current mesh while its two geometry inputs stay unchanged instead of
# rebuilding both 65x65 character grids on every tween step.
	if _character_hinge_blend == next_hinge_blend \
			and _character_applied_tilt_degrees == angle:
		return
	_character_hinge_blend = next_hinge_blend
	_character_applied_tilt_degrees = angle
	# As the card starts moving, shift the bend pivot from the approved rest plane to the
	# measured inner face of the bottom bar. The sub-degree ramp closes depth parallax smoothly.
	_character_pivot_y = lerpf(CHARACTER_REST_PIVOT_Y, CHARACTER_HINGE_PIVOT_Y, _character_hinge_blend)
	_character_pivot_z = lerpf(CHARACTER_REST_PIVOT_Z, CHARACTER_HINGE_PIVOT_Z, _character_hinge_blend)
	var theta := deg_to_rad(angle)
	_char_back.mesh = _mesh_tilted_toward_camera(_char_back_rest_mesh, _char_back_mesh_to_card, theta)
	_char_front.mesh = _mesh_tilted_toward_camera(_char_front_rest_mesh, _char_front_mesh_to_card, theta)

func _mesh_tilted_toward_camera(source: Mesh, mesh_to_card: Transform3D, theta: float) -> Mesh:
	if not source is ArrayMesh:
		push_error("Card3D character forward tilt expects an ArrayMesh")
		return source
	if source.get_surface_count() != 1:
		push_error("Card3D character forward tilt expects one mesh surface")
		return source
	var source_arrays := source.surface_get_arrays(0)
	var source_vertices: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
	var source_uvs: PackedVector2Array = source_arrays[Mesh.ARRAY_TEX_UV]
	if source_vertices.size() != 4 or source_uvs.size() != 4:
		push_error("Card3D character forward tilt expects a four-corner plane")
		return source
	var cache_key := _forward_tilt_mesh_cache_key(source, source_arrays, mesh_to_card, theta)
	if _forward_tilt_mesh_cache.has(cache_key):
		return _forward_tilt_mesh_cache[cache_key] as Mesh
	var bounds := source.get_aabb()
	var center := bounds.get_center()
	var corners: Dictionary = {"bl": Vector2.ZERO, "br": Vector2.ZERO, "tl": Vector2.ZERO, "tr": Vector2.ZERO}
	for i in source_vertices.size():
		var is_left := source_vertices[i].x < center.x
		var is_bottom := source_vertices[i].y < center.y
		var key := ("b" if is_bottom else "t") + ("l" if is_left else "r")
		corners[key] = source_uvs[i]
	var result := ArrayMesh.new()
	var card_to_mesh := mesh_to_card.affine_inverse()
	var slope := tan(theta)
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in CHARACTER_TILT_SUBDIVISIONS + 1:
		var fy := float(row) / CHARACTER_TILT_SUBDIVISIONS
		for column in CHARACTER_TILT_SUBDIVISIONS + 1:
			var fx := float(column) / CHARACTER_TILT_SUBDIVISIONS
			var original_local := Vector3(lerpf(bounds.position.x, bounds.end.x, fx),
				lerpf(bounds.position.y, bounds.end.y, fy), center.z)
			var original := mesh_to_card * original_local
			var camera_depth := maxf(0.01, _camera_distance - original.z)
			var screen_x := original.x / camera_depth
			var screen_y := original.y / camera_depth
			var pivot_distance := absf(original.y - _character_pivot_y)
			var pivot_blend := smoothstep(0.0, CHARACTER_PIVOT_BLEND_HEIGHT, pivot_distance)
			var local_slope := tan(theta * pivot_blend)
			var ray_denominator := 1.0 + screen_y * local_slope
			var tilted_y := screen_y * (_camera_distance - _character_pivot_z + _character_pivot_y * local_slope) \
				/ ray_denominator
			var tilted_z := _character_pivot_z + (tilted_y - _character_pivot_y) * local_slope
			var tilted_x := screen_x * (_camera_distance - tilted_z)
			vertices.append(card_to_mesh * Vector3(tilted_x, tilted_y, tilted_z))
			var bottom_uv: Vector2 = corners["bl"].lerp(corners["br"], fx)
			var top_uv: Vector2 = corners["tl"].lerp(corners["tr"], fx)
			uvs.append(bottom_uv.lerp(top_uv, fy))
	for row in CHARACTER_TILT_SUBDIVISIONS:
		for column in CHARACTER_TILT_SUBDIVISIONS:
			var lower_left := row * (CHARACTER_TILT_SUBDIVISIONS + 1) + column
			var lower_right := lower_left + 1
			var upper_left := lower_left + CHARACTER_TILT_SUBDIVISIONS + 1
			var upper_right := upper_left + 1
			indices.append_array(PackedInt32Array([lower_left, lower_right, upper_left,
				lower_right, upper_right, upper_left]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, source.surface_get_material(0))
	result.resource_name = "%s_forward_tilt_%0.1f" % [source.resource_name, rad_to_deg(theta)]
	_forward_tilt_mesh_cache[cache_key] = result
	return result

func _forward_tilt_mesh_cache_key(source: Mesh, source_arrays: Array, mesh_to_card: Transform3D,
		theta: float) -> String:
	# The ramp only spans a fraction of a degree at each end of the flip. Reuse the closest
	# five-thousandth hinge state there; the resulting positional difference is subpixel while it
	# keeps adjacent views on the same geometry entry. The fully open and rest states remain exact.
	var hinge := snappedf(_character_hinge_blend, 0.005)
	var material := source.surface_get_material(0)
	var material_path := material.resource_path if material != null else ""
	var geometry_signature := "%s|%s|%s|%s|%s|%s" % [source.resource_path,
		source.resource_name, str(source_arrays[Mesh.ARRAY_VERTEX]), str(source_arrays[Mesh.ARRAY_TEX_UV]),
		str(mesh_to_card), material_path]
	return "%s|%.5f|%.5f|%.5f|%.5f|%.5f|%d" % [geometry_signature, _camera_distance,
		lerpf(CHARACTER_REST_PIVOT_Y, CHARACTER_HINGE_PIVOT_Y, hinge),
		lerpf(CHARACTER_REST_PIVOT_Z, CHARACTER_HINGE_PIVOT_Z, hinge), theta,
		character_forward_tilt_degrees, CHARACTER_TILT_SUBDIVISIONS]

func set_character_forward_tilt(degrees: float) -> void:
	character_forward_tilt_degrees = degrees

# A painted plane with real alpha: no depth test (the priorities decide what covers it) and no
# depth write (the frame is the only layer that writes depth).
func _make_plane_material(priority: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = priority
	mat.no_depth_test = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mat

func _make_fx(strength: float, masked: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FX_SHADER
	mat.set_shader_parameter("strength_scale", strength)
	mat.set_shader_parameter("use_mask", masked)
	mat.set_shader_parameter("use_uv_card_coords", false)
	mat.set_shader_parameter("card_extent", CARD_EXTENT)
	mat.set_shader_parameter("shine_strength", 0.0)
	mat.set_shader_parameter("holo_strength", 0.0)
	mat.set_shader_parameter("tilt", Vector2.ZERO)
	return mat

# The face of the card: paper background + cut-out character (the back's emblem on the back).
# The frame is shared by every face, only the planes change.
func set_face(value: String) -> void:
	face = value
	if not is_node_ready():
		return
	var bg := UiHelpers.hires_texture(LAYERS_DIR + "card_%s_bg.png" % face)
	var ch := UiHelpers.hires_texture(LAYERS_DIR + "card_%s_char.png" % face)
	if bg == null or ch == null:
		# Missing layers: fall back to the flattened face on the paper plane, no character.
		var flat := UiHelpers.hires_texture(FLAT_DIR + "card_%s.png" % face)
		_paper_mat.albedo_texture = flat
		_paper_shadow_mat.set_shader_parameter("paper_tex", flat)
		_char_back_mat.albedo_texture = null
		_char_front_mat.albedo_texture = null
		_paper_fx.set_shader_parameter("mask_tex", flat)
		_char_back_fx.set_shader_parameter("mask_tex", null)
		_char_front_fx.set_shader_parameter("mask_tex", null)
		_apply_character_forward_tilt()
		return
	_paper_mat.albedo_texture = bg
	_paper_shadow_mat.set_shader_parameter("paper_tex", bg)
	# CharFront draws the cut-out character; CharBack draws the flattened art's lower strip: the
	# character layer is empty below its last row, while the flattened reference keeps the legs
	# going under the bar. Same depth and projection for both planes, so they join seamlessly.
	var flat := UiHelpers.hires_texture(FLAT_DIR + "card_%s.png" % face)
	_char_front_mat.albedo_texture = ch
	_char_back_mat.albedo_texture = flat
	_paper_fx.set_shader_parameter("mask_tex", bg)
	_char_front_fx.set_shader_parameter("mask_tex", ch)
	_char_back_fx.set_shader_parameter("mask_tex", flat)
	_apply_character_forward_tilt()

# Real rotation of the node: x_deg around X (pointer up/down), y_deg around Y (pointer left/right).
func set_tilt(x_deg: float, y_deg: float) -> void:
	_tilt = Vector2(x_deg, y_deg)
	_apply_rotation()

func set_shine(value: float) -> void:
	_shine = value
	for mat in _fx_materials:
		mat.set_shader_parameter("shine_strength", value)

func set_holo(value: float, phase: float = 0.0) -> void:
	_holo = value
	_holo_phase = phase
	for mat in _fx_materials:
		mat.set_shader_parameter("holo_strength", value)
		mat.set_shader_parameter("holo_phase", phase)

func set_sway(amount_deg: float, phase: float, speed: float) -> void:
	_sway_amount = amount_deg
	_sway_phase = phase
	_sway_speed = speed
	_sway_time = 0.0
	set_process(amount_deg > 0.0)
	if amount_deg <= 0.0:
		_apply_rotation()

# Every fx input back to rest: pooled live views are reused across cards (Clearing Zone foil
# must never leak onto a board card) and the static render always starts clean.
func reset_fx() -> void:
	set_sway(0.0, 0.0, 1.4)
	set_tilt(0.0, 0.0)
	set_shine(0.0)
	set_holo(0.0, 0.0)

# Current fx inputs, for tests and debugging.
func fx_state() -> Dictionary:
	return {"tilt": _tilt, "shine": _shine, "holo": _holo, "holo_phase": _holo_phase, "sway": _sway_amount}

func _process(delta: float) -> void:
	_sway_time += delta * _sway_speed
	_apply_rotation()

# Y-axis flip: 0 -> 90 degrees, swap the face, 90 -> 0. Returns the finished signal.
func flip_to(next_face: String, seconds: float) -> Signal:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	var half := maxf(0.01, seconds * 0.5)
	_flip_tween = create_tween()
	_flip_tween.tween_property(self, "_flip_angle", PI * 0.5, half) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(set_face.bind(next_face))
	_flip_tween.tween_property(self, "_flip_angle", 0.0, half) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return _flip_tween.finished

func _apply_rotation() -> void:
	var sway_x := 0.0
	var sway_y := 0.0
	if _sway_amount > 0.0:
		var t := _sway_time + _sway_phase
		sway_x = _sway_amount * 0.7 * sin(t * 0.83 + _sway_phase * 1.7)
		sway_y = _sway_amount * sin(t)
	var x_deg := _tilt.x + sway_x
	var y_deg := _tilt.y + sway_y + rad_to_deg(_flip_angle)
	rotation = Vector3(deg_to_rad(x_deg), deg_to_rad(y_deg), 0.0)
	var tilt := Vector2(y_deg, x_deg) / TILT_DIVISOR
	for mat in _fx_materials:
		mat.set_shader_parameter("tilt", tilt)
	if _paper_shadow_mat != null:
		var shadow_offset := Vector2(-sin(deg_to_rad(y_deg)), -sin(deg_to_rad(x_deg))) \
			* (FRAME_PAPER_DEPTH / CARD_EXTENT)
		_paper_shadow_mat.set_shader_parameter("shadow_uv_offset", shadow_offset)
	if _frame_mat != null:
		_frame_mat.set_shader_parameter("tilt_deg", Vector2(x_deg, y_deg))
	_apply_character_forward_tilt()
