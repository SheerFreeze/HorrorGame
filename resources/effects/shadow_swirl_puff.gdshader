shader_type spatial;
// Draws one puff of scenes/effects/shadow_swirl.tscn: a soft, torn patch of dark
// smoke that always faces the camera. It gives off no light of its own: it only
// shows where light falls on it, and hides what is behind it.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

/** Colour of the smoke where light falls on it. Keep it very dark. */
uniform vec3 smoke_color : source_color = vec3(0.006, 0.006, 0.008);
/** 0 gone, 1 as thick as it gets. */
uniform float strength : hint_range(0.0, 1.0) = 1.0;
/** Metres over which a puff thins out where it meets a wall, the floor or a body. */
uniform float soft_edge : hint_range(0.01, 1.0) = 0.25;
/** Metres from the camera within which a puff thins out, so it never fills the screen. */
uniform float near_fade : hint_range(0.05, 3.0) = 0.7;
uniform sampler2D smoke_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

varying float own;
varying float turn;

void vertex() {
	turn = INSTANCE_CUSTOM.z;
	own = INSTANCE_CUSTOM.w;
	float size = length(MODEL_MATRIX[0].xyz);
	mat4 facing = mat4(normalize(INV_VIEW_MATRIX[0]) * size, normalize(INV_VIEW_MATRIX[1]) * size,
			normalize(INV_VIEW_MATRIX[2]) * size, MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

// The noise picture read back and forth, so it never shows a seam where it starts again.
vec2 mirrored(vec2 at) {
	return abs(fract(at * 0.5) * 2.0 - 1.0);
}

void fragment() {
	vec2 centred = UV - 0.5;
	float s = sin(turn);
	float c = cos(turn);
	vec2 turned = vec2(centred.x * c - centred.y * s, centred.x * s + centred.y * c);
	// Two layers of the same noise sliding over each other tear the edge and keep it moving.
	float n = texture(smoke_noise, mirrored(turned * 0.65 + vec2(own * 7.3, TIME * 0.015))).r;
	n = mix(n, texture(smoke_noise, mirrored(turned * 1.35 - vec2(TIME * 0.025, own * 3.1))).r, 0.4);
	float round = 1.0 - smoothstep(0.12, 0.5, length(centred) + (n - 0.5) * 0.28);
	// Nothing reaches the sides of the square it is drawn on, however the noise falls.
	round *= 1.0 - smoothstep(0.34, 0.49, length(centred));
	float alpha = round * smoothstep(0.34, 0.66, n + (round - 0.5) * 0.25) * COLOR.a * strength;
	// Thin out against what is behind and close to the camera.
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	alpha *= clamp(gap / soft_edge, 0.0, 1.0);
	alpha *= smoothstep(0.1, near_fade, -VERTEX.z);
	ALBEDO = smoke_color;
	ROUGHNESS = 1.0;
	ALPHA = alpha;
}
