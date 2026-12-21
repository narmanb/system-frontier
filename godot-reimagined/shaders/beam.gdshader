shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
// Focused starlight: a strip of cellophane with a hot core and running motes.

instance uniform vec4 tint = vec4(0.7, 0.95, 1.0, 1.0);
instance uniform vec4 beam = vec4(1.0, 0.0, 0.0, 0.0);   // x strength, y length in units

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float wave = 0.10 * sin(UV.y * beam.y * 2.2 - TIME * 26.0) + 0.06 * sin(UV.y * beam.y * 5.1 - TIME * 41.0);
	float core = 1.0 - smoothstep(0.16, 0.24, x + wave * 0.4);
	float body = 1.0 - smoothstep(0.52, 0.60, x + wave);
	float edge = body - (1.0 - smoothstep(0.42, 0.50, x + wave));
	vec3 c = mix(tint.rgb * 0.9, vec3(1.0), core);
	c = mix(c, vec3(1.0, 0.97, 0.88), edge * 0.6);
	ALBEDO = pow(c, vec3(1.6));
	ALPHA = clamp(core + body * 0.55 + edge * 0.35, 0.0, 1.0) * beam.x * smoothstep(1.0, 0.82, UV.y);
}
