shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// A layer of smoke far below in the realm, in separate banks with clear gaps between them.
// Looking down through the gaps at the lava is what makes the drop read as miles deep.

/** Metres across one bank of smoke. */
uniform float bank_size = 2600.0;
/** The thick middle of a bank. */
uniform vec3 color : source_color = vec3(0.1, 0.045, 0.035);
/** The thin edge of a bank, lit by the lava under it. */
uniform vec3 edge_color : source_color = vec3(0.75, 0.25, 0.08);
uniform float thickness : hint_range(0.0, 1.0) = 0.8;
/** How much of the layer is smoke. */
uniform float cover : hint_range(0.0, 1.0) = 0.45;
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
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += value_noise(p) * size;
		p = mat2(vec2(1.62, 1.22), vec2(-1.22, 1.62)) * p + vec2(17.0, 9.0);
		size *= 0.5;
	}
	return sum;
}

void fragment() {
	vec2 screen = FRAGCOORD.xy / VIEWPORT_SIZE * 2.0 - 1.0;
	vec4 view_ray = INV_PROJECTION_MATRIX * vec4(screen, 1.0, 1.0);
	vec3 direction = normalize(mat3(INV_VIEW_MATRIX) * (view_ray.xyz / view_ray.w));
	float height = NODE_POSITION_WORLD.y - CAMERA_POSITION_WORLD.y;
	vec2 place = (CAMERA_POSITION_WORLD + direction * (height / (abs(direction.y) > 0.00001 ? direction.y : 0.00001))).xz;
	vec2 p = place / bank_size + vec2(TIME * drift, 0.0);
	float melt = clamp((fwidth(p.x) + fwidth(p.y)) * 1.5 - 0.3, 0.0, 1.0);
	// Big shapes decide where a bank is; small ones puff up its edge.
	float shape = fbm(p * 0.5) * 0.75 + fbm(p * 2.3 + 5.0) * 0.25;
	float smoke = smoothstep(0.5 - cover * 0.28, 0.5 - cover * 0.28 + 0.07, shape);
	float deep = smoothstep(0.5 - cover * 0.28 + 0.02, 0.5 - cover * 0.28 + 0.16, shape);
	ALBEDO = mix(mix(edge_color, color, deep), mix(edge_color, color, 0.7), melt);
	ALPHA = mix(smoke, cover * 0.75, melt) * thickness;
}
