// Toon (cel) shading for the 3D test: two light bands, a soft rim, a white hit flash.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform bool use_tex = false;
uniform vec2 uv_scale = vec2(1.0);
uniform vec4 shade : source_color = vec4(0.52, 0.56, 0.72, 1.0);
uniform float rim = 0.22;
uniform float flash = 0.0;

void fragment() {
	vec4 c = albedo;
	if (use_tex) {
		c *= texture(tex, UV * uv_scale);
	}
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = mix(c.rgb, vec3(1.0), flash);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float n = dot(NORMAL, LIGHT);
	float lit = step(0.05, n) * step(0.5, ATTENUATION);
	vec3 band = mix(shade.rgb, vec3(1.0), lit);
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI * 0.62;
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += step(0.5, r) * rim * lit * LIGHT_COLOR / PI;
}
