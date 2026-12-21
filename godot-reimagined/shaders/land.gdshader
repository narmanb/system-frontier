shader_type spatial;
render_mode cull_back, specular_disabled;
// Cut-paper landscape. UV.x carries a continuous height measured in sheets, UV.y the sheet a
// top face belongs to (or -(sheet + 1) for the cut wall under it). From those two numbers the
// shader derives crisp cut edges, contact shade and contour print at any resolution.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 sheet_color[8] : source_color;
uniform vec4 edge_color : source_color = vec4(1.0);
uniform vec4 print_color : source_color = vec4(1.0);
uniform vec4 haze_color : source_color = vec4(0.2, 0.3, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.4, 0.2, 1.0);
uniform float haze_amount = 0.25;
uniform int print_kind = 1;
uniform float water_sheets = 0.0;
uniform float base_y = -7.4;
uniform float sheet_h = 0.74;
uniform vec3 pop_centre = vec3(0.0);
uniform float pop_radius = 1000.0;

varying vec3 wpos;
varying vec2 hl;
varying float slope;

float rise(float t) {
	t = clamp(t, 0.0, 1.0);
	float u = t - 1.0;
	return 1.0 + 2.4 * u * u * u + 1.4 * u * u;
}

void vertex() {
	hl = UV;
	slope = UV2.x;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = rise((pop_radius - distance(w.xz, pop_centre.xz)) / 9.0);
	float lift = (VERTEX.y - base_y);
	VERTEX.y = base_y + lift * mix(0.02, 1.0, k);
	wpos = w;
}

float line(float x, float period, float width) {
	float f = abs(fract(x / period + 0.5) - 0.5) * period;
	float aa = fwidth(x) * 0.8;
	return 1.0 - smoothstep(width - aa, width + aa, f);
}

float dots(vec2 p, float period, float r) {
	vec2 q = (fract(p / period) - 0.5) * period;
	float aa = fwidth(p.x) + fwidth(p.y);
	return 1.0 - smoothstep(r - aa * 0.5, r + aa * 0.5, length(q));
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5);
}

// Rows of dashes that read as set type at a distance.
float greek_text(vec2 p, float row, float word) {
	float r = floor(p.y / row);
	float x = p.x + hash1(vec2(r, 3.0)) * 7.0;
	float cell = floor(x / word);
	float len = 0.45 + 0.5 * hash1(vec2(cell, r));
	float inx = step(fract(x / word), len) * step(0.12, hash1(vec2(cell, r + 9.0)));
	float fy = abs(fract(p.y / row) - 0.5) * row;
	float aa = fwidth(p.y) * 0.8;
	return inx * (1.0 - smoothstep(row * 0.17 - aa, row * 0.17 + aa, fy));
}

float printed(vec2 p, int k, float v) {
	if (print_kind == 1) {            // drafting grid, contour hairlines
		if (k % 2 == 0) {
			float fine = max(line(p.x, 0.8, 0.012), line(p.y, 0.8, 0.012)) * 0.5;
			float bold = max(line(p.x, 4.0, 0.026), line(p.y, 4.0, 0.026));
			return max(fine, bold) * 0.42;
		}
		return line(v, 0.25, 0.012) * 0.30;
	} else if (print_kind == 2) {     // toy prints: dots, stripes, checks
		int m = k % 4;
		if (m == 0) return dots(p + vec2(0.0, floor(p.x / 0.9) * 0.45), 0.9, 0.17) * 0.24;
		if (m == 1) return smoothstep(-0.06, 0.06, sin((p.x + p.y) * 5.2)) * 0.12;
		if (m == 2) return mod(floor(p.x / 1.3) + floor(p.y / 1.3), 2.0) * 0.13;
		return dots(p, 0.42, 0.075) * 0.26;
	} else if (print_kind == 3) {     // staves that bend with the land
		float y = p.y + sin(p.x * 0.22) * 1.1 + v * 0.7;
		float s = mod(y, 3.4);
		float stave = step(s, 1.45) * line(s, 0.29, 0.013);
		vec2 c = vec2(floor(p.x / 1.15), floor(y / 3.4));
		float nx = fract(p.x / 1.15) - 0.5;
		float ny = s - 0.29 * floor(1.0 + 4.0 * hash1(c)) ;
		float head = 1.0 - smoothstep(0.10, 0.125, length(vec2(nx * 1.15 * 0.78 + ny * 0.25, ny)));
		head *= step(0.42, hash1(c + 7.0));
		float stem = (1.0 - smoothstep(0.012, 0.025, abs(nx * 1.15 - 0.12))) * step(-0.72, ny) * step(ny, 0.0) * step(0.42, hash1(c + 7.0));
		return max(stave * 0.7, max(head, stem)) * 0.30;
	} else if (print_kind == 4) {     // ledgers and manuscript
		if (k % 3 == 0) return greek_text(p, 0.24, 0.40) * step(0.06, fract(p.x / 6.0)) * step(0.08, fract(p.y / 4.4)) * 0.26;
		if (k % 3 == 1) return line(p.y, 0.55, 0.012) * 0.22 + line(p.x, 9.0, 0.02) * 0.25;
		return line(v, 0.2, 0.014) * 0.20;
	} else if (print_kind == 5) {     // newsprint columns and halftone
		float col = fract(p.x / 5.2);
		if (k % 2 == 1) return greek_text(p, 0.22, 0.36) * step(0.05, col) * step(col, 0.95) * 0.30;
		float r = 0.03 + 0.10 * smoothstep(0.0, 1.0, fract(v));
		return dots(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p, 0.32, r) * 0.26;
	} else if (print_kind == 6) {     // beach hatch (water handled separately)
		if (k == 4) return dots(p + hash1(floor(p / 0.5)) * 0.2, 0.5, 0.035) * 0.35;
		return line(v, 0.34, 0.013) * 0.35;
	}
	float scratch = line(p.x * 0.8 + p.y * 0.6 + sin(p.y * 0.7) * 0.5, 0.5, 0.012);
	return scratch * 0.16;            // engraver's hatch on black stock
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 g1 = texture(grain, p * 0.23);
	vec4 g2 = texture(grain, p * 0.061 + 0.37);
	float tooth = (g1.r - 0.5) * 0.20 + (g2.r - 0.5) * 0.12;
	vec3 col;
	float depth;
	if (hl.y >= -0.5) {
		int k = int(hl.y + 0.5);
		float v = hl.x;
		float gl = max(slope, 0.05);
		col = sheet_color[k].rgb;
		depth = 1.0 - (float(k) / 7.0);
		bool wet = float(k) < water_sheets - 0.5;
		if (wet) {
			// Paper sea: rings that follow the shoreline and drift ashore.
			float t = v * 5.0 - TIME * 0.22 + (g2.a - 0.5) * 1.6;
			float w = abs(fract(t) - 0.5);
			float aa = fwidth(t) * 0.9;
			float ring = 1.0 - smoothstep(0.035, 0.035 + aa, w);
			float gap = smoothstep(0.35, 0.62, texture(grain, p * 0.035 + vec2(TIME * 0.004, 0.0)).a);
			col = mix(col, print_color.rgb, ring * gap * 0.42);
			float glint = smoothstep(0.80, 0.92, texture(grain, p * 0.16 + vec2(TIME * 0.012, TIME * 0.009)).r);
			col += glint * 0.05;
		} else {
			float ink = printed(p, k, v) * smoothstep(0.25, 0.75, g2.a + 0.12);
			col = mix(col, print_color.rgb, ink);
		}
		// Contact shade against the sheet above, then the pale cut edge.
		float to_wall = (float(k) + 1.0 - v) / gl;
		float shade = (k < 7) ? 1.0 - 0.40 * (1.0 - smoothstep(0.0, 0.95, to_wall)) : 1.0;
		col *= shade;
		if (k > 0) {
			float e = (v - float(k)) / gl;
			float aa = max(length(dFdx(p)), length(dFdy(p)));
			float rim = 1.0 - smoothstep(0.035 + aa * 0.4, 0.035 + aa * 1.6, e);
			col = mix(col, edge_color.rgb, rim * 0.80);
			col *= 1.0 + 0.10 * (1.0 - smoothstep(0.0, 0.7, e));
		}
	} else {
		int k = int(-hl.y - 1.0 + 0.5);
		float down = clamp(float(k) - hl.x, 0.0, 1.0);
		col = mix(sheet_color[k].rgb, edge_color.rgb, 0.22) * mix(0.96, 0.58, down);
		depth = 1.0 - (float(k) / 7.0);
	}
	col *= 1.0 + tooth;
	col *= 0.96 + 0.09 * g2.a;
	col = mix(col, haze_color.rgb, haze_amount * depth * depth);
	float mn = min(col.r, min(col.g, col.b));
	ALBEDO = col * mix(1.0, 0.72, smoothstep(0.45, 0.98, mn));
	if (print_kind == 7) {
		// Embers creeping along the lowest cut edges of the black stock.
		float low = smoothstep(3.6, 0.6, abs(hl.y + 0.5));
		float vein = smoothstep(0.90, 1.0, fract(hl.x)) * step(-0.5, hl.y);
		float pulse = 0.5 + 0.5 * sin(TIME * 1.3 + g2.a * 14.0);
		EMISSION = glow_color.rgb * vein * low * (0.35 + 0.65 * pulse) * 0.9;
	}
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((g1.g - 0.5) * 0.30, 0.0, (g1.b - 0.5) * 0.30, 0.0)).xyz);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = clamp(nl * 0.80 + 0.20, 0.0, 1.0);
	float cloud = texture(grain, wpos.xz * 0.011 + vec2(TIME * 0.0035, TIME * 0.0016)).a;
	float sky = mix(1.0, 0.70, smoothstep(0.52, 0.70, cloud));
	DIFFUSE_LIGHT += wrap * ATTENUATION * sky * LIGHT_COLOR / PI;
}
