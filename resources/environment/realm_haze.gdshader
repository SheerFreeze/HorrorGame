shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// A layer of smoke far below in the realm. It is what makes the drop read as miles deep.

/** Metres across one bank of smoke. */
uniform float bank_size = 2600.0;
uniform vec3 color : source_color = vec3(0.2, 0.07, 0.04);
uniform float thickness : hint_range(0.0, 1.0) = 0.55;
/** How much of the layer is smoke. */
uniform float cover : hint_range(0.0, 1.0) = 0.5;
uniform float drift = 0.002;


float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p))) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n = (n ^ (n >> 15u)) * 2654435761u;
	return float(n >> 8u) / 16777216.0;
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < 6; i++) {
		sum += value_noise(p) * size;
		p = p * 2.03 + vec2(17.0, 9.0);
		size *= 0.5;
	}
	return sum;
}

void fragment() {
	// Where this pixel's line of sight meets the sheet, worked out from the camera: across a sheet
	// this large, anything carried from its corners is metres off and shows as seams.
	vec2 screen = FRAGCOORD.xy / VIEWPORT_SIZE * 2.0 - 1.0;
	vec4 view_ray = INV_PROJECTION_MATRIX * vec4(screen, 1.0, 1.0);
	vec3 direction = normalize(mat3(INV_VIEW_MATRIX) * (view_ray.xyz / view_ray.w));
	float height = NODE_POSITION_WORLD.y - CAMERA_POSITION_WORLD.y;
	vec3 world_place = CAMERA_POSITION_WORLD + direction * (height / (abs(direction.y) > 0.00001 ? direction.y : 0.00001));
	vec2 p = world_place.xz / bank_size + vec2(TIME * drift, 0.0);
	float blur = clamp((fwidth(p.x) + fwidth(p.y)) * 1.5 - 0.3, 0.0, 1.0);
	float smoke = smoothstep(1.0 - cover - 0.2, 1.0 - cover + 0.25, fbm(p) + fbm(p * 3.1 + 5.0) * 0.35);
	ALBEDO = color;
	ALPHA = mix(smoke, cover * 0.8, blur) * thickness;
}
