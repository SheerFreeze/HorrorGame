shader_type spatial;
// The light inside the clouds of scenes/effects/lightning.tscn: one big soft patch
// that faces the camera and only adds light.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec3 glow_color : source_color = vec3(0.6, 0.68, 0.9);
/** How bright it is now: 0 gone. Set by the scene as the flash flickers. */
uniform float strength = 0.0;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 world = origin + INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float away = length(UV - 0.5) * 2.0;
	float soft = pow(max(1.0 - away, 0.0), 2.0);
	ALBEDO = glow_color * soft * strength;
}
