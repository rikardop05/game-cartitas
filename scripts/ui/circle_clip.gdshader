shader_type canvas_item;

// Round mask for a square texture (the hero face inside the map pin's blue core).
uniform float feather : hint_range(0.0, 0.2) = 0.04;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float d = length(UV - vec2(0.5)) * 2.0;
	COLOR = vec4(tex.rgb, tex.a * (1.0 - smoothstep(1.0 - feather, 1.0, d)));
}
