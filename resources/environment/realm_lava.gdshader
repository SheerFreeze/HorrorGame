shader_type spatial;
render_mode unshaded, cull_disabled;
// The realm's molten floor seen from very high up, and (with other settings) the cracked crust overhead.
// Plates of dark crust drift on lava; the seams between them glow hottest.

/** Metres across one plate. */
uniform float plate_size = 170.0;
/** How much is dark crust. 0 is all lava, 1 is mostly rock with lakes of lava, 2 is all rock. */
uniform float crust : hint_range(0.0, 2.0) = 0.3;
/** Width of the glowing seams between plates, as a share of a plate. */
uniform float seam_width : hint_range(0.0, 0.5) = 0.08;
uniform vec3 lava_deep : source_color = vec3(0.75, 0.09, 0.0);
uniform vec3 lava_hot : source_color = vec3(1.0, 0.33, 0.04);
uniform vec3 lava_white : source_color = vec3(1.0, 0.66, 0.2);
uniform vec3 rock : source_color = vec3(0.02, 0.012, 0.01);
/** How bright the lava is. Above 1 it glows. */
uniform float brightness = 2.8;
/** How fast the lava creeps. */
uniform float flow = 0.004;

/** How strong the wide rivers of brighter lava are. */
uniform float rivers : hint_range(0.0, 1.0) = 1.0;
/** Metres between one wide river and the next, roughly. */
uniform float river_spacing = 9000.0;

// Two random numbers for a whole-number place. Done with whole numbers, so it stays exact miles from the middle.
vec2 hash2(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p))) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	uvec2 r = (uvec2(n, n * 2246822519u) ^ (uvec2(n) >> uvec2(15u, 13u))) * uvec2(2654435761u, 3266489917u);
	return vec2(r >> uvec2(8u)) / 16777216.0;
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash2(i).x;
	float b = hash2(i + vec2(1.0, 0.0)).x;
	float c = hash2(i + vec2(0.0, 1.0)).x;
	float d = hash2(i + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p, int octaves) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += value_noise(p) * size;
		p = p * 2.03 + vec2(17.0, 9.0);
		size *= 0.5;
	}
	return sum;
}

// x: distance to the nearest seam, y: a random number for the plate.
vec2 plates(vec2 p) {
	vec2 cell = floor(p);
	vec2 inside = fract(p);
	float nearest = 8.0;
	float second = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 other = vec2(float(x), float(y));
			vec2 point = hash2(cell + other);
			float gap = length(other + point - inside);
			if (gap < nearest) {
				second = nearest;
				nearest = gap;
				id = hash2(cell + other + 31.0).x;
			} else if (gap < second) {
				second = gap;
			}
		}
	}
	return vec2(second - nearest, id);
}

void fragment() {
	// Where this pixel's line of sight meets the sheet, worked out from the camera: across a sheet
	// this large, anything carried from its corners is metres off and shows as seams.
	vec2 screen = FRAGCOORD.xy / VIEWPORT_SIZE * 2.0 - 1.0;
	vec4 view_ray = INV_PROJECTION_MATRIX * vec4(screen, 1.0, 1.0);
	vec3 direction = normalize(mat3(INV_VIEW_MATRIX) * (view_ray.xyz / view_ray.w));
	float height = NODE_POSITION_WORLD.y - CAMERA_POSITION_WORLD.y;
	vec3 world_place = CAMERA_POSITION_WORLD + direction * (height / (abs(direction.y) > 0.00001 ? direction.y : 0.00001));
	vec2 p = world_place.xz / plate_size;
	// Far away the pattern is finer than a pixel: fade it to its average so it does not shimmer.
	float blur = clamp((fwidth(p.x) + fwidth(p.y)) * 1.5 - 0.3, 0.0, 1.0);
	float drift = TIME * flow;
	vec2 wide = world_place.xz / river_spacing;
	// Wide rivers and hot regions, miles across: they are what shows from very high up.
	float region = fbm(wide * 0.6 + 3.0, 5);
	vec2 bent = wide + (vec2(fbm(wide * 1.7 + 8.0, 4), fbm(wide * 1.7 + 21.0, 4)) - 0.5) * 2.4;
	// Turned a little, so the rivers do not follow the pattern's own grid.
	bent = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * bent;
	float winding = abs(fbm(bent + vec2(drift, 0.0), 6) - 0.5);
	float wide_blur = clamp((fwidth(wide.x) + fwidth(wide.y)) * 6.0, 0.0, 1.0);
	float river = smoothstep(0.035 + wide_blur * 0.05, 0.0, winding) * rivers;
	vec2 warped = p + (vec2(fbm(p * 0.6 + drift, 4), fbm(p * 0.6 + 40.0 - drift, 4)) - 0.5) * 1.6;
	vec2 big = plates(warped);
	vec2 small = plates(warped * 4.7 + 13.0);
	float heat = fbm(warped * 2.5 + vec2(drift * 3.0, -drift * 2.0), 5);
	float seam = smoothstep(seam_width, 0.0, big.x);
	float crusted = clamp(crust * (0.45 + region * 1.3), 0.0, 1.0);
	float is_crust = step(big.y, crusted) * smoothstep(seam_width * 0.5, seam_width * 1.5, big.x);
	is_crust = max(is_crust, step(small.y, crusted * 0.6) * smoothstep(seam_width, seam_width * 2.5, small.x) * step(0.999, 1.0 - seam));
	is_crust *= 1.0 - river;
	vec3 lava = mix(lava_deep, lava_hot, smoothstep(0.3, 0.75, heat * 0.7 + region * 0.5 + seam * 0.3));
	lava = mix(lava, lava_white, clamp(river * (0.55 + heat * 0.6) + seam * heat * 0.5, 0.0, 1.0));
	// Thin glowing cracks in the crust.
	float cracks = smoothstep(0.035, 0.0, small.x) * 0.3 + seam * 0.5;
	vec3 solid = rock + lava_hot * cracks * brightness * 0.5;
	vec3 near_color = mix(lava * brightness, solid, is_crust);
	vec3 far_lava = mix(mix(lava_deep, lava_hot, 0.25 + region * 0.5), lava_white, river * 0.7);
	vec3 far_color = mix(far_lava * brightness, rock, crusted * 0.85 * (1.0 - river));
	ALBEDO = mix(near_color, far_color, blur);
}
