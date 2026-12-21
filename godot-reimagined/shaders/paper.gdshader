shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Folded paper: flat facets (normals come from screen derivatives, so any deformation stays
// crisp), pale creases on real folds, translucent backlight, and the states a paper ship can
// be in: folded for a dash, torn, scorched, flashed, crumpled into a ball, or veiled.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 crease_color : source_color = vec4(1.0, 0.97, 0.90, 1.0);
uniform float crease_px = 0.95;
uniform float crease_mix = 0.42;
// x: fold 0..1, y: tear 0..1, z: crumple 0..1, w: flash 0..1
instance uniform vec4 state = vec4(0.0);
// x: roll flex, y: flutter, z: seed, w: veil 0..1
instance uniform vec4 motion = vec4(0.0);
// x: slither amount, y: slither speed
instance uniform vec4 rig = vec4(0.0);

varying vec3 lpos;
varying vec4 cu;

float h31(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Keeps white stock just under clipping while saturated stock stays vivid.
vec3 stock_tone(vec3 c) {
	float m = min(c.r, min(c.g, c.b));
	return c * mix(1.0, 0.80, smoothstep(0.25, 0.92, m));
}

vec3 to_linear(vec3 c) {
	return pow(c, vec3(2.1));
}

void vertex() {
	NORMAL = vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y);   // straight up: only used as the shadow offset
	lpos = VERTEX;
	cu = CUSTOM0;
	vec3 p = VERTEX;
	float ax = abs(p.x);
	float bend = COLOR.a;
	p.y += bend * ax * ax * (0.05 * sin(TIME * 9.0 + motion.z * 6.28 + p.z * 2.0) * motion.y);
	p.y += bend * p.x * ax * 0.10 * motion.x;
	float f = state.x * bend;
	if (rig.x > 0.0) {                                   // slither: a travelling S through the body
		float back = clamp((p.z + 1.1) * 0.5, 0.0, 1.6);
		p.x += sin(p.z * 2.6 - TIME * rig.y) * rig.x * back;
	}
	p.x *= 1.0 - 0.50 * f * smoothstep(0.08, 0.9, ax);
	p.z += ax * 0.62 * f;
	p.y += ax * 0.42 * f;
	if (state.z > 0.0) {
		vec3 cell = floor(VERTEX * 5.0 + 0.5) + motion.z * 13.0;
		vec3 dir = normalize(VERTEX * vec3(0.7, 1.6, 0.7) + vec3(h31(cell), h31(cell + 3.1), h31(cell + 7.7)) - 0.5);
		p = mix(p, dir * (0.34 + 0.22 * h31(cell + 1.7)), smoothstep(0.0, 1.0, state.z));
	}
	VERTEX = p;
}

void fragment() {
	vec3 nrm = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(nrm, VERTEX) > 0.0) nrm = -nrm;
	NORMAL = nrm;
	vec4 g = texture(grain, lpos.xz * 0.42 + lpos.y * 0.2 + motion.z);
	vec3 paint = to_linear(COLOR.rgb);
	vec3 col = paint * (1.0 + (g.r - 0.5) * 0.26);

	float stock = cu.w;
	vec3 b = cu.xyz;
	vec3 aa = fwidth(b);
	vec3 e = smoothstep(aa * crease_px * 0.35, aa * crease_px * 1.35, b);
	float crease = 1.0 - min(min(e.x, e.y), e.z);
	if (stock < 0.5) {
		col = mix(col, crease_color.rgb, crease * crease_mix);
	} else if (stock < 1.5) {
		col = mix(col, vec3(1.0), crease * 0.35);
	}

	float tear = state.y;
	if (tear > 0.001) {
		float away = smoothstep(0.10, 1.15, length(lpos.xz * vec2(1.0, 0.75)));
		float n = texture(grain, lpos.xz * 0.19 + motion.z * 0.7).a * 0.75 + g.r * 0.25;
		float hole = n + (1.0 - away) * 0.65 - tear * 0.92;
		if (hole < 0.0) discard;
		float burnt = 1.0 - smoothstep(0.0, 0.10, hole);
		col = mix(col, vec3(0.10, 0.06, 0.05), burnt * 0.85);
		EMISSION = vec3(1.0, 0.30, 0.05) * (1.0 - smoothstep(0.0, 0.028, hole)) * (0.6 + 0.4 * sin(TIME * 7.0 + lpos.x * 9.0));
	}
	if (stock > 2.5 && stock < 3.5) {
		EMISSION = paint * 0.95;
	}
	if (motion.w > 0.001) {
		// Tracing-paper veil: dissolve in a fine screen, keep the creases.
		float screen = fract(dot(floor(FRAGCOORD.xy * 0.5), vec2(0.754877, 0.569840)));
		if (screen < motion.w * 0.72 * (1.0 - crease)) discard;
		col = mix(col, vec3(0.86, 0.93, 0.95), motion.w * 0.6);
	}
	col = mix(col, vec3(1.0, 0.98, 0.94), state.w);
	EMISSION += vec3(1.0, 0.95, 0.85) * state.w * 0.8;
	ALBEDO = stock_tone(col);
	ROUGHNESS = stock;
}

void light() {
	float stock = ROUGHNESS;
	float nl = dot(NORMAL, LIGHT);
	float front = clamp(nl * 0.82 + 0.18, 0.0, 1.0);
	float through = clamp(-nl, 0.0, 1.0) * 0.30;      // light glowing through the sheet
	DIFFUSE_LIGHT += (front * ATTENUATION + through) * LIGHT_COLOR / PI;
	if (stock > 0.5 && stock < 4.5) {
		vec3 hv = normalize(LIGHT + VIEW);
		float s = pow(max(dot(NORMAL, hv), 0.0), stock < 1.5 ? 60.0 : 22.0);
		SPECULAR_LIGHT += s * (stock < 1.5 ? 0.9 : 0.55) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
