shader_type canvas_item;
// How hurt the player is, at the edges of the view: a dark red haze, uneven like blood,
// with fine veins that reach further in the less they have left. It stays see-through.

/** 0 is whole, 1 is nearly dead. */
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
/** The moment of a hit. */
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 edge_colour : source_color = vec3(0.2, 0.008, 0.008);
uniform vec3 vein_colour : source_color = vec3(0.3, 0.012, 0.015);
uniform vec3 flash_colour : source_color = vec3(0.42, 0.01, 0.01);
/** How far from the middle it begins, whole and nearly dead. 1 is the middle of a side. */
uniform float begins_whole : hint_range(0.0, 1.5) = 1.05;
uniform float begins_dying : hint_range(0.0, 1.5) = 0.1;
/** How much of the view the haze takes away at the very edge. */
uniform float haze_cover : hint_range(0.0, 1.0) = 0.5;
/** The same for the veins, on top of the haze. */
uniform float vein_cover : hint_range(0.0, 1.0) = 0.45;
uniform float vein_size : hint_range(1.0, 20.0) = 5.0;

// Whole numbers in, so neighbouring squares agree exactly and no seams show.
uvec2 scramble(ivec2 cell) {
	uvec2 v = uvec2(cell + 4096) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> uvec2(16u);
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	return v ^ (v >> uvec2(16u));
}

float hash(vec2 cell) {
	return float(scramble(ivec2(cell)).x & 65535u) / 65535.0;
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), part.x), part.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 3.1) * 0.2;
}

// A net of fine lines: the borders between scattered points.
float net(vec2 p, float width) {
	vec2 cell = floor(p);
	vec2 part = fract(p);
	float nearest = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 side = vec2(float(x), float(y));
			vec2 point = vec2(scramble(ivec2(cell + side)) & uvec2(65535u)) / 65535.0;
			float far = length(side + point - part);
			if (far < nearest) {
				second = nearest;
				nearest = far;
			} else {
				second = min(second, far);
			}
		}
	}
	return 1.0 - smoothstep(0.0, width, second - nearest);
}

void fragment() {
	vec2 from_middle = abs(UV * 2.0 - 1.0);
	// Between a circle and the shape of the screen, so the sides darken as well as the corners.
	float away = pow(pow(from_middle.x, 2.6) + pow(from_middle.y, 2.6), 1.0 / 2.6);
	float level = max(hurt, flash * 0.75);
	float begins = mix(begins_whole, begins_dying, level);
	float shown = smoothstep(0.0, 0.15, level);
	float reach = smoothstep(begins, begins + 0.65, away) * shown;

	vec2 p = UV * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float blotch = cloud(p * 5.0);
	float haze = reach * mix(0.55, 1.25, smoothstep(0.25, 0.75, blotch)) * haze_cover;

	float veins = 0.0;
	// The clear middle costs nothing.
	if (reach > 0.0) {
		// Bent, so no line runs straight; thick ones, and thin ones between them.
		vec2 bent = p * vein_size + (vec2(cloud(p * 9.0), cloud(p * 9.0 + 19.0)) - 0.5) * 1.6;
		float thick = mix(0.03, 0.11, reach);
		float lines = max(net(bent, thick), 0.55 * net(bent * 2.7 + 5.0, thick));
		// They come and go along their length.
		lines *= smoothstep(0.25, 0.7, cloud(p * 7.0 + 31.0));
		veins = lines * smoothstep(0.0, 0.5, reach) * vein_cover;
	}

	float cover = 1.0 - (1.0 - clamp(haze, 0.0, 1.0)) * (1.0 - veins);
	vec3 colour = mix(edge_colour, vein_colour, veins / max(cover, 0.001));
	// Hides the steps in a slow, dark gradient.
	cover += (hash(FRAGCOORD.xy) - 0.5) / 128.0 * step(0.004, cover);
	COLOR = vec4(mix(colour, flash_colour, flash * 0.8), clamp(cover, 0.0, 1.0));
}
