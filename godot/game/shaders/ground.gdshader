// ground — the whole land in one picture: the region's painted ground, dirt roads, the cobbled town and worn clearings
// run into each other along ragged, hand-drawn looking edges instead of square tiles. Slow cloud shadows pass by day,
// lava and abyss cracks keep glowing at night.
shader_type canvas_item;

uniform sampler2D mask : filter_linear, repeat_disable;                       // r road · g town · b clearing · a rock rim, one texel a tile
uniform sampler2D land : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D land2 : source_color, filter_linear_mipmap, repeat_enable;   // the land before, while a chapter fades in
uniform sampler2D dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cobble : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float fade = 1.0;                  // 0 old land … 1 new land
uniform vec3 land_tint = vec3(1.0);
uniform vec3 land2_tint = vec3(1.0);
uniform vec3 dirt_tint = vec3(1.0);
uniform vec3 cobble_tint = vec3(1.0);
uniform float glow = 0.0;                  // 1 lava, 2 abyss
uniform vec3 night = vec3(1.0);            // what the darkness multiplies by, undone where the ground glows
uniform float clouds = 1.0;
uniform float wet = 0.0;

varying vec2 wp;

void vertex() {
	wp = VERTEX;
}

vec3 lay(sampler2D t, vec2 p, float big) {
	// two scales of the same picture mixed by a slow noise: no visible repeats
	vec3 a = texture(t, p / 300.0).rgb;
	vec3 b = texture(t, vec2(p.y, -p.x) / 421.0 + 0.37).rgb;
	return mix(a, b, smoothstep(0.42, 0.58, big));
}

void fragment() {
	vec4 lo = texture(noise, wp / 1450.0);
	vec4 mi = texture(noise, wp / 330.0);
	vec4 hi = texture(noise, wp / 118.0);
	// wobble the borders
	vec2 q = (wp + (vec2(mi.g, mi.r) - 0.5) * 26.0 + (vec2(hi.r, hi.g) - 0.5) * 9.0) / 32.0 / 400.0;
	vec4 m = texture(mask, q);
	vec3 g = lay(land, wp, lo.a) * land_tint;
	if (fade < 0.999) {
		g = mix(lay(land2, wp, lo.a) * land2_tint, g, smoothstep(0.0, 0.25, fade * 1.25 - mi.r));
	}
	g *= 0.86 + 0.28 * lo.r + 0.08 * (mi.g - 0.5);
	vec4 d = texture(dirt, wp / 270.0);
	vec4 c = texture(cobble, wp / 226.0);
	vec3 dc = d.rgb * dirt_tint * (0.90 + 0.22 * lo.g);
	vec3 cc = c.rgb * cobble_tint * (0.88 + 0.24 * lo.g);
	// blades of grass lean over the edge of the road
	float blade = texture(noise, wp / 74.0).b;
	float rd = m.r + (d.a - 0.5) * 0.35 - blade * 0.30;
	float wr = smoothstep(0.42, 0.56, rd);
	float cl = m.b + (mi.r - 0.5) * 0.7 - blade * 0.25;
	float wc = smoothstep(0.42, 0.68, cl) * 0.80;
	float tw = m.g + (c.a - 0.45) * 0.45;
	float wt = smoothstep(0.42, 0.52, tw);
	vec3 o = g;
	// a darker lip where the earth is cut in
	o *= 1.0 - 0.34 * smoothstep(0.18, 0.46, rd) * (1.0 - wr);
	o = mix(o, dc, wc * (1.0 - wr));
	o = mix(o, dc * (1.0 - 0.22 * (1.0 - smoothstep(0.5, 0.85, rd))), wr);
	o *= 1.0 - 0.30 * smoothstep(0.15, 0.45, tw) * (1.0 - wt);
	o = mix(o, cc, wt);
	// wheel ruts along the middle of the road
	float bare = max(wr * (1.0 - wt), wt);
	if (wet > 0.0) {
		o = mix(o, o * vec3(0.72, 0.82, 0.86) + 0.05, wet * smoothstep(0.55, 0.75, mi.a) * (1.0 - bare));
	}
	float cs = texture(noise, wp / 2600.0 + vec2(TIME * 0.0050, TIME * 0.0022)).r * 0.65 + texture(noise, wp / 1100.0 + vec2(TIME * 0.0090, TIME * 0.0030)).g * 0.35;
	o *= 1.0 - 0.26 * clouds * smoothstep(0.50, 0.64, cs);
	if (glow > 0.5) {
		float hot = glow < 1.5 ? smoothstep(0.22, 0.62, g.r - g.b) : smoothstep(0.10, 0.34, min(g.b, g.r + 0.18) - g.g);
		hot *= (1.0 - wr) * (1.0 - wt) * (1.0 - wc);
		float pu = 0.75 + 0.25 * sin(TIME * 1.3 + lo.r * 18.0);
		o = mix(o, o / max(night, vec3(0.10)) * 0.62, hot * pu * 0.9) + o * hot * 0.35 * pu;
	}
	o *= mix(1.0, 0.16, smoothstep(0.25, 0.9, m.a));
	COLOR = vec4(o, 1.0);
}
