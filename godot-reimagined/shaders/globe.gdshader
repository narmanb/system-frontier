shader_type spatial;
render_mode cull_back, specular_disabled;
// Paper planets: the landscape idea wrapped round a ball. UV.x continuous sheet value, UV.y the
// sheet a facet belongs to (or -(sheet + 1) on cut walls), UV2.x slope in sheets per view unit.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 sheet_color[8] : source_color;
uniform vec4 edge_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform vec4 air_color : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float air = 0.55;
uniform vec4 night_color : source_color = vec4(0.05, 0.06, 0.14, 1.0);
uniform float gores = 12.0;           // meridian seams of the paper globe
uniform float cities = 0.0;           // lamplight on the night side
uniform float top_sheet = 5.0;

varying vec3 opos;
varying vec2 hl;
varying float slope;

void vertex() {
	hl = UV;
	slope = UV2.x;
	opos = VERTEX;
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5);
}

void fragment() {
	vec3 n = normalize(opos);
	vec3 an = abs(n);
	vec2 q = an.y > max(an.x, an.z) ? opos.xz : (an.x > an.z ? opos.zy : opos.xy);
	vec4 g1 = texture(grain, q * 0.23);
	vec4 g2 = texture(grain, q * 0.071 + 0.3);
	vec3 col;
	float night = 0.0;
	if (hl.y >= -0.5) {
		int k = int(hl.y + 0.5);
		float v = hl.x;
		float gl = max(slope, 0.05);
		col = sheet_color[k].rgb;
		float aa = max(length(dFdx(opos)), length(dFdy(opos)));
		if (float(k) < top_sheet - 0.5) {
			float to_wall = (float(k) + 1.0 - v) / gl;
			col *= 1.0 - 0.34 * (1.0 - smoothstep(0.0, 0.62, to_wall));
		}
		if (k > 0) {
			float e = (v - float(k)) / gl;
			float rim = 1.0 - smoothstep(0.03 + aa * 0.4, 0.03 + aa * 1.6, e);
			col = mix(col, edge_color.rgb, rim * 0.78);
		}
		night = hash1(floor(q * 3.4) + float(k)) ;
	} else {
		int k = int(-hl.y - 1.0 + 0.5);
		float down = clamp(float(k) - hl.x, 0.0, 1.0);
		col = mix(sheet_color[k].rgb, edge_color.rgb, 0.25) * mix(0.96, 0.60, down);
	}
	// Gore seams, like a globe pasted together from printed strips.
	float lon = atan(n.z, n.x) / 6.2831853 * gores;
	float w = abs(fract(lon) - 0.5) / gores * 6.2831853 * length(opos.xz);
	float saa = fwidth(w) + 0.004;
	col *= 1.0 - 0.13 * (1.0 - smoothstep(0.02, 0.02 + saa, w));
	col *= 1.0 + (g1.r - 0.5) * 0.24 + (g2.r - 0.5) * 0.12;
	float mn = min(col.r, min(col.g, col.b));
	ALBEDO = col * mix(1.0, 0.74, smoothstep(0.30, 0.95, mn));
	vec2 cell = fract(q * 3.4) - 0.5;
	float lampdot = (1.0 - smoothstep(0.10, 0.18, length(cell))) * step(0.72, night) * cities * step(1.5, hl.y);
	float rim_air = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.6);
	EMISSION = air_color.rgb * rim_air * air;
	ROUGHNESS = lampdot;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((g1.g - 0.5) * 0.3, (g1.b - 0.5) * 0.3, 0.0, 0.0)).xyz);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float day = smoothstep(-0.16, 0.55, nl);
	DIFFUSE_LIGHT += day * mix(0.25, 1.0, ATTENUATION) * LIGHT_COLOR / PI * 1.12;
	SPECULAR_LIGHT += vec3(1.0, 0.82, 0.45) * ROUGHNESS * (1.0 - smoothstep(-0.12, 0.10, nl)) * 0.32;
}
