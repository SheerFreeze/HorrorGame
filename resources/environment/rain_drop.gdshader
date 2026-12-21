shader_type spatial;
// One rain streak. Glows faintly on its own so rain shows at night, and catches
// the flashlight. Fades by distance so the near and far rain blend into each other.
render_mode blend_mix, cull_disabled, depth_draw_never, specular_disabled, shadows_disabled;

uniform vec4 drop_color : source_color = vec4(0.5, 0.57, 0.68, 0.28);
uniform float glow : hint_range(0.0, 2.0) = 1.0;
/** Fades in between x and y metres from the camera. */
uniform vec2 fade_in = vec2(0.4, 1.5);
/** Fades out between x and y metres from the camera. */
uniform vec2 fade_out = vec2(12.0, 21.0);

void fragment() {
	float distance_m = length(VERTEX);
	float streak = sin(UV.y * PI);
	ALBEDO = drop_color.rgb * 0.6;
	EMISSION = drop_color.rgb * 0.42 * glow;
	ALPHA = drop_color.a * streak * smoothstep(fade_in.x, fade_in.y, distance_m)
			* (1.0 - smoothstep(fade_out.x, fade_out.y, distance_m));
}

void light() {
	// Water scatters light every way, so the side it comes from does not matter.
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.32;
}
