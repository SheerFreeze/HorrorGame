shader_type sky;
// Night sky: gradient, stars, drifting clouds and a moon.
// Overcast: raise cloud_cover and cloud_thickness. Clear: lower them.
// The moon sits where the first DirectionalLight3D (the "Moon" node) shines from.

group_uniforms Gradient;
uniform vec3 zenith_color : source_color = vec3(0.04, 0.05, 0.08);
uniform vec3 horizon_color : source_color = vec3(0.14, 0.17, 0.23);
uniform float horizon_falloff : hint_range(0.5, 10.0) = 3.0;

group_uniforms Stars;
uniform float star_brightness : hint_range(0.0, 4.0) = 2.2;
uniform float star_amount : hint_range(0.0, 0.2) = 0.05;

group_uniforms Clouds;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;
/** 0 = thin veil the moon and stars show through, 1 = solid. */
uniform float cloud_thickness : hint_range(0.0, 1.0) = 0.75;
uniform vec2 cloud_drift = vec2(0.0015, 0.003);
uniform float cloud_scale : hint_range(0.01, 1.0) = 0.12;
uniform vec3 cloud_color : source_color = vec3(0.12, 0.15, 0.21);
uniform vec3 cloud_dark_color : source_color = vec3(0.05, 0.06, 0.085);

group_uniforms Moon;
uniform vec3 moon_color : source_color = vec3(0.86, 0.9, 1.0);
uniform float moon_brightness : hint_range(0.0, 8.0) = 1.6;
uniform float moon_size_degrees : hint_range(0.2, 6.0) = 1.7;
uniform float moon_halo : hint_range(0.0, 1.0) = 0.25;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float stars(vec3 dir) {
	vec3 p = dir * 130.0;
	vec3 cell = floor(p);
	float pick = hash(cell);
	if (pick > star_amount) {
		return 0.0;
	}
	vec3 centre = cell + 0.3 + 0.4 * vec3(hash(cell + 7.0), hash(cell + 13.0), hash(cell + 29.0));
	float size = mix(0.12, 0.22, pow(hash(cell + 41.0), 6.0));
	float strength = mix(0.15, 1.0, pow(hash(cell + 53.0), 4.0));
	return smoothstep(size, 0.0, distance(p, centre)) * strength;
}

void sky() {
	vec3 dir = EYEDIR;
	float up = max(dir.y, 0.0);
	vec3 color = mix(zenith_color, horizon_color, exp(-up * horizon_falloff));

	float moon_dot = LIGHT0_ENABLED ? dot(dir, LIGHT0_DIRECTION) : -1.0;
	float halo = pow(max(moon_dot, 0.0), 90.0) * 0.25 + pow(max(moon_dot, 0.0), 1500.0) * 0.8;

	float cloud = 0.0;
	vec3 cloud_shade = cloud_color;
	if (dir.y > 0.02) {
		vec2 uv = dir.xz / (dir.y + 0.15) * cloud_scale + TIME * cloud_drift;
		float n = texture(cloud_noise, uv).r * 0.7 + texture(cloud_noise, uv * 2.7 + 0.37).r * 0.3;
		cloud = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.4, n) * smoothstep(0.02, 0.2, dir.y);
		cloud *= cloud_thickness;
		float billow = texture(cloud_noise, uv * 1.6 - TIME * cloud_drift * 0.5 + 0.61).r * 0.6 + n * 0.4;
		cloud_shade = mix(cloud_dark_color, cloud_color, smoothstep(0.3, 0.7, billow));
	}

	if (!AT_CUBEMAP_PASS) {
		float above = smoothstep(0.02, 0.25, dir.y);
		color += vec3(0.85, 0.92, 1.0) * stars(dir) * star_brightness * above * (1.0 - cloud);

		// Moon disc with soft darker patches.
		float angle = degrees(acos(clamp(moon_dot, -1.0, 1.0)));
		float radius = moon_size_degrees * 0.5;
		float disc = 1.0 - smoothstep(radius * 0.94, radius, angle);
		if (disc > 0.0) {
			vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), LIGHT0_DIRECTION));
			vec3 top = cross(LIGHT0_DIRECTION, right);
			vec2 face = vec2(dot(dir, right), dot(dir, top)) / radians(radius);
			float patches = smoothstep(0.35, 0.7, texture(cloud_noise, face * 0.12 + 0.2).r);
			vec3 surface = moon_color * moon_brightness * mix(1.0, 0.55, patches) * (1.0 - 0.25 * dot(face, face));
			color = mix(color, surface, disc * pow(1.0 - cloud, 1.5));
		}
	}

	color = mix(color, cloud_shade * (1.0 + halo * 3.0), cloud);
	color += moon_color * halo * moon_halo * mix(1.0, 0.35, cloud);
	COLOR = color;
}
