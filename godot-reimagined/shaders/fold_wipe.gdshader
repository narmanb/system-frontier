shader_type canvas_item;
// Two sheets of pleated card that open and close over the screen like a paper screen.
// Fully shut, the pleats lie almost flat and show the star chart printed on them.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float shut : hint_range(0.0, 1.0) = 0.0;
uniform vec2 canvas = vec2(1280.0, 720.0);
uniform vec3 deep : source_color = vec3(0.055, 0.075, 0.23);
uniform vec3 high : source_color = vec3(0.12, 0.27, 0.55);
uniform vec3 lamp : source_color = vec3(1.0, 0.90, 0.66);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float star(vec2 p, float r) {
	p = abs(p) / r;
	float d = pow(p.x, 0.55) + pow(p.y, 0.55);
	return 1.0 - smoothstep(0.86, 1.0, d);
}

void fragment() {
	const float PLEATS = 8.0;
	vec2 px = UV * canvas;
	float half_w = canvas.x * 0.5;
	bool right = px.x > half_w;
	float d = right ? canvas.x - px.x : px.x;
	float reach = shut * (half_w + 1.0);
	if (d > reach) {
		float a = shut > 0.0 ? 0.55 * exp(-(d - reach) / 26.0) : 0.0;
		COLOR = vec4(0.02, 0.01, 0.08, a);
	} else {
		float w = max(reach / PLEATS, 0.001);
		float u = d / w;
		float k = min(floor(u), PLEATS - 1.0);
		float f = u - k;
		float steep = 1.0 - shut;
		float toward = mod(k + (right ? 1.0 : 0.0), 2.0);
		float shade = mix(0.90, 1.10, toward) * mix(1.0, mix(0.55, 1.22, toward), pow(steep, 0.7));
		// where this spot sits on the flat, unfolded sheet
		float sheet = (k + f) * half_w / PLEATS;
		vec2 q = vec2(right ? canvas.x - sheet : sheet, px.y);
		vec3 col = mix(high, deep, smoothstep(0.0, 1.0, length((q - vec2(half_w, canvas.y * 0.52)) / canvas.x) * 1.7));
		vec2 cell = floor(q / 74.0);
		vec2 in_cell = fract(q / 74.0) - 0.5;
		float h = hash(cell);
		vec2 off = (vec2(hash(cell + 7.1), hash(cell + 3.7)) - 0.5) * 0.6;
		col = mix(col, lamp, star((in_cell - off) * 74.0, 3.0 + 10.0 * pow(h, 5.0)) * (0.35 + 0.55 * h));
		// printed orbits
		float r = length((q - vec2(half_w, canvas.y * 0.52)) * vec2(1.0, 1.35));
		float ring = abs(fract(r / 118.0) - 0.5) * 118.0;
		float ang = atan(q.y - canvas.y * 0.52, q.x - half_w);
		float dash = step(0.5, fract(ang * (6.0 + floor(r / 118.0) * 7.0) / 3.14159));
		col = mix(col, vec3(0.55, 0.78, 1.0), (1.0 - smoothstep(0.7, 1.9, ring)) * 0.26 * dash);
		col *= shade * (0.93 + 0.14 * texture(grain, q / 520.0).r);
		float crease = min(f, 1.0 - f) * w;
		col += (toward > 0.5 ? 0.10 : 0.04) * (1.0 - smoothstep(0.6, 2.4, crease));
		float lip = reach - d;
		col += 0.20 * (1.0 - smoothstep(1.0, 3.0, lip)) * step(shut, 0.999);
		COLOR = vec4(col, 1.0);
	}
}
