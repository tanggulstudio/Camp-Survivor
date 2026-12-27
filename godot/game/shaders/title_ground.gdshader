// title_ground — the clearing behind the title seen at a low angle: grass running to the horizon, worn earth round
// the fire, the fire's light flickering over it.
shader_type canvas_item;

uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 px = vec2(1280.0, 400.0);   // size of this quad
uniform vec2 fire = vec2(640.0, 200.0);  // the fire in the quad's pixels
uniform float k = 1.0;
uniform float flick = 1.0;

void fragment() {
	vec2 p = UV * px;
	float d = (p.y + 60.0 * k) / (fire.y + 60.0 * k);      // 1 at the fire, 0 at the horizon
	float z = 1.0 / max(d, 0.05);
	vec2 w = vec2((p.x - fire.x) / k * z, z * 420.0);
	float n = texture(noise, w / 520.0).r;
	float n2 = texture(noise, w / 150.0).g;
	vec3 g = texture(grass, w / 330.0).rgb * (0.75 + 0.5 * n);
	vec3 e = texture(dirt, w / 300.0).rgb;
	float r = length(vec2((p.x - fire.x) / k, (p.y - fire.y) / k * 2.3));
	g = mix(g, e, smoothstep(250.0, 150.0, r + (n2 - 0.5) * 90.0 + (n - 0.5) * 120.0) * 0.9);
	float l = exp(-r / 210.0) * 1.65 + exp(-r / 520.0) * 0.55;
	vec3 night = vec3(0.10, 0.15, 0.27) * (0.55 + 0.45 * smoothstep(0.0, 0.8, d));
	vec3 c = g * (night + vec3(1.0, 0.60, 0.28) * l * flick);
	c = mix(vec3(0.055, 0.085, 0.13), c, smoothstep(0.0, 0.35, d));
	COLOR = vec4(c, 1.0);
}
