shader_type spatial;
// The light inside the clouds of scenes/effects/lightning.tscn: one big soft patch
// that faces the camera and only adds light.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec3 glow_color : source_color = vec3(0.6, 0.68, 0.9);
/** How bright it is now: 0 gone. Set by the scene as the flash flickers. */
uniform float strength = 0.0;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	// Turned to face the place the camera is at, not to lie flat to the screen: flat to the
	// screen, a sheet this big cuts through the room when the player looks down.
	vec3 toward = normalize(CAMERA_POSITION_WORLD - origin);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), toward) + vec3(0.0001, 0.0, 0.0));
	vec3 up = cross(toward, right);
	vec3 world = origin + right * VERTEX.x + up * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float away = length(UV - 0.5) * 2.0;
	float soft = pow(max(1.0 - away, 0.0), 2.0);
	ALBEDO = glow_color * soft * strength;
}
