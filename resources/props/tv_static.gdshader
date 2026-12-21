shader_type spatial;
// TV screen: dark glass when off, snow with a slow rolling band when on.

/** 0 is off, 1 is normal. Set by television.gd. */
uniform float strength : hint_range(0.0, 10.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.72, 0.84, 1.0);
/** Specks across and down. */
uniform vec2 specks = vec2(240.0, 135.0);
/** New snow this many times a second. */
uniform float changes_per_second : hint_range(1.0, 60.0) = 24.0;
/** Seconds for the bright band to roll down the screen. */
uniform float band_time : hint_range(0.5, 20.0) = 5.0;
/** 1 is almost no snow. Set by television.gd. */
uniform float calm : hint_range(0.0, 1.0) = 0.0;
/** A picture in place of the snow, where picture_amount is 1. */
uniform sampler2D picture : source_color, hint_default_black, filter_linear, repeat_disable;
uniform float picture_amount : hint_range(0.0, 1.0) = 0.0;

float random(vec2 at, float seed) {
	vec3 p = fract(vec3(at.xyx) * vec3(0.1031, 0.1030, 0.0973) + seed * 0.137);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float frame = mod(floor(TIME * changes_per_second), 997.0);
	vec2 cell = floor(UV * specks);
	float snow = random(cell, frame);
	snow *= snow;
	// Some lines tear sideways into streaks.
	float torn = step(0.965, random(vec2(cell.y, 3.0), frame));
	snow = mix(snow, random(vec2(floor(cell.x / 14.0), cell.y), frame), torn);
	float band = fract(UV.y - TIME / band_time);
	snow *= 0.7 + 0.6 * smoothstep(0.75, 1.0, band);
	snow *= 0.85 + 0.15 * sin(UV.y * specks.y * PI);
	vec2 edge = UV * (1.0 - UV);
	snow *= smoothstep(0.0, 0.05, edge.x * edge.y * 4.0);
	ALBEDO = vec3(0.012);
	ROUGHNESS = 0.15;
	snow *= 1.0 - 0.85 * calm;
	vec3 shown = texture(picture, UV).rgb * (0.88 + 0.12 * sin(UV.y * specks.y * PI)) + snow * 0.25;
	EMISSION = mix(tint * snow, shown, picture_amount) * strength;
}
