shader_type fog;
// Low mist that hugs the ground, breaks into patches and drifts slowly.
// Used by the FogVolume nodes under Night/Mist.

uniform float density : hint_range(0.0, 0.5, 0.001) = 0.04;
uniform vec3 mist_color : source_color = vec3(0.85, 0.89, 0.95);
/** How quickly the mist thins with height: higher hugs the ground more. */
uniform float height_falloff : hint_range(0.0, 3.0) = 0.4;
/** Metres over which the volume fades in from its sides. */
uniform float edge_fade : hint_range(1.0, 100.0) = 35.0;
/** Mist left between the patches (0 = clear gaps, 1 = even mist). */
uniform float thinnest : hint_range(0.0, 1.0) = 0.12;
uniform sampler3D mist_noise : filter_linear_mipmap, repeat_enable;
/** Size of the noise pattern in metres. */
uniform float pattern_size : hint_range(10.0, 400.0) = 130.0;
/** Drift in metres per second. */
uniform vec3 drift = vec3(0.35, 0.0, 0.6);

void fog() {
	vec2 to_side = min(UVW.xz, 1.0 - UVW.xz) * SIZE.xz;
	float edge = smoothstep(0.0, edge_fade, min(to_side.x, to_side.y));
	float height = exp2(-max(WORLD_POSITION.y, 0.0) * height_falloff);
	vec3 p = (WORLD_POSITION - drift * TIME) / pattern_size;
	float n = texture(mist_noise, vec3(p.x, p.y * 2.0, p.z)).r;
	float patches = mix(thinnest, 1.0, smoothstep(0.35, 0.7, n));
	DENSITY = density * height * edge * patches;
	ALBEDO = mist_color;
}
