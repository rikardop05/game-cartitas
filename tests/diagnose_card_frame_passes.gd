extends SceneTree

## Temporary pass-isolation capture for the frame luminance issue.
## Usage: Godot --path . --script res://tests/diagnose_card_frame_passes.gd [out_dir]

const SIZE := 512
const GAP := 12
const FACES := ["cat", "rhino", "back"]
const FRAME_TEXTURE := "res://assets/cards/3d/frame_lit.png"
const FRAME_ONLY_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	ALPHA = 1.0;
}
"""

var _renderer: Node
var _viewport: SubViewport
var _card: Card3D
var _out := ""

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path("res://docs/qa/card-3d/round5/passes")
	DirAccess.make_dir_recursive_absolute(_out)
	_renderer = root.get_node_or_null("CardRender3D")
	if _renderer == null:
		printerr("PASS DIAGNOSTIC FAIL: CardRender3D missing")
		quit(1)
		return
	var built: Dictionary = _renderer.call("_build_view", Vector2i(SIZE, SIZE))
	_viewport = built["viewport"] as SubViewport
	_card = built["card"] as Card3D
	if _viewport == null or _card == null:
		printerr("PASS DIAGNOSTIC FAIL: card viewport was not created")
		quit(1)
		return
	await process_frame
	var frame := _card.get_node("Model/Frame") as MeshInstance3D
	var paper := _card.get_node("Model/Paper") as MeshInstance3D
	var char_back := _card.get_node("Model/CharBack") as MeshInstance3D
	var char_front := _card.get_node("Model/CharFront") as MeshInstance3D
	var shadow := _card.get_node("Model/FrameShadow") as MeshInstance3D
	var frame_mat := frame.material_override as ShaderMaterial
	var frame_fx: Material = frame_mat.next_pass
	var original_color_scale: float = frame_mat.get_shader_parameter("color_scale")
	# Shader uniforms with source defaults do not appear in ShaderMaterial.get_shader_parameter
	# until explicitly assigned; this is the current shader's declared default.
	var original_specular := 0.25
	var direct_mat := ShaderMaterial.new()
	var direct_shader := Shader.new()
	direct_shader.code = FRAME_ONLY_SHADER
	direct_mat.shader = direct_shader
	direct_mat.set_shader_parameter("albedo_tex", UiHelpers.hires_texture(FRAME_TEXTURE))
	var modes: Array[Dictionary] = [
		{"name": "00_full_current", "frame_only": false, "fx": true, "specular": original_specular, "scale": original_color_scale, "direct": false, "shadow_only": false},
		{"name": "01_frame_only_base", "frame_only": true, "fx": false, "specular": original_specular, "scale": original_color_scale, "direct": false, "shadow_only": false},
		{"name": "02_frame_only_next_pass", "frame_only": true, "fx": true, "specular": original_specular, "scale": original_color_scale, "direct": false, "shadow_only": false},
		{"name": "03_frame_only_no_specular", "frame_only": true, "fx": false, "specular": 0.0, "scale": original_color_scale, "direct": false, "shadow_only": false},
		{"name": "04_frame_only_texture_direct", "frame_only": true, "fx": false, "specular": 0.0, "scale": 1.0, "direct": true, "shadow_only": false},
		{"name": "05_frame_only_no_specular_scale_096", "frame_only": true, "fx": false, "specular": 0.0, "scale": 0.96, "direct": false, "shadow_only": false},
		{"name": "06_shadow_only_on_paper", "frame_only": false, "fx": false, "specular": 0.0, "scale": original_color_scale, "direct": false, "shadow_only": true},
	]
	for mode in modes:
		var mode_dir := "%s/%s" % [_out, mode["name"]]
		DirAccess.make_dir_recursive_absolute(mode_dir)
		frame.visible = not bool(mode["shadow_only"])
		paper.visible = bool(mode["shadow_only"]) or not bool(mode["frame_only"])
		char_back.visible = not bool(mode["frame_only"]) and not bool(mode["shadow_only"])
		char_front.visible = not bool(mode["frame_only"]) and not bool(mode["shadow_only"])
		shadow.visible = bool(mode["shadow_only"]) or not bool(mode["frame_only"])
		frame_mat.next_pass = frame_fx if bool(mode["fx"]) else null
		frame_mat.set_shader_parameter("specular_strength", float(mode["specular"]))
		frame_mat.set_shader_parameter("color_scale", float(mode["scale"]))
		frame.material_override = direct_mat if bool(mode["direct"]) else frame_mat
		for face in FACES:
			_card.reset_fx()
			_card.set_face(face)
			await process_frame
			await RenderingServer.frame_post_draw
			var rendered := _viewport.get_texture().get_image()
			if rendered == null or rendered.is_empty():
				printerr("PASS DIAGNOSTIC FAIL: empty image for %s/%s" % [mode["name"], face])
				continue
			if rendered.get_format() != Image.FORMAT_RGBA8:
				rendered.convert(Image.FORMAT_RGBA8)
			var flat := _flat(face)
			_save_pair(flat, rendered, mode_dir, face)
			print("PASS SHOT %s %s" % [mode["name"], face])
		frame.material_override = frame_mat
	frame_mat.next_pass = frame_fx
	frame_mat.set_shader_parameter("specular_strength", original_specular)
	frame_mat.set_shader_parameter("color_scale", original_color_scale)
	quit(0)

func _flat(face: String) -> Image:
	var texture := UiHelpers.hires_texture("res://assets/cards/card_%s.png" % face)
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	return image

func _save_pair(flat: Image, rendered: Image, directory: String, face: String) -> void:
	var sheet := Image.create_empty(SIZE * 2 + GAP, SIZE, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.10, 0.11, 0.15))
	sheet.blit_rect(flat, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	sheet.blit_rect(rendered, Rect2i(0, 0, SIZE, SIZE), Vector2i(SIZE + GAP, 0))
	sheet.save_png("%s/rest_%s_flat_vs_3d.png" % [directory, face])
