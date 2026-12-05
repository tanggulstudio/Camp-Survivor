// Inverted-hull outline for the 3D test: the mesh grown along its normals, front faces culled, flat dark colour.
shader_type spatial;
render_mode unshaded, cull_front;

uniform float width = 0.03;
uniform vec4 color : source_color = vec4(0.07, 0.06, 0.05, 1.0);

void vertex() {
	VERTEX += normalize(NORMAL) * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
