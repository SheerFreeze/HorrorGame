shader_type spatial;
// Draws the bolt of scenes/effects/lightning.tscn on one tall sheet that turns to
// face the camera: a jagged main stroke that ends at the bottom middle of the sheet
// (where it hits the ground) and a few thinner branches. A new Shape gives a new bolt.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec3 bolt_color : source_color = vec3(0.78, 0.84, 1.0);
/** How bright it is now: 0 gone. Set by the scene as the flash flickers. */
uniform float strength = 0.0;
/** Any number: each gives another bolt. */
uniform float shape = 0.0;
/** How far it wanders sideways, as a part of the sheet's width. */
uniform float wander : hint_range(0.0, 0.5) = 0.22;
/** Thickness of the stroke, as a part of the sheet's width. */
uniform float thickness : hint_range(0.0005, 0.05) = 0.006;
/** How much soft light lies around the stroke. */
uniform float halo : hint_range(0.0, 2.0) = 0.35;
/** Width of the sheet divided by its height. Set by the scene. */
uniform float sheet_shape = 0.4;

float hash(float n) {
	return fract(sin(n * 127.1 + shape * 311.7) * 43758.5453);
}

// Straight pieces between random points: jagged, not wavy.
float jag(float at) {
	float whole = floor(at);
	return mix(hash(whole), hash(whole + 1.0), fract(at)) - 0.5;
}

float path(float y, float seed) {
	return jag(y * 5.0 + seed) + jag(y * 17.0 + seed * 3.0) * 0.4 + jag(y * 53.0 + seed * 7.0) * 0.12;
}

float stroke(float gap, float wide) {
	return smoothstep(wide, wide * 0.3, gap) + halo * wide / (gap + wide) * 0.5;
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_camera = CAMERA_POSITION_WORLD - origin;
	to_camera.y = 0.0;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_camera + vec3(0.0, 0.0, 0.0001)));
	vec3 world = origin + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// 0 at the cloud, 1 at the ground.
	float y = UV.y;
	float x = UV.x - 0.5;
	// The main stroke: it wanders, and comes back to the middle at the ground.
	float middle = (path(y, 1.0) - path(1.0, 1.0)) * wander * 2.0;
	middle = mix(middle, 0.0, smoothstep(0.9, 1.0, y));
	float light = stroke(abs(x - middle), thickness);
	// Branches leave the main stroke, lean away and die out.
	for (int i = 0; i < 3; i++) {
		float from = 0.15 + hash(float(i) + 40.0) * 0.5;
		float reach = 0.12 + hash(float(i) + 50.0) * 0.2;
		float side = hash(float(i) + 60.0) < 0.5 ? -1.0 : 1.0;
		float along = (y - from) / reach;
		if (along > 0.0 && along < 1.0) {
			float branch = middle + side * (y - from) * (0.5 + hash(float(i) + 70.0)) / max(sheet_shape, 0.05) * 0.35
					+ (path(y, 9.0 + float(i) * 5.0) - path(from, 9.0 + float(i) * 5.0)) * wander * 0.6;
			light += stroke(abs(x - branch), thickness * 0.5) * (1.0 - along) * 0.5;
		}
	}
	// Nothing reaches the sides of the sheet.
	light *= 1.0 - smoothstep(0.42, 0.5, abs(x));
	light *= smoothstep(0.0, 0.03, y);
	ALBEDO = bolt_color * light * strength;
}
