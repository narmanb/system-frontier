shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Instanced paper scenery. Shares the paper look, adds the pop-up rise and a light sway.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 crease_color : source_color = vec4(1.0, 0.97, 0.90, 1.0);
uniform vec4 haze_color : source_color = vec4(0.3, 0.4, 0.5, 1.0);
uniform float haze_amount = 0.12;
uniform float sway = 0.03;
uniform vec3 pop_centre = vec3(0.0);
uniform float pop_radius = 1000.0;

varying vec3 lpos;
varying vec4 cu;

float rise(float t) {
	t = clamp(t, 0.0, 1.0);
	float u = t - 1.0;
	return 1.0 + 3.2 * u * u * u + 2.2 * u * u;
}

void vertex() {
	NORMAL = vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y);   // straight up: only used as the shadow offset
	lpos = VERTEX;
	cu = CUSTOM0;
	vec3 o = MODEL_MATRIX[3].xyz;
	float k = rise((pop_radius - 2.5 - distance(o.xz, pop_centre.xz)) / 6.0);
	float w = sin(TIME * 1.4 + o.x * 0.6 + o.z * 0.4) + 0.5 * sin(TIME * 2.9 + o.x);
	VERTEX.x += w * sway * VERTEX.y * VERTEX.y;
	VERTEX *= vec3(mix(0.6, 1.0, k), max(k, 0.001), mix(0.6, 1.0, k));
}

void fragment() {
	vec3 nrm = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(nrm, VERTEX) > 0.0) nrm = -nrm;
	NORMAL = nrm;
	vec4 g = texture(grain, lpos.xz * 0.5 + lpos.y * 0.3);
	vec3 paint = pow(COLOR.rgb, vec3(2.1));
	vec3 col = paint * (1.0 + (g.r - 0.5) * 0.24);
	float stock = cu.w;
	if (stock < 0.5) {
		vec3 b = cu.xyz;
		vec3 aa = fwidth(b);
		vec3 e = smoothstep(aa * 0.25, aa * 1.1, b);
		col = mix(col, crease_color.rgb, (1.0 - min(min(e.x, e.y), e.z)) * 0.34);
	}
	col *= mix(0.62, 1.0, smoothstep(0.0, 0.5, lpos.y));      // grounded: darker at the foot
	col = mix(col, haze_color.rgb, haze_amount);
	if (stock > 2.5 && stock < 3.5) EMISSION = paint * 0.95;
	float mn = min(col.r, min(col.g, col.b));
	ALBEDO = col * mix(1.0, 0.80, smoothstep(0.25, 0.92, mn));
	ROUGHNESS = stock;
}

void light() {
	float stock = ROUGHNESS;
	float nl = dot(NORMAL, LIGHT);
	float front = clamp(nl * 0.80 + 0.20, 0.0, 1.0);
	float through = clamp(-nl, 0.0, 1.0) * 0.34;
	DIFFUSE_LIGHT += (front * ATTENUATION + through) * LIGHT_COLOR / PI;
	if (stock > 0.5 && stock < 4.5) {
		vec3 hv = normalize(LIGHT + VIEW);
		SPECULAR_LIGHT += pow(max(dot(NORMAL, hv), 0.0), stock < 3.5 ? 26.0 : 50.0) * 0.6 * ATTENUATION * LIGHT_COLOR / PI;
	}
}
