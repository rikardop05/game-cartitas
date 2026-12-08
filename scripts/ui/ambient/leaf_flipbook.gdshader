shader_type canvas_item;

// Particle flipbook for the falling leaves (what CanvasItemMaterial's particles_animation does) plus
// two extras: leaves dim while they pass behind the top button row, so a big leaf never muddies the
// HUD icons, and the colour (leaf tint x per-layer alpha) and the life fade are computed here, from
// uniforms and the particle age, because COLOR does not carry the process material's colour ramp
// into a custom canvas shader on the Compatibility renderer.
// INSTANCE_CUSTOM: y = age 0..1, z = animation phase 0..1 (from anim_offset). The atlas cells have
// clean alpha borders, so mipmaps do not bleed.

uniform int hframes = 4;
uniform int vframes = 2;
// Tint (rgb) and per-layer opacity (a): the back layer is fainter than the front one.
uniform vec4 leaf_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Life fraction where the fade-in ends and the fade-out starts.
uniform float fade_in_end : hint_range(0.001, 0.5) = 0.03;
uniform float fade_out_start : hint_range(0.5, 0.999) = 0.95;
// Top band, as a fraction of the screen height (normalised from the window), and the alpha kept in it.
uniform float band_end : hint_range(0.0, 0.5) = 0.09;
uniform float band_alpha : hint_range(0.0, 1.0) = 0.3;

varying float phase;
varying float age;

void vertex() {
	// The particle quad is the WHOLE atlas; shrink it to one cell so a leaf is cell-sized (not stretched).
	VERTEX /= vec2(float(hframes), float(vframes));
	phase = INSTANCE_CUSTOM.z;
	age = INSTANCE_CUSTOM.y;
}

void fragment() {
	float total = float(hframes * vframes);
	float frame = min(floor(phase * total), total - 1.0);
	vec2 cell = vec2(mod(frame, float(hframes)), floor(frame / float(hframes)));
	vec2 uv = (UV + cell) / vec2(float(hframes), float(vframes));
	vec4 tex = texture(TEXTURE, uv);
	float life = smoothstep(0.0, fade_in_end, age) * (1.0 - smoothstep(fade_out_start, 1.0, age));
	float y = FRAGCOORD.y * SCREEN_PIXEL_SIZE.y;
	float dim = mix(band_alpha, 1.0, smoothstep(band_end * 0.55, band_end, y));
	COLOR = vec4(tex.rgb * leaf_color.rgb, tex.a * leaf_color.a * life * dim);
}
