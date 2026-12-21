shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Wet ink on stacked paper sheets: the arms wobble, the edges stay cut and crisp.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float wobble = 0.10;
uniform float speed = 1.0;
instance uniform vec4 state = vec4(0.0);     // y tear, z shrink, w flash
instance uniform vec4 motion = vec4(0.0);    // x anger 0..1, z seed, w veil

varying vec3 lpos;
varying float stock;

void vertex() {
	NORMAL = vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y);   // straight up: only used as the shadow offset
	lpos = VERTEX;
	stock = CUSTOM0.w;
	float r = length(VERTEX.xz);
	float a = atan(VERTEX.z, VERTEX.x);
	float t = TIME * speed * (1.0 + motion.x * 0.9);
	float s = motion.z * 6.2831;
	float w = sin(a * 3.0 + t * 1.7 + s) * 0.5 + sin(a * 5.0 - t * 2.3 + s * 1.7) * 0.32 + sin(a * 8.0 + t * 3.3 + s) * 0.18;
	float k = smoothstep(0.15, 1.0, r);
	VERTEX.xz *= 1.0 + w * wobble * k;
	VERTEX.y += sin(t * 2.0 + s + r * 2.0) * 0.05 * k;
	VERTEX *= 1.0 - state.z * 0.8;
}

void fragment() {
	vec3 nrm = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(nrm, VERTEX) > 0.0) nrm = -nrm;
	NORMAL = nrm;
	vec4 g = texture(grain, lpos.xz * 0.35 + motion.z);
	vec3 paint = pow(COLOR.rgb, vec3(2.1));
	vec3 col = paint * (1.0 + (g.r - 0.5) * 0.22);
	if (state.y > 0.001) {
		float hole = g.a * 0.8 + g.r * 0.2 + 0.18 - state.y * 0.85;
		if (hole < 0.0) discard;
		EMISSION = vec3(1.0, 0.16, 0.38) * (1.0 - smoothstep(0.0, 0.05, hole));
	}
	if (motion.w > 0.001) {
		float screen = fract(dot(floor(FRAGCOORD.xy * 0.5), vec2(0.754877, 0.569840)));
		if (screen < motion.w) discard;
	}
	col = mix(col, vec3(1.0, 0.95, 0.97), state.w * 0.85);
	EMISSION += paint * 0.20 + vec3(1.0, 0.8, 0.9) * state.w * 0.5;
	ALBEDO = col;
	ROUGHNESS = stock;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (clamp(nl * 0.8 + 0.2, 0.0, 1.0) * ATTENUATION) * LIGHT_COLOR / PI;
	vec3 hv = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += (pow(max(dot(NORMAL, hv), 0.0), 40.0) * 0.55 + pow(max(dot(NORMAL, hv), 0.0), 8.0) * 0.10) * ATTENUATION * LIGHT_COLOR / PI;
}
