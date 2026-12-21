// A face that is almost a person's: the eyes sit at different heights and never
// blink, the mouth hangs far too low, and the teeth go all the way round.
// Made only of simple shapes, drawn by stepping along the view ray.

float face_random(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float face_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(mix(face_random(i), face_random(i + vec3(1, 0, 0)), f.x),
				mix(face_random(i + vec3(0, 1, 0)), face_random(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(face_random(i + vec3(0, 0, 1)), face_random(i + vec3(1, 0, 1)), f.x),
				mix(face_random(i + vec3(0, 1, 1)), face_random(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float face_ball(vec3 p, vec3 at, vec3 size) {
	p -= at;
	float k0 = length(p / size);
	float k1 = length(p / (size * size));
	return k0 * (k0 - 1.0) / max(k1, 0.0001);
}

float face_rod(vec3 p, vec3 a, vec3 b, float r) {
	vec3 along = b - a;
	float h = clamp(dot(p - a, along) / dot(along, along), 0.0, 1.0);
	return length(p - a - along * h) - r;
}

float face_join(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}

float face_cut(float a, float b, float k) {
	return -face_join(-a, b, k);
}

// x: distance, y: 0 skin, 1 eye, 2 tooth.
vec2 face_map(vec3 p) {
	vec3 s = vec3(abs(p.x), p.yz);
	float d = face_ball(p, vec3(0.0, 0.22, -0.05), vec3(0.6, 0.74, 0.66));
	d = face_join(d, face_ball(p, vec3(0.0, -0.62, 0.06), vec3(0.36, 0.68, 0.46)), 0.3);
	d = face_join(d, face_rod(s, vec3(0.08, 0.3, 0.56), vec3(0.4, 0.36, 0.4), 0.07), 0.14);
	d = face_join(d, face_ball(s, vec3(0.4, -0.1, 0.38), vec3(0.13, 0.1, 0.14)), 0.18);
	d = face_join(d, face_rod(p, vec3(0.0, 0.22, 0.6), vec3(0.01, -0.12, 0.72), 0.045), 0.12);
	d = face_join(d, face_ball(s, vec3(0.055, -0.13, 0.66), vec3(0.05, 0.04, 0.06)), 0.06);
	float eye_y = p.x > 0.0 ? 0.13 : 0.09;
	d = face_cut(d, face_ball(s, vec3(0.24, eye_y, 0.64), vec3(0.17, 0.17, 0.2)), 0.09);
	d = face_cut(d, face_ball(s, vec3(0.035, -0.155, 0.74), vec3(0.018, 0.02, 0.06)), 0.02);
	d = face_cut(d, face_ball(p, vec3(0.02, -0.72, 0.5), vec3(0.21, 0.44, 0.42)), 0.07);
	d = face_cut(d, face_ball(s, vec3(0.5, -0.5, 0.42), vec3(0.16, 0.3, 0.22)), 0.18);
	vec2 hit = vec2(d, 0.0);
	float eye = length(s - vec3(0.24, eye_y, 0.42)) - (p.x > 0.0 ? 0.118 : 0.13);
	if (eye < hit.x) {
		hit = vec2(eye, 1.0);
	}
	float around = atan((p.x - 0.02) / 0.21, (p.y + 0.72) / 0.44);
	float each = TAU / 26.0;
	float c = round(around / each) * each;
	float jag = 0.06 + 0.05 * (sin(c * 37.0) * 0.5 + 0.5);
	vec3 root = vec3(0.02 + sin(c) * 0.19, -0.72 + cos(c) * 0.4, 0.4 + 0.036 * cos(c));
	float tooth = face_rod(p, root, vec3(root.x - sin(c) * jag, root.y - cos(c) * jag * 1.2, 0.42), 0.017);
	if (tooth < hit.x) {
		hit = vec2(tooth, 2.0);
	}
	return hit;
}

// `at`: 0 is the middle, 1 the top edge. Gives the color, and 1 where there is a face.
vec4 face(vec2 at) {
	vec3 from = vec3(0.0, 0.0, 3.4);
	vec3 way = normalize(vec3(at * 1.15, -3.0));
	float t = 2.0;
	vec2 hit = vec2(1.0, 0.0);
	vec3 p = from;
	for (int i = 0; i < 70; i++) {
		p = from + way * t;
		hit = face_map(p);
		if (hit.x < 0.002 || t > 5.0) {
			break;
		}
		t += hit.x * 0.8;
	}
	if (hit.x >= 0.01) {
		return vec4(0.0);
	}
	vec2 e = vec2(0.004, 0.0);
	vec3 n = normalize(vec3(
			face_map(p + e.xyy).x - face_map(p - e.xyy).x,
			face_map(p + e.yxy).x - face_map(p - e.yxy).x,
			face_map(p + e.yyx).x - face_map(p - e.yyx).x));
	// Lit from below, like somebody holding a lamp under their chin.
	float bright = max(dot(n, normalize(vec3(0.25, -1.6, 2.1) - p)), 0.0) * 1.25;
	float closed = 0.0;
	for (int i = 1; i <= 4; i++) {
		float h = 0.05 * float(i);
		closed += (h - face_map(p + n * h).x) / float(i);
	}
	float open = clamp(1.0 - 2.6 * closed, 0.0, 1.0);
	vec3 col;
	if (hit.y < 0.5) {
		float blotch = face_noise(p * vec3(7.0, 5.0, 7.0)) * 0.6 + face_noise(p * vec3(23.0, 17.0, 23.0)) * 0.4;
		col = mix(vec3(0.42, 0.36, 0.33), vec3(0.86, 0.8, 0.72), blotch);
		float ring = 1.0 - smoothstep(0.15, 0.32, length(vec2(abs(p.x) - 0.24, p.y - 0.11)));
		col = mix(col, vec3(0.08, 0.025, 0.025), ring * 0.92);
		float lips = 1.0 - smoothstep(1.0, 1.5, length(vec2((p.x - 0.02) / 0.23, (p.y + 0.72) / 0.46)));
		col = mix(col, vec3(0.2, 0.03, 0.03), lips * 0.8);
		if (p.z < 0.42 && abs(p.x - 0.02) < 0.2 && p.y < -0.3 && p.y > -1.15) {
			col = vec3(0.02, 0.0, 0.0);
		}
		if (p.z < -0.02) {
			col *= 0.2;
		}
	} else if (hit.y < 1.5) {
		// Both eyes look straight out, whatever the head does.
		vec2 off = p.xy - (p.x > 0.0 ? vec2(0.232, 0.128) : vec2(-0.232, 0.088));
		float r = length(off);
		float veins = face_noise(vec3(p.xy * 40.0, 1.0)) * smoothstep(0.03, 0.11, r);
		col = mix(vec3(0.5, 0.46, 0.38), vec3(0.35, 0.05, 0.04), veins * 0.8);
		col *= 1.0 - 0.75 * smoothstep(0.02, 0.1, off.y);
		col = r < 0.02 ? vec3(0.0) : (r < 0.045 ? vec3(0.62, 0.66, 0.62) : col);
		bright = 0.35 + bright * 0.75;
		open = mix(open, 1.0, 0.4);
	} else {
		col = vec3(0.8, 0.72, 0.5);
	}
	return vec4(col * (bright * open + 0.03), 1.0);
}
