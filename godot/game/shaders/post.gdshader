// Post-processing like the web's fx.js: bloom (glow on fire, spells and lightning), colour grading (a warmer
// day, a cooler night) and a soft vignette. fx.js takes the bright parts (smoothstep from th to th + 0.25 of the
// brightest channel, th = 0.74 − 0.06·night), blurs them at quarter size and adds them back × 0.5 (× 1.3 at
// night). Here the blur comes from the screen texture's mipmaps, sampled in a ring.
shader_type canvas_item;

uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform float nt = 0.0;     // 0 day … 1 night
uniform float bs = 0.5;     // bloom strength

vec3 bright(vec2 uv, float lod, float th) {
	vec3 c = textureLod(scr, uv, lod).rgb;
	float l = max(max(c.r, c.g), c.b);
	return c * smoothstep(th, th + 0.25, l);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = textureLod(scr, uv, 0.0).rgb;
	float th = 0.74 - 0.06 * nt;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 bl = bright(uv, 2.0, th) * 0.227;
	for (int k = 0; k < 8; k++) {
		float a = float(k) * 0.785398;
		vec2 d = vec2(cos(a), sin(a));
		bl += bright(uv + d * px * 6.0, 2.0, th) * 0.06;
		bl += bright(uv + d * px * 14.0, 3.0, th) * 0.0366;
	}
	vec3 day = pow(c, vec3(0.96)) * vec3(1.03, 1.01, 0.97);
	vec3 ni = c * vec3(0.9, 0.96, 1.1);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	ni = mix(vec3(l), ni, 0.86);
	vec3 g = mix(day, ni, nt);
	g = (g - 0.5) * 1.06 + 0.5;
	g += bl * bs * (1.0 + nt * 0.3);
	vec2 q = uv - 0.5;
	q.x *= px.y / px.x;
	float vg = smoothstep(0.95, 0.32, length(q));
	g *= mix(1.0, vg, 0.55 + nt * 0.25);
	COLOR = vec4(clamp(g, 0.0, 1.0), 1.0);
}
