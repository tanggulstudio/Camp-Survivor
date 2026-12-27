// puppet — moves the parts of one painted picture: legs step, arms and weapons swing round the shoulder, the head
// tilts, hair and cloth trail, and turning folds the body round its upright axis as if it had depth.
// The corners carry their weights: CUSTOM0 = leg A, leg B, weapon arm, other arm · CUSTOM1 = head, cloth, depth, reach.
// Every character has its own small material. The tint comes in as the item's own modulate; pure black = draw as a shadow.
shader_type canvas_item;

uniform vec2 sh0;            // shoulders, neck, hip: pixels from the point between the feet
uniform vec2 sh1;
uniform vec2 neck;
uniform vec2 hip;
uniform float unit = 17.0;   // about a sixth of the body height
uniform float kind = 0.0;    // 1 wings that flap · 2 beating insect wings · 3 a lid
uniform float cloth = 1.0;   // how strongly the loose parts wave (flames: more)

uniform vec4 a = vec4(0.0, 0.0, 1.0, 0.0);               // step phase, walking 0–1, facing −1…1, lean
uniform vec4 b = vec4(0.0);                              // weapon arm, other arm, head, body twist (radians)
uniform vec4 c = vec4(0.0);                              // white flash, dissolve 0–1, wind, seed
uniform vec4 rim = vec4(0.0);                            // edge light colour, strength
uniform vec2 d = vec2(0.0, -1.0);                        // edge light direction

varying vec4 tint;
varying float gy;

vec2 turn(vec2 p, vec2 o, float r) {
	float s = sin(r);
	float k = cos(r);
	p -= o;
	return vec2(p.x * k - p.y * s, p.x * s + p.y * k) + o;
}

void vertex() {
	tint = COLOR;
	vec2 p = VERTEX;
	vec4 w = CUSTOM0;
	vec4 q = CUSTOM1;
	float t = TIME + c.w * 11.0;
	float mv = a.y;
	float layer = 0.0;
	if (kind < 0.5 || kind > 1.5) {
		layer = max(w.z, w.w);
		float r = w.z * b.x + w.w * b.y;
		if (kind > 1.5 && kind < 2.5) {
			r = (w.z - w.w) * sin(t * 46.0) * 0.45;
		}
		// the far end trails a little behind the hand: blades whip instead of turning like a clock hand
		p = turn(p, w.w > w.z ? sh1 : sh0, r * (1.0 - 0.10 * q.w * step(0.6, abs(r))));
	} else {
		float f = w.z + w.w;
		p.y -= b.x * pow(f, 1.4) * unit * 2.1;
		p.x += (w.z - w.w) * abs(b.x) * unit * 0.5;
	}
	float up = clamp(p.y / min(hip.y, -1.0), 0.0, 1.0);                                       // 0 ground → 1 hip
	float chest = layer > 0.5 ? 1.0 : clamp((hip.y - p.y) / max(hip.y - neck.y, 1.0), 0.0, 1.0);   // 0 hip → 1 neck
	if (layer > 0.5) up = 1.0;
	// legs: each foot goes forward through the air and back along the ground
	float s1 = sin(a.x);
	float k1 = cos(a.x);
	if (kind < 0.5) {
		p += mv * w.x * vec2(-k1 * unit * 0.72, -max(0.0, s1) * unit * 0.62);
		p += mv * w.y * vec2(k1 * unit * 0.72, -max(0.0, -s1) * unit * 0.62);
	}
	// the body rises over the standing leg; at rest it breathes
	p.y -= mv * abs(s1) * unit * 0.26 * up;
	float br = (1.0 - mv) * sin(t * 2.3);
	p.y -= br * unit * 0.055 * chest;
	p.x += (p.x - hip.x) * br * 0.012 * chest;
	// lean from the hip, head round the neck (a beat behind the body)
	p = turn(p, hip, a.w * chest);
	float hd = b.z + mv * sin(a.x * 2.0 - 0.9) * 0.05 + (1.0 - mv) * sin(t * 1.15 - 0.6) * 0.022;
	p = turn(p, neck, hd * q.x * (1.0 - layer));
	// hair, capes, tails, flames
	float wv = sin(t * 2.2 + p.y * 0.035 + p.x * 0.02) * (0.10 + 0.10 * abs(c.z)) * cloth;
	p.x += q.y * unit * (wv + c.z * 0.75);
	p.y += q.y * unit * (sin(t * 3.1 + p.x * 0.05) * 0.05 * cloth - abs(c.z) * 0.30);
	// depth: twist first, then the turn from one side to the other
	float z = (q.z - 0.5) * 2.0 * unit * 0.95;
	float ct = cos(b.w);
	float st = sin(b.w);
	float x1 = p.x * ct + z * st;
	float z1 = z * ct - p.x * st;
	p.x = x1 * a.z + z1 * sqrt(max(0.0, 1.0 - a.z * a.z)) * 0.9;
	VERTEX = p;
	gy = VERTEX.y / unit;
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 o = texture(TEXTURE, UV);
	float glow = 0.0;
	if (c.y > 0.001) {
		float n = vn(UV / TEXTURE_PIXEL_SIZE / 16.0) * 0.7 + vn(UV / TEXTURE_PIXEL_SIZE / 6.0) * 0.3;
		float e = n - c.y * 1.08 + 0.04;
		o.a *= smoothstep(0.0, 0.03, e);
		glow = (1.0 - smoothstep(0.0, 0.14, e)) * step(0.02, c.y);
	}
	if (tint.r + tint.g + tint.b < 0.001) {
		COLOR = vec4(0.02, 0.03, 0.08, o.a * tint.a);
	} else {
		// feet sit in their own contact shade
		o.rgb *= mix(0.72, 1.0, smoothstep(-0.05, -1.5, gy));
		if (rim.a > 0.01) {
			vec2 dir = vec2(d.x * (a.z < 0.0 ? -1.0 : 1.0), d.y) * TEXTURE_PIXEL_SIZE;
			float e = o.a - min(texture(TEXTURE, UV + dir * 3.5).a, texture(TEXTURE, UV + dir * 6.0).a + 0.35);
			o.rgb += rim.rgb * rim.a * clamp(e, 0.0, 1.0);
		}
		o.rgb *= tint.rgb;
		o.rgb = mix(o.rgb, vec3(1.0, 0.98, 0.93), c.x);
		o.rgb = mix(o.rgb, vec3(1.0, 0.62, 0.22) * 1.6, glow);
		COLOR = vec4(o.rgb, o.a * tint.a);
	}
}
