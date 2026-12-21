shader_type spatial;
render_mode unshaded;
// The figure: only an outline. It takes no light, so it stays black in the flashlight
// beam. Its edge is a very dark grey, just enough to be made out in a dark room; it is
// no light and shines on nothing. `solid` 0 is gone, 1 is fully there.

instance uniform float solid : hint_range(0.0, 1.0) = 1.0;
uniform vec3 body_color : source_color = vec3(0.02, 0.022, 0.028);
uniform vec3 edge_color : source_color = vec3(0.1, 0.11, 0.13);
uniform float edge_width : hint_range(0.5, 8.0) = 2.0;

varying vec3 shape_position;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	shape_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (solid < 1.0 && hash(floor(shape_position * 60.0)) >= solid) {
		discard;
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), edge_width);
	ALBEDO = mix(body_color, edge_color, edge);
}
