shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_mix;
// Cellophane shield: clear facets with bright creases and a rim, fading as the hit dies away.

instance uniform vec4 look = vec4(1.0, 0.0, 0.0, 0.0);      // x strength, y flash
instance uniform vec4 tint = vec4(0.56, 0.9, 1.0, 1.0);

varying vec3 cu;

void vertex() { cu = CUSTOM0.xyz; }

void fragment() {
	vec3 nrm = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(nrm, VERTEX) > 0.0) nrm = -nrm;
	float face = abs(dot(nrm, normalize(-VERTEX)));
	vec3 aa = fwidth(cu);
	vec3 e = smoothstep(aa * 0.4, aa * 1.6, cu);
	float crease = 1.0 - min(min(e.x, e.y), e.z);
	float rim = pow(1.0 - face, 2.2);
	float glint = smoothstep(0.90, 0.98, fract(nrm.x * 1.7 + nrm.y * 2.3 + TIME * 0.6));
	ALBEDO = pow(mix(tint.rgb, vec3(1.0), clamp(crease * 0.7 + look.y * 0.6 + glint * 0.6, 0.0, 1.0)), vec3(1.7));
	ALPHA = clamp(0.10 + rim * 0.62 + crease * 0.55 + glint * 0.30 + look.y * 0.30, 0.0, 1.0) * look.x;
}
