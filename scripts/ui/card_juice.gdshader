shader_type canvas_item;

// Card "juice": pointer-driven perspective tilt + specular shine (board / deck cards),
// idle sway + holographic foil (Clearing Zone cards) and the depth dim (brightness/saturation).
//
// Credits (both MIT):
//  - "2D Perspective" by Hei, https://godotshaders.com/shader/2d-perspective/ (the vertex/fragment
//    perspective below, with the `rect_size` fix for a TextureRect whose size differs from its texture).
//  - MrEliptik/godot_ui_components, scene `balatro` (Victor Meunier): the tilt/hover/reset feel
//    that level_screen.gd drives these uniforms with.
// Tuning constants live at the top of scripts/ui/level_screen.gd (JUICE_*).

uniform vec2 rect_size = vec2(64.0);
uniform float fov : hint_range(1, 179) = 50.0;
uniform float y_rot : hint_range(-360.0, 360.0) = 0.0;
uniform float x_rot : hint_range(-360.0, 360.0) = 0.0;
uniform float inset : hint_range(0, 1) = 0.0;

// Depth dim (same look as the former dim shader).
uniform float brightness = 1.0;
uniform float saturation = 1.0;

// Effects.
uniform float shine_strength = 0.0;
uniform float holo_strength = 0.0;
uniform float sway_amount = 0.0;   // degrees
uniform float sway_phase = 0.0;
uniform float sway_speed = 1.4;
uniform vec2 sway_axis_sign = vec2(1.0, 1.0);
// Optional paper-only foil used by settled Clearing Zone cards; other card-juice users leave it off.
uniform sampler2D paper_mask_tex : hint_default_black, filter_linear;
uniform float paper_holo_strength : hint_range(0.0, 2.0) = 0.0;
uniform float paper_holo_band_speed : hint_range(0.0, 2.0) = 0.45;
// Negative uses Godot TIME. A nonnegative value freezes the effect for deterministic A/B captures.
uniform float effect_time_override = -1.0;

// Inner-window mask: the shine and the foil are full strength on the studded metal frame and
// only `inner_strength` on the art window (parchment + character), so the frame reads as being
// in front of the recessed art. `inner_rect` is (min.xy, max.xy) in card UV, 0..1, measured on
// the baked frame of assets/cards/card_*.png (~957px: left 17.5%, top 18.5%, right 82.5%,
// bottom 81.5%); `inner_feather` is the soft edge width in UV units.
uniform vec4 inner_rect = vec4(0.175, 0.185, 0.825, 0.815);
uniform float inner_strength : hint_range(0.0, 1.0) = 0.3;
uniform float inner_feather = 0.025;

varying flat vec2 o;
varying vec3 p;
varying vec2 tilt;
varying vec4 vcol;

void vertex() {
	float effect_time = effect_time_override >= 0.0 ? effect_time_override : TIME;
	float t_time = effect_time * sway_speed + sway_phase;
	float xr = x_rot + sway_amount * 0.7 * sin(t_time * 0.83 + sway_phase * 1.7) * sway_axis_sign.x;
	float yr = y_rot + sway_amount * sin(t_time) * sway_axis_sign.y;
	float sin_b = sin(yr / 180.0 * PI);
	float cos_b = cos(yr / 180.0 * PI);
	float sin_c = sin(xr / 180.0 * PI);
	float cos_c = cos(xr / 180.0 * PI);

	mat3 inv_rot_mat;
	inv_rot_mat[0][0] = cos_b;
	inv_rot_mat[0][1] = 0.0;
	inv_rot_mat[0][2] = -sin_b;
	inv_rot_mat[1][0] = sin_b * sin_c;
	inv_rot_mat[1][1] = cos_c;
	inv_rot_mat[1][2] = cos_b * sin_c;
	inv_rot_mat[2][0] = sin_b * cos_c;
	inv_rot_mat[2][1] = -sin_c;
	inv_rot_mat[2][2] = cos_b * cos_c;

	float t = tan(fov / 360.0 * PI);
	p = inv_rot_mat * vec3((UV - 0.5), 0.5 / t);
	float v = (0.5 / t) + 0.5;
	p.xy *= v * inv_rot_mat[2].z;
	o = v * inv_rot_mat[2].xy;
	tilt = vec2(yr, xr) / 20.0;
	vcol = COLOR;

	VERTEX += (UV - 0.5) * rect_size * t * (1.0 - inset);
}

vec3 rainbow(float h) {
	return 0.5 + 0.5 * cos(6.2831853 * (h + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	if (p.z <= 0.0) discard;
	vec2 uv = (p.xy / p.z).xy - o;
	vec4 tex = texture(TEXTURE, uv + 0.5);
	tex.a *= step(max(abs(uv.x), abs(uv.y)), 0.5);
	COLOR = tex * vcol;

	float grey = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(vec3(grey), COLOR.rgb, saturation) * brightness;

	vec2 c = uv; // -0.5..0.5 across the card
	// 1 on the art window, 0 on the metal frame, feathered on each side.
	vec2 w = uv + 0.5; // card UV, 0..1
	float win = smoothstep(inner_rect.x, inner_rect.x + inner_feather, w.x)
		* (1.0 - smoothstep(inner_rect.z - inner_feather, inner_rect.z, w.x))
		* smoothstep(inner_rect.y, inner_rect.y + inner_feather, w.y)
		* (1.0 - smoothstep(inner_rect.w - inner_feather, inner_rect.w, w.y));
	float fx_scale = mix(1.0, inner_strength, win);
	float effect_time = effect_time_override >= 0.0 ? effect_time_override : TIME;
	if (shine_strength > 0.0) {
		// A soft diagonal sweep whose position follows the tilt.
		float axis = dot(c, normalize(vec2(1.0, -0.7)));
		float centre = tilt.x * 0.8 - tilt.y * 0.5;
		float band = exp(-pow((axis - centre) * 4.5, 2.0));
		COLOR.rgb += shine_strength * band * 0.5 * COLOR.a * fx_scale * vec3(1.0, 0.96, 0.86);
	}
	if (holo_strength > 0.0) {
		float h = fract((c.x * 0.9 + c.y * 1.1) * 1.3 + effect_time * 0.12 + tilt.x * 0.6 + sway_phase * 0.1);
		vec3 foil = rainbow(h);
		float bands = 0.5 + 0.5 * sin((c.x - c.y) * 7.0 + effect_time * 0.9 + sway_phase);
		COLOR.rgb += foil * holo_strength * (0.25 + 0.75 * bands) * 0.32 * fx_scale;
	}
	if (paper_holo_strength > 0.0) {
		float paper_mask = texture(paper_mask_tex, uv + 0.5).a;
		float h = fract((c.x * 0.9 + c.y * 1.1) * 1.3 + effect_time * 0.12 + tilt.x * 0.6 + sway_phase * 0.1);
		vec3 foil = rainbow(h);
		float bands = 0.5 + 0.5 * sin((c.x - c.y) * 7.0 + effect_time * paper_holo_band_speed + sway_phase);
		COLOR.rgb += foil * paper_holo_strength * (0.25 + 0.75 * bands) * 0.32 * paper_mask;
	}
}
