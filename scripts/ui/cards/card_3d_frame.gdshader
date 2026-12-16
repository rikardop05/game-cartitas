shader_type spatial;
// The approved frame lighting is baked into frame_lit (same atlas UV as the glb). Keep that
// baked result unchanged at rest: diffuse response is relative to the rest pose, and the
// normal-mapped specular is only the increase above its baked rest response. Adding absolute
// specular here double-lights metal-rich corners and creates a bars-to-corners mismatch.
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal;
uniform sampler2D orm_tex : hint_default_white;
uniform float color_scale = 0.84;
uniform vec3 light_dir = vec3(0.0, 0.0, 1.0);   // toward the key light, world space
uniform vec2 tilt_deg = vec2(0.0);              // (x_deg, y_deg) of the card
uniform float normal_strength = 1.6;
uniform float specular_strength = 0.25;
uniform float specular_power = 8.0;

mat3 rot_x(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
}

mat3 rot_y(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb * color_scale;
	vec3 nm = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	vec3 n0 = normalize(vec3(nm.xy * normal_strength, max(nm.z, 0.25)));
	mat3 rot = rot_y(radians(tilt_deg.y)) * rot_x(radians(tilt_deg.x));
	vec3 n = normalize(rot * n0);
	float d_now = max(dot(n, light_dir), 0.0);
	float d_rest = max(dot(n0, light_dir), 0.0);
	// Relative to the rest pose, bounded so a tilt never darkens (or blows out) the frame.
	// Exactly 1 at rest, per pixel: the reference dot uses the same normal and the identity
	// rotation, and it is only used where it is meaningful (front-facing to the light).
	float light_factor = 1.0;
	if (d_rest > 0.05) {
		light_factor = clamp(d_now / d_rest, 0.85, 1.15);
	}
	float metal = texture(orm_tex, UV).b;
	vec3 half_dir = normalize(light_dir + vec3(0.0, 0.0, 1.0));
	float spec_now = pow(max(dot(n, half_dir), 0.0), specular_power) * metal * specular_strength;
	float spec_rest = pow(max(dot(n0, half_dir), 0.0), specular_power) * metal * specular_strength;
	float spec_delta = max(spec_now - spec_rest, 0.0);
	ALBEDO = base * light_factor + vec3(spec_delta);
	ALPHA = 1.0;
}
