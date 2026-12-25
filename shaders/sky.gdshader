shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A drawn sky around the camera: blue bands, slow clouds, far mountains and forest.

varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p, float wrap) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, wrap);
	float x1 = mod(i.x + 1.0, wrap);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), f.x), mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), f.x), f.y);
}

vec3 rgb(int hex) {
	return vec3(float((hex >> 16) & 255), float((hex >> 8) & 255), float(hex & 255)) / 255.0;
}

void fragment() {
	vec3 d = normalize(dir);
	float around = atan(d.x, d.z) / TAU + 0.5;
	float h = d.y / length(d.xz);
	float g = h * 1.6;
	vec3 color = mix(rgb(0xb4e4fb), rgb(0x8fd0f7), smoothstep(0.17, 0.33, g));
	color = mix(color, rgb(0x6bb8f5), smoothstep(0.42, 0.58, g));
	color = mix(color, rgb(0x4a9cf2), smoothstep(0.85, 1.05, g));
	if (h > 0.10 && h < 2.2) {
		// clouds: heaps with a flat, blue underside
		float x = around * 14.0 + TIME * 0.012;
		float row = floor((h - 0.10) / 0.36);
		float y = fract((h - 0.10) / 0.36);
		float body = noise(vec2(x + row * 3.7, row * 9.0), 14.0) * 0.56 + noise(vec2(x * 4.0, row * 5.0 + h * 9.0), 56.0) * 0.28 + noise(vec2(x * 11.0, h * 24.0), 154.0) * 0.16;
		float top = (body - 0.55) * 2.6;
		float cloud = smoothstep(0.14, 0.24, y) * smoothstep(top + 0.20, top + 0.10, y);
		color = mix(color, mix(rgb(0xbcd9f6), rgb(0xffffff), smoothstep(0.18, 0.46, y)), cloud);
	}
	float peak = 0.07 + 0.13 * noise(vec2(around * 16.0, 1.0), 16.0) + 0.03 * noise(vec2(around * 64.0, 2.0), 64.0);
	float soft = 0.004;
	vec3 rock = mix(rgb(0x759ddb), rgb(0x86aee6), smoothstep(0.40, 0.60, noise(vec2(around * 48.0 + h * 9.0, 3.0), 48.0)));
	rock = mix(rock, rgb(0xa9cbf2), smoothstep(0.10, 0.0, h) * 0.6); // haze at the foot
	float snow = peak - 0.02 - 0.03 * noise(vec2(around * 90.0, 5.0), 90.0);
	rock = mix(rock, rgb(0xe6f4ff), smoothstep(snow - 0.012, snow + 0.004, h));
	color = mix(color, rock, smoothstep(peak + soft, peak - soft, h));
	float wood = 0.02 + 0.06 * noise(vec2(around * 26.0, 7.0), 26.0) + 0.025 * noise(vec2(around * 180.0, 4.0), 180.0);
	vec3 trees = mix(rgb(0x3f8a5c), rgb(0x5bab74), smoothstep(wood - 0.05, wood, h));
	color = mix(color, trees, smoothstep(wood + soft, wood - soft, h));
	ALBEDO = color;
}
