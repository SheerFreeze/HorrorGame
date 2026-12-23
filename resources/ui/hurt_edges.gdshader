shader_type canvas_item;
// How hurt the player is, at the edges of the view: dark, with a deep red in it.
// The middle always stays clear.

/** 0 is whole, 1 is nearly dead. */
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
/** The moment of a hit. */
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 edge_colour : source_color = vec3(0.15, 0.006, 0.006);
uniform vec3 flash_colour : source_color = vec3(0.42, 0.01, 0.01);
/** How far from the middle it begins, whole and nearly dead. 1 is the middle of a side. */
uniform float begins_whole : hint_range(0.0, 1.5) = 1.05;
uniform float begins_dying : hint_range(0.0, 1.5) = 0.1;
uniform float darkest : hint_range(0.0, 1.0) = 0.96;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void fragment() {
	vec2 from_middle = abs(UV * 2.0 - 1.0);
	// Between a circle and the shape of the screen, so the sides darken as well as the corners.
	float away = pow(pow(from_middle.x, 2.6) + pow(from_middle.y, 2.6), 1.0 / 2.6);
	// Not a clean oval.
	away += (noise(UV * vec2(7.0, 4.0)) - 0.5) * 0.1 * hurt;
	float level = max(hurt, flash * 0.75);
	float begins = mix(begins_whole, begins_dying, level);
	float cover = smoothstep(begins, begins + 0.65, away) * smoothstep(0.0, 0.15, level) * darkest;
	// Hides the steps in a slow, dark gradient.
	cover += (hash(FRAGCOORD.xy) - 0.5) / 128.0 * step(0.004, cover);
	COLOR = vec4(mix(edge_colour, flash_colour, flash), clamp(cover, 0.0, 1.0));
}
