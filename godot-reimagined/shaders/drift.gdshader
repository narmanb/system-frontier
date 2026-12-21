shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Instanced things that drift: tumbling rocks, confetti dust, paper clouds. Instances wrap
// round the sector on the GPU, so one MultiMesh covers an endless field.
// INSTANCE_CUSTOM: x tumble speed, y phase, z drift scale, w unused.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 crease_color : source_color = vec4(1.0, 0.97, 0.90, 1.0);
uniform vec3 wrap_focus = vec3(0.0);
uniform vec2 wrap_extent = vec2(90.0, 63.0);
uniform vec2 wind = vec2(0.0);
uniform float tumble = 1.0;
uniform float ghost = 0.0;            // 0 solid, 1 fully screened away
uniform float glow = 0.0;
uniform float appear = 1.0;

varying vec3 lpos;
varying vec4 cu;

void vertex() {
	NORMAL = vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y);   // straight up: only used as the shadow offset
	lpos = VERTEX;
	cu = CUSTOM0;
	float t = TIME * INSTANCE_CUSTOM.x * tumble + INSTANCE_CUSTOM.y * 6.2831853;
	float a = t; float b = t * 0.7 + 1.3;
	mat3 rx = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(a), sin(a)), vec3(0.0, -sin(a), cos(a)));
	mat3 ry = mat3(vec3(cos(b), 0.0, -sin(b)), vec3(0.0, 1.0, 0.0), vec3(sin(b), 0.0, cos(b)));
	vec3 v = tumble > 0.0 ? ry * rx * VERTEX : VERTEX;
	mat3 m = mat3(MODEL_MATRIX);
	vec3 o = MODEL_MATRIX[3].xyz + vec3(wind.x, 0.0, wind.y) * TIME * (0.6 + 0.8 * INSTANCE_CUSTOM.z);
	vec2 f = wrap_focus.xz + vec2(0.0, 0.554 * o.y);
	o.xz += round((f - o.xz) / wrap_extent) * wrap_extent;
	vec3 w = o + m * (v * appear);
	VERTEX = inverse(m) * (w - MODEL_MATRIX[3].xyz);
}

void fragment() {
	vec3 nrm = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(nrm, VERTEX) > 0.0) nrm = -nrm;
	NORMAL = nrm;
	if (ghost > 0.0) {
		float screen = fract(dot(floor(FRAGCOORD.xy), vec2(0.754877, 0.569840)));
		if (screen < ghost) discard;
	}
	vec4 g = texture(grain, lpos.xz * 0.5 + lpos.y * 0.3);
	vec3 paint = pow(COLOR.rgb, vec3(2.1));
	vec3 col = paint * (1.0 + (g.r - 0.5) * 0.26);
	if (cu.w < 0.5) {
		vec3 bc = cu.xyz;
		vec3 aa = fwidth(bc);
		vec3 e = smoothstep(aa * 0.25, aa * 1.1, bc);
		col = mix(col, crease_color.rgb, (1.0 - min(min(e.x, e.y), e.z)) * 0.30);
	}
	EMISSION = paint * glow;
	float mn = min(col.r, min(col.g, col.b));
	ALBEDO = col * mix(1.0, 0.80, smoothstep(0.25, 0.92, mn));
	ROUGHNESS = cu.w;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float front = clamp(nl * 0.80 + 0.20, 0.0, 1.0);
	DIFFUSE_LIGHT += (front * ATTENUATION + clamp(-nl, 0.0, 1.0) * 0.32) * LIGHT_COLOR / PI;
	if (ROUGHNESS > 1.5 && ROUGHNESS < 2.5) {
		vec3 hv = normalize(LIGHT + VIEW);
		SPECULAR_LIGHT += pow(max(dot(NORMAL, hv), 0.0), 20.0) * 0.8 * ATTENUATION * LIGHT_COLOR / PI;
	}
}
