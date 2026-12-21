shader_type canvas_item;
// Screen-edge warning printed with an ordered-dither screen, like a sixteen-colour desktop.
uniform vec4 tint : source_color = vec4(0.86, 0.16, 0.12, 1.0);
uniform float amount : hint_range(0.0, 1.5) = 0.0;
uniform vec2 canvas = vec2(1280.0, 720.0);
uniform float cell = 4.0;

float bayer(ivec2 p) {
	const int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[(p.y & 3) * 4 + (p.x & 3)]) + 0.5) / 16.0;
}

void fragment() {
	vec2 q = floor(UV * canvas / cell) * cell / canvas * 2.0 - 1.0;
	float d = pow(abs(q.x), 3.4) + pow(abs(q.y), 3.0);
	float k = smoothstep(1.25 - amount * 1.05, 2.1 - amount * 0.55, d) * min(1.0, amount * 1.6);
	float on = step(bayer(ivec2(floor(UV * canvas / cell))), k);
	COLOR = vec4(tint.rgb, on * 0.72);
}
