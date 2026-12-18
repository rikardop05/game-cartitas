shader_type spatial;
// Soft frame shadow drawn as a transparent overlay on the paper. The precomputed mask has a
// 19 px feather at 512 px, equivalent to about 70 px at the 1914 px art scale.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D paper_tex : source_color, filter_linear;
uniform sampler2D frame_shadow_mask_tex : filter_linear, repeat_disable;
uniform vec2 shadow_uv_offset = vec2(0.0);
uniform float shadow_strength : hint_range(0.0, 0.5) = 0.35;

void fragment() {
	vec4 paper = texture(paper_tex, UV);
	vec2 mask_uv = clamp(UV + shadow_uv_offset, vec2(0.0), vec2(1.0));
	float edge_shadow = texture(frame_shadow_mask_tex, mask_uv).a;
	ALBEDO = vec3(0.0);
	ALPHA = paper.a * edge_shadow * shadow_strength;
}
