shader_type particles;
// Moves the puffs of scenes/effects/shadow_swirl.tscn: each one circles the
// middle (the Y axis of the effect), climbs slowly and breathes in and out.
// The settings are on the root of that scene, not here.

/** Metres from the middle to the puffs. */
uniform float radius = 0.7;
/** Metres from the lowest puff to the highest. */
uniform float height = 1.6;
/** Turns per second around the middle. */
uniform float swirl_speed = 0.25;
/** How far a puff climbs in its life, as a part of the height. */
uniform float rise = 0.35;
/** Width of a puff in metres. */
uniform float puff_size = 0.9;
/** 1 gathered; larger while it gathers or comes apart. */
uniform float spread = 1.0;

float hash(uint n) {
	n = (n ^ 61u) ^ (n >> 16u);
	n *= 9u;
	n = n ^ (n >> 4u);
	n *= 0x27d4eb2du;
	n = n ^ (n >> 15u);
	return float(n & 0xffffu) / 65535.0;
}

void start() {
	// x: angle, y: age 0 to 1, z: turn of the picture, w: a number of its own.
	float own = hash(INDEX * 7u + NUMBER * 131u + RANDOM_SEED);
	CUSTOM = vec4(own * TAU, 0.0, hash(INDEX + 977u) * TAU, own);
	COLOR = vec4(1.0, 1.0, 1.0, 0.0);
}

void process() {
	float a = hash(INDEX * 3u + 11u);
	float b = hash(INDEX * 5u + 23u);
	float c = CUSTOM.w;
	CUSTOM.y = min(CUSTOM.y + DELTA / LIFETIME, 1.0);
	float age = CUSTOM.y;
	// Inner puffs go round faster than outer ones, so it never turns as one piece.
	float ring = mix(0.35, 1.0, a);
	CUSTOM.x += DELTA * TAU * swirl_speed * mix(1.6, 0.7, a);
	CUSTOM.z += DELTA * (b - 0.5) * 0.8;
	float breathe = 1.0 + 0.22 * sin(age * TAU + c * TAU);
	float r = radius * ring * breathe * spread;
	float y = height * (fract(c + b) * (1.0 - rise) + rise * age) * mix(1.0, 1.25, spread - 1.0);
	float size = puff_size * mix(0.55, 1.0, b) * mix(0.7, 1.25, age) * mix(1.0, 1.4, clamp(spread - 1.0, 0.0, 1.0));
	TRANSFORM = mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0),
			vec4(cos(CUSTOM.x) * r, y, sin(CUSTOM.x) * r, 1.0));
	VELOCITY = vec3(0.0);
	// Thin at birth and at the end, so no puff ever pops in or out.
	COLOR.a = smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(0.65, 1.0, age));
}
