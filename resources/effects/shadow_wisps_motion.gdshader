shader_type particles;
// Moves the puffs of scenes/effects/shadow_wisps.tscn: each one is left where the
// monster was, drifts a little, climbs slowly and thins away.
// The settings are on the root of that scene, not here.

/** Metres from the middle within which a puff is left. */
uniform float width = 0.35;
/** Metres from the floor to the highest puff. */
uniform float height = 1.5;
/** Width of a puff in metres when it is left. */
uniform float puff_size = 0.6;
/** How many times wider a puff is at the end of its life. */
uniform float growth = 2.2;
/** Metres per second a puff climbs. */
uniform float rise = 0.12;
/** Metres per second a puff drifts sideways at first. */
uniform float drift = 0.25;

float hash(uint n) {
	n = (n ^ 61u) ^ (n >> 16u);
	n *= 9u;
	n = n ^ (n >> 4u);
	n *= 0x27d4eb2du;
	n = n ^ (n >> 15u);
	return float(n & 0xffffu) / 65535.0;
}

void start() {
	uint seed = INDEX * 7u + NUMBER * 131u + RANDOM_SEED;
	float own = hash(seed);
	float angle = hash(seed + 17u) * TAU;
	float out_by = sqrt(hash(seed + 31u)) * width;
	vec3 at = vec3(cos(angle) * out_by, hash(seed + 53u) * height, sin(angle) * out_by);
	// Left in the level, not carried along.
	TRANSFORM = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0),
			vec4((EMISSION_TRANSFORM * vec4(at, 1.0)).xyz, 1.0));
	float way = hash(seed + 71u) * TAU;
	VELOCITY = vec3(cos(way) * drift, rise, sin(way) * drift) * mix(0.5, 1.0, own);
	// x: unused, y: age 0 to 1, z: turn of the picture, w: a number of its own.
	CUSTOM = vec4(0.0, 0.0, hash(seed + 97u) * TAU, own);
	COLOR = vec4(1.0, 1.0, 1.0, 0.0);
}

void process() {
	CUSTOM.y = min(CUSTOM.y + DELTA / LIFETIME, 1.0);
	float age = CUSTOM.y;
	CUSTOM.z += DELTA * (CUSTOM.w - 0.5) * 1.2;
	// The sideways drift dies down; the climb stays.
	VELOCITY.xz *= max(1.0 - DELTA * 1.5, 0.0);
	float size = puff_size * mix(0.7, 1.0, CUSTOM.w) * mix(1.0, growth, sqrt(age));
	TRANSFORM[0] = vec4(size, 0.0, 0.0, 0.0);
	TRANSFORM[1] = vec4(0.0, size, 0.0, 0.0);
	TRANSFORM[2] = vec4(0.0, 0.0, size, 0.0);
	// There at once, so it starts at the body, then a long thinning out.
	COLOR.a = smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.2, 1.0, age));
}
