shader_type spatial;
// Placeholder skin for the entity: nearly black, wet at the edges, its surface
// always crawling. `solid` 0 is gone, 1 is fully there.

instance uniform float solid : hint_range(0.0, 1.0) = 1.0;
uniform vec3 dark_color : source_color = vec3(0.012, 0.01, 0.012);
uniform vec3 edge_color : source_color = vec3(0.09, 0.07, 0.065);
uniform float crawl_height = 0.14;
uniform float crawl_speed = 1.6;

varying vec3 shape_position;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(cell), hash(cell + vec3(1, 0, 0)), f.x),
			mix(hash(cell + vec3(0, 1, 0)), hash(cell + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(cell + vec3(0, 0, 1)), hash(cell + vec3(1, 0, 1)), f.x),
			mix(hash(cell + vec3(0, 1, 1)), hash(cell + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	shape_position = VERTEX;
	float lump = noise(VERTEX * 3.5 + vec3(0.0, -TIME * crawl_speed, NODE_POSITION_WORLD.x));
	VERTEX += NORMAL * (lump - 0.35) * crawl_height;
}

void fragment() {
	if (noise(shape_position * 9.0 + vec3(0.0, TIME * 0.6, 0.0)) > solid * 1.02) {
		discard;
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = mix(dark_color, edge_color, edge);
	ROUGHNESS = 0.45;
	SPECULAR = 0.35;
}
