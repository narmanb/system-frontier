shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, specular_disabled, shadows_disabled;
// Paper effects that live entirely on the GPU: the CPU writes an instance once, when it is
// born. The instance matrix is not a transform here, it carries the flight plan:
//   column 0: velocity          column 1: size at birth, size at death, drag
//   column 2: spin, rise, yaw   column 3: birthplace
// INSTANCE_CUSTOM: birth time, life, seed, tumble speed. Instance colour alpha: glow.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float clock = 0.0;
uniform float pop = 0.0;              // 0 shrink away, 1 swell then vanish at the rim
uniform float quantise = 0.0;         // stop-motion frames per second, 0 = smooth
uniform float ring_mode = 0.0;        // 1: mesh radius 1 is the outer rim, thins out with age

varying vec3 lpos;
varying float glow;
varying float fade;

void vertex() {
	float age = clock - INSTANCE_CUSTOM.x;
	float life = max(INSTANCE_CUSTOM.y, 0.001);
	float seed = INSTANCE_CUSTOM.z;
	float k = age / life;
	float shown = quantise > 0.0 ? floor(age * quantise) / quantise : age;
	vec3 vel = MODEL_MATRIX[0].xyz;
	vec3 sz = MODEL_MATRIX[1].xyz;
	vec3 sp = MODEL_MATRIX[2].xyz;
	float travel = sz.z > 0.01 ? (1.0 - exp(-sz.z * age)) / sz.z : age;
	vec3 o = MODEL_MATRIX[3].xyz + vel * travel;
	o.y += 0.5 * sp.y * age * age;
	float s = mix(sz.x, sz.y, 1.0 - (1.0 - clamp(k, 0.0, 1.0)) * (1.0 - clamp(k, 0.0, 1.0)));
	s *= mix(smoothstep(1.0, 0.65, k), 1.0, pop);
	if (k >= 1.0 || k < 0.0) s = 0.0;
	fade = k;
	vec3 v = VERTEX;
	if (ring_mode > 0.5) {
		float r = length(v.xz);
		float inner = mix(0.55, 1.0, smoothstep(0.0, 1.0, k));
		v.xz *= mix(inner / max(r, 0.001), 1.0, step(0.9, r));
	}
	float yaw = sp.z + sp.x * shown;
	float tm = INSTANCE_CUSTOM.w;
	if (abs(tm) > 0.001) {
		float a = seed * 6.2831 + shown * tm;
		float ca = cos(a); float sa = sin(a);
		v = vec3(v.x, ca * v.y - sa * v.z, sa * v.y + ca * v.z);
	}
	float cy = cos(yaw); float sy = sin(yaw);
	v = vec3(cy * v.x + sy * v.z, v.y, -sy * v.x + cy * v.z);
	lpos = VERTEX + seed * 3.0;
	glow = COLOR.a;
	VERTEX = (VIEW_MATRIX * vec4(o + v * s, 1.0)).xyz;
}

void fragment() {
	vec3 nrm = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(nrm, VERTEX) > 0.0) nrm = -nrm;
	NORMAL = nrm;
	vec4 g = texture(grain, lpos.xz * 0.6 + lpos.y * 0.3);
	if (pop > 0.5) {                       // tears open from the middle as it dies
		float hole = smoothstep(0.45, 1.0, fade) * 1.25;
		if (length(lpos.xz - vec2(0.0)) * 0.0 + g.a * 0.55 + 0.45 < hole) discard;
	}
	vec3 paint = pow(COLOR.rgb, vec3(2.1));
	ALBEDO = paint * (1.0 + (g.r - 0.5) * 0.30) * 0.85;
	EMISSION = paint * glow;
	ROUGHNESS = 1.0;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (clamp(nl * 0.75 + 0.25, 0.0, 1.0) * ATTENUATION + clamp(-nl, 0.0, 1.0) * 0.3) * LIGHT_COLOR / PI;
}
