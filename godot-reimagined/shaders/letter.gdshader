shader_type spatial;
render_mode cull_back, specular_disabled;
// Thick card letters built like the relief of a planet: strips of coloured card,
// each one laid a little lower than the strip above it, on a die-cut cream backing.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 tone_a : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 tone_b : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 tone_c : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 tone_d : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 side_color : source_color = vec3(0.80, 0.30, 0.20);
uniform float tall = 1.0;              // half the height of a letter
uniform float seed = 0.0;
uniform float plain = 0.0;             // 1 = backing card, no strips

varying vec3 lpos;
varying float front;

void vertex() {
	lpos = VERTEX;
	front = step(0.5, NORMAL.z);
}

float edge_at(float x, float k) {
	return sin(x * 1.9 + seed * 2.3 + k * 1.7) * 0.055 + sin(x * 4.3 + seed + k) * 0.022;
}

void fragment() {
	vec4 g = texture(grain, lpos.xy * 0.33 + lpos.z + seed * 0.1);
	float y = lpos.y / tall;
	vec3 face = tone_a;
	float aa = fwidth(y);
	float shade = 1.0;
	float e1 = 0.42 + edge_at(lpos.x, 1.0);
	float e2 = -0.06 + edge_at(lpos.x, 2.0);
	float e3 = -0.52 + edge_at(lpos.x, 3.0);
	face = mix(face, tone_b, 1.0 - smoothstep(e1 - aa, e1 + aa, y));
	face = mix(face, tone_c, 1.0 - smoothstep(e2 - aa, e2 + aa, y));
	face = mix(face, tone_d, 1.0 - smoothstep(e3 - aa, e3 + aa, y));
	for (int i = 0; i < 3; i++) {
		float e = i == 0 ? e1 : (i == 1 ? e2 : e3);
		float d = e - y;
		shade *= 1.0 - 0.34 * step(0.0, d) * (1.0 - smoothstep(0.0, 0.13, d));
		face += 0.16 * step(0.0, -d) * (1.0 - smoothstep(0.018, 0.018 + aa * 2.0, -d));
	}
	face = mix(face * shade, tone_a, plain);
	face *= 1.0 + (g.r - 0.5) * 0.22;
	vec3 side = side_color * (1.0 + (g.g - 0.5) * 0.4) * (0.80 + 0.30 * step(0.5, fract(lpos.z * 8.0)));
	vec3 col = mix(side, face, step(0.5, front));
	ALBEDO = col * 0.86;
	EMISSION = col * 0.05;
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT) * 0.75 + 0.25, 0.0, 1.0);
	DIFFUSE_LIGHT += nl * mix(0.35, 1.0, ATTENUATION) * LIGHT_COLOR / PI;
}
