shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Cut-paper engine flames. Animated on twos, like stop-motion: the shape holds for a few
// frames, then jumps. INSTANCE_CUSTOM: seed, power 0..1.

varying float along;

float h(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void vertex() {
	float beat = floor(TIME * 16.0) + INSTANCE_CUSTOM.x * 91.0;
	along = VERTEX.z;
	float jag = h(beat + floor(VERTEX.x * 7.0) * 3.1) - 0.5;
	VERTEX.z *= 0.72 + 0.56 * h(beat);
	VERTEX.x += (h(beat + 5.0) - 0.5) * 0.35 * along * along;
	VERTEX.x *= 1.0 + 0.18 * jag;
	VERTEX *= vec3(1.0, 1.0, smoothstep(0.02, 0.35, INSTANCE_CUSTOM.y));
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.1));
}
