shader_type canvas_item;

// A wind gust drawn from one still frame: a soft band sweeps across the streak (the head draws it
// in, the tail wipes it out), so the stroke seems to be blown across instead of just fading.
// `progress` 0..1 is driven by a tween; `alpha` is the overall bell fade. The sweep runs along the
// sprite's local +x; flipping the sprite (scale.x < 0) mirrors the direction of the wind.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float alpha : hint_range(0.0, 1.0) = 1.0;
uniform float band : hint_range(0.1, 1.0) = 0.6;
uniform float softness : hint_range(0.02, 0.6) = 0.22;
uniform vec2 cell_size = vec2(356.0, 180.0);
uniform vec4 tint : source_color = vec4(1.0);

varying float local_x;

void vertex() {
	local_x = VERTEX.x / cell_size.x + 0.5;
}

void fragment() {
	float head = mix(-softness, 1.0 + band + softness, progress);
	float tail = head - band;
	float shown = smoothstep(head, head - softness, local_x) * (1.0 - smoothstep(tail, tail - softness, local_x));
	COLOR.rgb *= tint.rgb;
	COLOR.a *= shown * alpha;
}
