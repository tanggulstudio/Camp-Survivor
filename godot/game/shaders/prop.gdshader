// prop — a standing picture on the Stage (trees, rocks, buildings, the fire, grass): a unit square, feet at y = 0, stretched
// to its size by the item's transform. Trees bend in the wind from the root up; small plants also lean away from the hero.
// Whatever differs from one prop to the next is read from its transform and modulate (alpha = fade, black = draw as a
// shadow), so all of them share a handful of materials.
shader_type canvas_item;

uniform float sway = 0.0;
uniform float plant = 0.0;                                // 1 = grass and flowers
uniform vec2 hero = vec2(-9999.0);
uniform vec2 fire = vec2(0.0);
uniform vec2 lamp = vec2(0.0, 240.0);                     // how dark it is × fire burning, reach of the fire
uniform float dark = 0.0;

varying float ht;
varying float seed;
varying vec4 tint;
varying vec4 rim;
varying vec2 rdir;

void vertex() {
	tint = COLOR;
	ht = -VERTEX.y;
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float w = MODEL_MATRIX[0][0];                         // negative when mirrored
	float h = length(MODEL_MATRIX[1].xy);
	bool shadow = tint.r + tint.g + tint.b < 0.001;
	seed = fract(abs(at.x * 0.013 + (at.y + (shadow ? 2.0 : 0.0)) * 0.029));
	float g = sin(TIME * 0.9 + seed * 6.0) * 0.6 + sin(TIME * 2.3 + seed * 17.0) * 0.4;
	vec2 m = vec2(g * sway * ht * ht * h * 0.035, 0.0);
	if (plant > 0.5) {
		vec2 d = at - hero;
		float n = 1.0 - smoothstep(6.0, 30.0, length(d * vec2(1.0, 1.7)));
		m.x += g * ht * ht * h * 0.10 + sign(d.x + 0.01) * n * ht * h * 0.75;
		m.y += n * ht * h * 0.30;
	}
	VERTEX += m / vec2(w, h);
	// the edge that faces the fire at night, or the sun / the moon
	vec2 to = fire - at;
	float near = clamp(1.0 - length(to) / lamp.y, 0.0, 1.0) * step(0.15, lamp.x);
	float k = smoothstep(0.08, 0.16, near);
	rim = mix(mix(vec4(1.0, 0.96, 0.86, 0.12), vec4(0.55, 0.72, 1.0, 0.5), dark), vec4(1.0, 0.55, 0.2, 1.3 * near * lamp.x), k);
	rdir = mix(vec2(-0.5, -0.86), normalize(to + vec2(0.001, h * 0.35)), k) * vec2(sign(w), 1.0);
	rim.a *= 1.0 - plant;
}

void fragment() {
	vec2 uv = UV;
	// leaves shiver a little, more toward the top
	uv += sway * ht * vec2(sin(TIME * 3.1 + UV.y * 23.0 + seed * 9.0), cos(TIME * 2.7 + UV.x * 19.0)) * 0.0045;
	vec4 o = texture(TEXTURE, uv);
	if (tint.r + tint.g + tint.b < 0.001) {
		COLOR = vec4(0.02, 0.03, 0.08, o.a * tint.a);
	} else {
		o.rgb *= mix(0.74, 1.0, smoothstep(0.0, 0.16, ht));
		if (rim.a > 0.01) {
			vec2 q = rdir * TEXTURE_PIXEL_SIZE;
			o.rgb += rim.rgb * rim.a * clamp(o.a - texture(TEXTURE, uv + q * 4.0).a, 0.0, 1.0);
		}
		COLOR = vec4(o.rgb * tint.rgb, o.a * tint.a);
	}
}
