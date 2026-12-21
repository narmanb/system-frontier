shader_type spatial;
render_mode cull_back, specular_disabled;
// Deep space as a paper light box: sheets of night-dark card with ever deeper holes cut through
// them toward a glowing heart. Same vertex contract as land.gdshader (UV.x continuous height in
// sheets, UV.y sheet index, or -(sheet + 1) on cut walls), but here sheet 0 is the light and
// sheet 7 the dark card nearest the viewer. Stars are holes pricked through the dark sheets.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 sheet_color[8] : source_color;
uniform vec4 star_warm : source_color = vec4(1.0, 0.88, 0.62, 1.0);
uniform vec4 star_cool : source_color = vec4(0.78, 0.92, 1.0, 1.0);
uniform vec4 chart_color : source_color = vec4(0.6, 0.8, 1.0, 1.0);
uniform vec2 chart_centre = vec2(40.0, 30.0);
uniform float chart_amount = 0.16;
uniform float star_density = 1.0;
uniform float star_from = 3.0;        // sheets at or above this are dark enough to hold stars
uniform float base_y = -22.0;
uniform float dawn = 1.0;             // 0 = lamp off, 1 = lit (sector intro)
uniform float swirl = 0.0;            // turns the heart's light like a slow whirlpool

varying vec3 wpos;
varying vec2 hl;
varying float slope;

void vertex() {
	hl = UV;
	slope = UV2.x;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec4 hash42(vec2 p) {
	vec4 q = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	q += dot(q, q.wzxy + 33.33);
	return fract((q.xxyz + q.yzzw) * q.zywx);
}

// One star per cell. Returns light through the hole; `halo` is the soft bloom on the card.
float star(vec2 p, float cell, float r, float keep, float seed, float cut, out float halo, out float tone) {
	vec2 c = floor(p / cell);
	vec4 h = hash42(c + seed);
	vec2 o = p - (c + 0.22 + h.xy * 0.56) * cell;
	float on = step(h.z, keep);
	float size = r * (0.55 + 0.75 * h.w);
	float a = h.w * 3.0;
	o = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * o;
	float d = length(o);
	float aa = length(fwidth(p)) * 0.8;
	float hole;
	if (cut > 0.5) {                                     // die-cut four-point star
		float s = pow(abs(o.x) / size, 0.62) + pow(abs(o.y) / size, 0.62);
		hole = 1.0 - smoothstep(0.92, 1.08 + aa / size, s);
	} else {
		hole = 1.0 - smoothstep(size - aa * 0.5, size + aa * 0.7, d);
	}
	float tw = 0.76 + 0.24 * sin(TIME * (0.8 + 2.4 * h.x) + h.y * 40.0);
	halo = on * tw * exp(-d / (size * (cut > 0.5 ? 1.25 : 1.6))) * smoothstep(cell * 0.24, cell * 0.05, d);
	tone = h.x;
	return hole * on * tw;
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 g1 = texture(grain, p * 0.17);
	vec4 g2 = texture(grain, p * 0.043 + 0.37);
	float tooth = (g1.r - 0.5) * 0.22 + (g2.r - 0.5) * 0.12;
	float breathe = 0.90 + 0.16 * texture(grain, p * 0.013 + vec2(TIME * 0.006, -TIME * 0.004)).a;
	vec3 col;
	vec3 glow = vec3(0.0);
	float lamp;                       // how much of the sheet's colour is light rather than pigment
	if (hl.y >= -0.5) {
		int k = int(hl.y + 0.5);
		float fk = float(k);
		float v = hl.x;
		float gl = max(slope, 0.03);
		col = sheet_color[k].rgb;
		lamp = 1.0 - smoothstep(1.0, 6.5, fk) * 0.72;
		float aa = max(length(dFdx(p)), length(dFdy(p)));
		// Thicker toward the next sheet up: the light falls off under the overhang.
		if (k < 7) {
			float to_wall = (fk + 1.0 - v) / gl;
			col *= 1.0 - 0.42 * (1.0 - smoothstep(0.0, 1.7, to_wall));
		}
		// Rim of the hole: bright cut edge, light spilling up over the card.
		if (k > 0) {
			float e = (v - fk) / gl;
			vec3 below = sheet_color[k - 1].rgb;
			glow += below * exp(-e * 1.9) * 0.30;
			float rim = 1.0 - smoothstep(0.045 + aa * 0.4, 0.045 + aa * 1.7, e);
			col = mix(col, mix(below, vec3(1.0, 0.97, 0.90), 0.42), rim * 0.92);
			lamp = mix(lamp, 1.0, rim);
		}
		if (fk >= star_from - 0.5) {
			// Chart ink: rings, spokes and ticks printed in pale line on the dark card.
			vec2 q = p - chart_centre;
			float rad = max(length(q), 0.001);
			float ang = atan(q.y, q.x) / 6.2831853;
			float arc = 6.2831853 * rad;                      // distances measured in view units, so no seam at +-PI
			float pw = aa * 0.8;
			float ring_d = abs(fract(rad / 9.0 + 0.5) - 0.5) * 9.0;
			float mid_d = abs(fract(rad / 9.0) - 0.5) * 9.0;
			float spoke_d = abs(fract(ang * 12.0 + 0.5) - 0.5) / 12.0 * arc;
			float tick_d = abs(fract(ang * 144.0 + 0.5) - 0.5) / 144.0 * arc;
			float ink = 1.0 - smoothstep(0.022, 0.022 + pw * 1.6, ring_d);
			ink = max(ink, (1.0 - smoothstep(0.018, 0.018 + pw * 1.6, mid_d)) * step(0.5, fract(rad * 0.0 + ang * floor(arc / 1.1))) * 0.75);
			ink = max(ink, (1.0 - smoothstep(0.014, 0.014 + pw * 1.6, spoke_d)) * step(4.5, rad) * 0.6);
			ink = max(ink, (1.0 - smoothstep(0.014, 0.014 + pw * 1.6, tick_d)) * (1.0 - step(0.42, ring_d)) * step(8.0, rad) * 0.8);
			col = mix(col, chart_color.rgb, ink * chart_amount * smoothstep(0.2, 0.7, g2.a + 0.15));
			// Stars pricked through the card.
			float dens = star_density * (0.45 + 0.55 * smoothstep(star_from, 7.0, fk));
			float h1; float h2; float h3; float h0; float t1; float t2; float t3; float t0;
			float s0 = star(p, 0.62, 0.020, 0.34 * dens, 3.0, 0.0, h0, t0) * 0.75;
			float s1 = star(p + 0.31, 1.35, 0.040, 0.52 * dens, 11.0, 0.0, h1, t1);
			float s2 = star(p + 0.9, 3.6, 0.080, 0.46 * dens, 27.0, 0.0, h2, t2);
			float s3 = star(p + 2.2, 8.2, 0.46, 0.50 * dens, 5.0, 1.0, h3, t3);
			vec3 c0 = mix(star_warm.rgb, star_cool.rgb, step(0.55, t0));
			vec3 c1 = mix(star_warm.rgb, star_cool.rgb, step(0.45, t1));
			vec3 c2 = mix(star_warm.rgb, star_cool.rgb, step(0.62, t2));
			vec3 c3 = mix(star_warm.rgb, star_cool.rgb, step(0.70, t3));
			glow += c1 * h1 * 0.22 + c2 * h2 * 0.40 + c3 * h3 * 0.55;
			float hole = max(max(s0, s1), max(s2, s3));
			vec3 lit = s3 > 0.02 ? mix(c3, vec3(1.0), 0.35) : (s2 > 0.02 ? mix(c2, vec3(1.0), 0.35) : (s1 > 0.02 ? c1 : c0));
			col = mix(col, vec3(0.0), hole);
			glow += lit * hole * 1.05;
		}
	} else {
		// The cut wall glows with the colour of the hole it lines.
		int k = int(-hl.y - 1.0 + 0.5);
		float down = clamp(float(k) - hl.x, 0.0, 1.0);
		vec3 below = sheet_color[max(k - 1, 0)].rgb;
		col = mix(sheet_color[k].rgb, below, 0.35 + 0.55 * down);
		lamp = 1.0;
	}
	col *= 1.0 + tooth;
	float lit_k = mix(0.10, 1.0, dawn);
	float hs = hl.y >= -0.5 ? hl.y : -hl.y - 1.0;
	breathe *= mix(1.0, 0.86 + 0.24 * sin(length(p - chart_centre) * 0.55 - TIME * 1.1 + atan(p.y - chart_centre.y, p.x - chart_centre.x) * 3.0), swirl * smoothstep(5.0, 1.0, hs));
	ALBEDO = col * (1.0 - lamp) * 0.9;
	EMISSION = (col * lamp * breathe + glow) * lit_k;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((g1.g - 0.5) * 0.34, 0.0, (g1.b - 0.5) * 0.34, 0.0)).xyz);
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT) * 0.8 + 0.2, 0.0, 1.0);
	DIFFUSE_LIGHT += nl * mix(0.45, 1.0, ATTENUATION) * LIGHT_COLOR / PI;
}
