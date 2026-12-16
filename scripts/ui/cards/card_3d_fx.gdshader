shader_type spatial;
// Premultiplied-alpha blending adds the colour without writing the destination alpha
// (blend_add accumulated ALPHA = 1 over the whole quad, turning the planes' borders into an
// opaque black slab over the frame). ALPHA stays 0 and the colour is added straight on top.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;

// Shine + holographic foil for the real 3D card, drawn as a next_pass over the frame and over
// the paper / character planes. Same formulas as card_juice.gdshader, now on the 3D geometry:
// the mask is the geometry itself (frame) or the plane's own alpha (through mask_tex).

uniform vec2 tilt = vec2(0.0);         // (y_rot, x_rot) / 20, sway already included
uniform float shine_strength = 0.0;
uniform float holo_strength = 0.0;
uniform float holo_phase = 0.0;
// Negative uses Godot TIME. A nonnegative value freezes the effect for deterministic A/B captures.
uniform float effect_time_override = -1.0;
uniform float strength_scale = 1.0;    // 1.0 on the frame, inner_strength on the planes
uniform bool use_mask = false;
uniform bool use_uv_card_coords = false;
uniform sampler2D mask_tex;
uniform float card_extent = 1.914;     // card art size in metres (1914 px at 1 m = 1000 px)

varying vec2 card_uv;

void vertex() {
	// Model-space position normalised to the card art square: the frame's atlas UV is useless
	// for the diagonal band, the planes' position is in the same space.
	card_uv = use_uv_card_coords ? UV : VERTEX.xy / card_extent + vec2(0.5);
}

vec3 rainbow(float h) {
	return 0.5 + 0.5 * cos(6.2831853 * (h + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	vec2 c = card_uv - vec2(0.5);
	float effect_time = effect_time_override >= 0.0 ? effect_time_override : TIME;
	float mask = use_mask ? texture(mask_tex, UV).a : 1.0;
	if (mask < 0.08) {
		// Nothing to shine on (the planes' transparent border, mostly): leave the base pass.
		discard;
	}
	vec3 add = vec3(0.0);
	if (shine_strength > 0.0) {
		// A soft diagonal sweep whose position follows the tilt.
		float axis = dot(c, normalize(vec2(1.0, -0.7)));
		float centre = tilt.x * 0.8 - tilt.y * 0.5;
		float band = exp(-pow((axis - centre) * 4.5, 2.0));
		add += shine_strength * band * 0.5 * mask * strength_scale * vec3(1.0, 0.96, 0.86);
	}
	if (holo_strength > 0.0) {
		float h = fract((c.x * 0.9 + c.y * 1.1) * 1.3 + effect_time * 0.12 + tilt.x * 0.6 + holo_phase * 0.1);
		vec3 foil = rainbow(h);
		float bands = 0.5 + 0.5 * sin((c.x - c.y) * 7.0 + effect_time * 0.9 + holo_phase);
		add += foil * holo_strength * (0.25 + 0.75 * bands) * 0.32 * mask * strength_scale;
	}
	ALBEDO = add;
	ALPHA = 0.0;
}
