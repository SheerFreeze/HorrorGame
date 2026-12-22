shader_type spatial;
render_mode unshaded, cull_disabled;
// The realm's molten floor seen from miles up, and (with other settings) the cracked crust overhead.
// Small plates gather into rafts, rafts drift on open lava, and wide rivers wind between them:
// the grain is what tells the eye how far down it is.

/** Metres across one small plate. Smaller looks further away. */
uniform float plate_size = 45.0;
/** Metres across one raft of plates. */
uniform float raft_size = 420.0;
/** How much is dark crust. 0 is all lava, 1 is mostly rock with lakes of lava, 2 is all rock. */
uniform float crust : hint_range(0.0, 2.0) = 0.3;
/** Width of the glowing seams, as a share of a plate. */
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
		p = mat2(vec2(1.62, 1.22), vec2(-1.22, 1.62)) * p + vec2(17.0, 9.0);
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

// How much of a pattern this fine has melted into its average at this distance. 0 sharp, 1 gone.
float melted(vec2 p) {
	return clamp((fwidth(p.x) + fwidth(p.y)) * 1.4 - 0.25, 0.0, 1.0);
}

void fragment() {
	// Where this pixel's line of sight meets the sheet, worked out from the camera: across a sheet
	// this large, anything carried from its corners is metres off and shows as seams.
	vec2 screen = FRAGCOORD.xy / VIEWPORT_SIZE * 2.0 - 1.0;
	vec4 view_ray = INV_PROJECTION_MATRIX * vec4(screen, 1.0, 1.0);
	vec3 direction = normalize(mat3(INV_VIEW_MATRIX) * (view_ray.xyz / view_ray.w));
	float height = NODE_POSITION_WORLD.y - CAMERA_POSITION_WORLD.y;
	vec2 place = (CAMERA_POSITION_WORLD + direction * (height / (abs(direction.y) > 0.00001 ? direction.y : 0.00001))).xz;
	float drift = TIME * flow;

	// Provinces tens of miles across, hotter or more crusted.
	vec2 wide = place / river_spacing;
	float region = fbm(wide * 0.35 + 3.0, 4);
	// Wide rivers, and thinner ones that feed them.
	vec2 bent = wide + (vec2(fbm(wide * 1.7 + 8.0, 3), fbm(wide * 1.7 + 21.0, 3)) - 0.5) * 2.4;
	float wide_melt = melted(wide * 8.0);
	float river = smoothstep(0.03 + wide_melt * 0.04, 0.0, abs(fbm(bent + vec2(drift, 0.0), 5) - 0.5));
	float stream = smoothstep(0.02, 0.0, abs(fbm(bent * 3.7 + 50.0, 4) - 0.5)) * (1.0 - melted(wide * 30.0));
	river = max(river, stream * 0.6) * rivers;

	// Rafts of crust.
	vec2 raft_place = place / raft_size;
	raft_place += (vec2(fbm(raft_place * 0.7 + drift, 3), fbm(raft_place * 0.7 + 40.0 - drift, 3)) - 0.5) * 1.5;
	vec2 raft = plates(raft_place);
	float raft_melt = melted(raft_place);
	float crusted = clamp(crust * (0.45 + region * 1.3), 0.0, 1.0);
	float on_raft = step(raft.y, crusted) * smoothstep(seam_width * 0.4, seam_width * 1.4, raft.x) * (1.0 - river);
	float raft_seam = smoothstep(seam_width, 0.0, raft.x);

	// The small plates each raft is broken into, and loose ones adrift on the lava.
	vec2 plate_place = place / plate_size + (raft.y - 0.5) * 7.0;
	vec2 plate = plates(plate_place);
	float plate_melt = melted(plate_place);
	float crack = smoothstep(seam_width * 1.3, 0.0, plate.x);
	float adrift = step(plate.y, 0.12 + crusted * 0.35) * smoothstep(seam_width, seam_width * 2.5, plate.x) * (1.0 - river);

	float heat = fbm(raft_place * 2.2 + vec2(drift * 3.0, -drift * 2.0), 4);
	vec3 lava = mix(lava_deep, lava_hot, smoothstep(0.25, 0.8, heat * 0.6 + region * 0.6 + raft_seam * 0.3));
	lava = mix(lava, lava_white, clamp(river * (0.6 + heat * 0.6) + raft_seam * heat * 0.4, 0.0, 1.0));
	lava *= brightness;

	// Sharp, near: every plate. Further: plates melt into their average first, then the rafts do.
	vec3 raft_rock = mix(rock + lava_hot * crack * brightness * 0.3, rock + lava_hot * brightness * 0.045, plate_melt);
	vec3 open_lava = mix(mix(lava, rock, adrift), mix(lava, rock, 0.12 + crusted * 0.3), plate_melt);
	vec3 sharp = mix(open_lava, raft_rock, on_raft);
	vec3 far = mix(open_lava, raft_rock, crusted * 0.9 * (1.0 - river));
	ALBEDO = mix(sharp, far, raft_melt);
}
