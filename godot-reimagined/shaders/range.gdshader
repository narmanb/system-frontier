shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
// A printed range circle on the flight plane: dashes that turn, and an arc that fills up.

instance uniform vec4 tint = vec4(1.0, 0.9, 0.6, 1.0);
instance uniform vec4 look = vec4(0.0, 1.0, 24.0, 0.05);   // x progress 0..1, y strength, z dashes, w line width

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float w = look.w;
	float aa = fwidth(r);
	float line = 1.0 - smoothstep(w - aa, w, abs(r - (1.0 - w * 1.6)));
	float dash = smoothstep(0.42, 0.46, abs(fract(a * look.z + TIME * 0.22) - 0.5) * 2.0 * 0.9);
	float turn = fract(a + 0.25);
	float filled = step(turn, look.x) * step(0.001, look.x);
	float fat = 1.0 - smoothstep(w * 2.0 - aa, w * 2.0, abs(r - (1.0 - w * 2.4)));
	float m = max(line * dash, fat * filled);
	float back = (1.0 - smoothstep(w * 2.6 - aa, w * 2.6, abs(r - (1.0 - w * 2.4)))) * 0.42 * step(0.001, look.x);
	vec3 c = mix(vec3(0.05, 0.07, 0.16), pow(tint.rgb, vec3(1.8)), m);
	ALBEDO = c;
	ALPHA = max(m, back) * look.y;
}
