shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
// Paints a dragon in pixel-art colours. The mesh says what each spot is made of, the palette says its colours,
// the sun picks one of four tones, and neighbouring tones melt into each other. The patterns are drawn on the dragon's rest pose, so they stay on the skin.

uniform sampler2D palette : filter_nearest, repeat_disable;
uniform int pattern = -1;
uniform bool glow = false;
uniform float blink = 0.0;
uniform float flash = 0.0;
// Body measures from assets/dragons/rigs.json.
uniform float hero = 1.0;
uniform float snout = 0.0;
uniform float eye_size = 1.0;
uniform float head_size = 1.0;
uniform float leg = 1.0;
uniform vec3 head_center;
uniform float al_tail = 2.0;
uniform float al_mark = 2.2;
uniform float al_neck = 4.0;
uniform float al_end = 5.0;

const int SKIN = 1;
const int BELLY = 2;
const int MEMBRANE = 3;
const int SPIKE = 5;
const int INK = 7;
const int EYE_WHITE = 8;
const int IRIS = 9;
const int PUPIL = 10;
const int SHINE = 11;
const int BLUSH = 12;
const int MARK = 14;

varying flat int kind;
varying flat float two_sided;
varying float shade;
varying vec4 data;
varying vec3 rest;
varying vec3 world_normal;
varying float cell; // column of the palette, the fraction leads to the next shade
varying float bright; // light that a spot always has
varying float glowing;

// The palette holds screen colours; the renderer expects linear ones.
vec3 linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	kind = int(round(COLOR.r * 255.0));
	two_sided = COLOR.a;
	shade = COLOR.g * 1.5;
	data = CUSTOM0;
	rest = CUSTOM1.xyz;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Nearest and second nearest of scattered points, and a random number of the nearest one.
vec3 cells(vec3 p) {
	vec3 base = floor(p);
	vec3 best = vec3(9.0, 9.0, 0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 c = base + vec3(float(x), float(y), float(z));
				vec3 h = hash3(c);
				float d = length(c + h - p);
				if (d < best.x) {
					best = vec3(d, best.x, h.x);
				} else if (d < best.y) {
					best.y = d;
				}
			}
		}
	}
	return best;
}

float star(vec2 p, vec2 center, float r) {
	vec2 d = p - center;
	float a = atan(d.x, d.y);
	float k = abs(fract(a / (TAU / 5.0) + 0.5) - 0.5) * 2.0;
	return step(length(d), r * (1.0 - 0.52 * k));
}

float zigzag(float u, float a, float f) {
	return a * (abs(fract(u * f) * 2.0 - 1.0) * 2.0 - 1.0);
}

bool marked(vec3 q, bool head) {
	float al = data.x;
	float ang = data.y;
	float x = rest.x;
	float y = rest.y;
	float z = rest.z;
	float ay = abs(q.y);
	bool tail = al < al_tail;
	bool low = z < 0.40 * leg;
	float a14 = radians(ang);
	if (pattern == 0) { // stripes
		return head ? (sin(q.x * 17.0 + 2.2) > 0.45 && q.z > 0.26 && ay < 0.30 - 0.25 * q.x)
			: (sin(al * 10.5 + sin(ang / 30.0) * 1.2) > 0.42 && ang > 78.0 + 14.0 * sin(al * 5.0));
	}
	if (pattern == 1) { // spots
		vec3 c = cells(rest / 0.28);
		return c.x * 0.28 < 0.05 + 0.055 * c.z && (head ? (q.z > 0.05 && q.x < 0.45) : ang > 70.0);
	}
	if (pattern == 2) { // runes
		float w = al * 8.2 + 0.35 * sin(ang / 14.0);
		return head ? ((abs(abs(ay - 0.10) - 0.05 * step(0.1, q.x)) < 0.028 && q.z > 0.2 && q.x < 0.5) || (abs(length(vec2(q.x + 0.02, q.z - 0.02)) - 0.13) < 0.03 && ay > 0.3))
			: (sin(w - ang / 38.0) > 0.76 && ang > 66.0 && ang < 148.0);
	}
	if (pattern == 3) { // saddle
		return head ? ((q.z > 0.20 + 0.05 * sin(q.y * 22.0) && ay < 0.30) || (q.x < -0.12 && q.z > 0.1)) : (ang > 118.0 + 9.0 * sin(al * 16.0) && !low);
	}
	if (pattern == 4) { // patches
		float n = sin(x * 4.1 + 1.3) + sin(z * 4.7 + 0.4 + y * 2.2) + sin((x + z) * 3.3 + y * 3.1);
		return n > 0.62 && (head ? q.z > -0.05 : ang > 50.0);
	}
	if (pattern == 5) { // socks
		return head ? (q.x > 0.42 + 0.03 * sin(q.y * 30.0) && q.z > -0.13)
			: ((z < (0.34 + 0.03 * sin(atan(y, x) * 9.0)) * sqrt(leg) && !tail) || al < 0.62 + 0.05 * sin(ang / 12.0));
	}
	if (pattern == 6) { // stars
		if (head) {
			return (star(q.yz, vec2(0.0, 0.36), 0.17) > 0.5 && q.x > -0.1) || (star(q.xz, vec2(0.03, -0.10), 0.10) > 0.5 && ay > 0.25);
		}
		vec2 p = vec2(x, z);
		float s = star(p, vec2(0.42, 1.02 * leg), 0.19) + star(p, vec2(-0.06, 0.86 * leg), 0.12) + star(p, vec2(-0.52, 0.92 * leg), 0.18)
			+ star(p, vec2(0.18, 1.22 * leg), 0.10) + star(p, vec2(-0.28, 0.62 * leg), 0.09) + star(p, vec2(0.52, 0.66 * leg), 0.10)
			+ star(p, vec2(-0.86, 0.70 * leg), 0.11) + star(p, vec2(0.70, 1.42 * leg + 0.1), 0.11);
		return (s > 0.5 && ang > 50.0) || (tail && sin(al * 9.0) > 0.86 && ang > 60.0);
	}
	if (pattern == 7) { // bands
		return head ? ((abs(q.x - 0.50) < 0.07 && q.z > -0.13) || abs(q.x + 0.12) < 0.06)
			: ((sin(al * 8.4 + 0.6) > 0.35 && (tail || al > al_neck)) || (!tail && low && abs(z - 0.30 * leg) < 0.05) || abs(al - al_mark) < 0.09);
	}
	if (pattern == 8) { // lightning
		return head ? ((abs(q.z - 0.06 - zigzag(q.x, 0.09, 3.3)) < 0.036 && ay > 0.26 && q.x < 0.12) || (abs(q.y - zigzag(q.z, 0.05, 4.0)) < 0.034 && q.z > 0.22))
			: (abs(ang - 112.0 - zigzag(al, 22.0, 2.1)) < 11.0 - 3.0 * sin(al * 3.0) && ang > 70.0);
	}
	if (pattern == 9) { // freckles
		vec3 c = cells(rest / 0.157);
		return c.x * 0.157 < 0.042 && (head ? (q.z > 0.0 && q.x < 0.62) : ang > 92.0);
	}
	if (pattern == 10) { // flames
		float f = 0.26 + 0.17 * abs(sin(x * 8.5 + y * 3.0)) + 0.12 * abs(sin(x * 15.0 + 1.0));
		return head ? (q.x < -0.02 + 0.20 * abs(sin(q.z * 11.0)) && q.z > -0.2)
			: ((z < f * 1.55 * pow(leg, 0.6) && !tail) || (tail && al < 0.9 + 0.22 * abs(sin(ang / 9.0))));
	}
	if (pattern == 11) { // scales
		vec3 c = cells(rest / 0.305);
		return (c.y - c.x) * 0.305 < 0.040 && (head ? (q.z > 0.12 && q.x < 0.3) : ang > 74.0);
	}
	return false;
}

void fragment() {
	int material = kind;
	float t = shade;
	bright = 0.0;
	glowing = 0.0;
	if (kind == 100) {
		material = SKIN;
		vec3 q = (rest - head_center) / head_size;
		float px = min(length(fwidth(q)) * 0.6, 0.05); // small dark lines never get thinner than a pixel
		bool head = data.w > 0.5;
		t = 0.62 * shade;
		if (data.z > 0.5) {
			material = BELLY;
			t = abs(fract(data.x / 0.135) - 0.5) < 0.12 ? 0.0 : 1.0;
		} else if (pattern >= 0 && marked(q, head)) {
			material = MARK;
			glowing = glow ? 1.0 : 0.0;
		}
		if (head) {
			vec3 side = vec3(q.x, abs(q.y), q.z);
			if (length((side - vec3(0.22, 0.37, -0.13)) / vec3(1.3, 1.0, 0.8)) < 0.075) {
				material = BLUSH;
			}
			float mouth = -0.185 - 0.02 * cos(q.y * 8.0) + 0.10 * smoothstep(0.36, 0.02, q.x);
			float nostril = length((side - vec3(0.695 + 0.15 * hero + snout * 1.9, 0.115, 0.03)) / vec3(1.3, 0.8, 0.8));
			vec3 e = (side - vec3(0.235, 0.27, 0.10));
			float a = radians(38.0);
			float up = radians(4.0);
			vec3 r = vec3(cos(a) * e.x + sin(a) * e.y, -sin(a) * e.x + cos(a) * e.y, e.z);
			r = vec3(cos(up) * r.x + sin(up) * r.z, r.y, -sin(up) * r.x + cos(up) * r.z) / (vec3(0.155, 0.135, 0.205) * eye_size);
			if ((abs(q.z - mouth) < max(0.011, px) && q.x > 0.05) || nostril < max(0.05, px * 1.2) || (length(r) < 1.13 && dot(world_normal, world_normal) > 0.0)) {
				material = INK;
			}
		}
	} else if (kind == 101) {
		float side = data.w;
		float y = data.y + side * 0.20;
		float z = data.z + 0.02;
		bool front = data.x > 0.0;
		material = EYE_WHITE;
		t = data.z > 0.45 ? 0.0 : 1.0;
		float r = length(vec2(y / 0.60, z / 0.70));
		if (r < 1.0 && front) {
			material = r > 0.88 ? INK : IRIS;
			t = smoothstep(0.45, -0.55, z);
		}
		if (length(vec2(y / 0.33, z / 0.45)) < 1.0 && front) {
			material = PUPIL;
		}
		if (front && (length(vec2(y - 0.17, z - 0.28)) < 0.24 || length(vec2(y + 0.20, z + 0.30)) < 0.11)) {
			material = SHINE;
		}
		float lid = data.z + hero * 0.52 * (-data.y * side) + 0.08 * hero;
		float edge = 0.72 - 1.6 * blink;
		if (lid > edge - 0.13) {
			material = lid > edge ? SKIN : INK;
			t = 0.35;
		}
		if (blink > 0.9) {
			t = 0.6;
			material = abs(data.z - (0.18 - 0.55 * data.y * data.y)) < 0.15 && front && abs(data.y) < 0.85 ? INK : SKIN;
		}
		bright = 0.9;
	}
	cell = float(material) * 8.0 + clamp(t, 0.0, 1.0) * 7.0;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
}

// How far the light has climbed through the four tones, 0 to 3.
float tone_of(float level) {
	return smoothstep(0.36, 0.64, level) + smoothstep(0.66, 0.96, level) + smoothstep(1.06, 1.36, level);
}

vec3 paint(float column, float tone) {
	int x = int(column + 0.001);
	int y = int(tone);
	int next_x = min(x + 1, x / 8 * 8 + 7);
	int next_y = min(y + 1, 3);
	vec3 low = mix(texelFetch(palette, ivec2(x, y), 0).rgb, texelFetch(palette, ivec2(next_x, y), 0).rgb, fract(column + 0.001));
	vec3 high = mix(texelFetch(palette, ivec2(x, next_y), 0).rgb, texelFetch(palette, ivec2(next_x, next_y), 0).rgb, fract(column + 0.001));
	return mix(low, high, fract(tone));
}

void light() {
	vec3 n = normalize(NORMAL);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float facing = dot(n, VIEW);
	if (two_sided > 0.5 && facing < 0.0) {
		n = -n;
		facing = -facing;
	}
	float sun = dot(n, LIGHT);
	float base = 0.34 + 0.16 * dot(n, up) + 0.17 * clamp(facing, 0.0, 1.0);
	float open = kind == MEMBRANE ? mix(1.0, ATTENUATION, 0.15) : ATTENUATION; // wings barely shade themselves
	float level = base + 0.92 * clamp(sun, 0.0, 1.0) * open;
	if (two_sided > 0.5) {
		level = max(level, base + 0.30 * abs(sun) + 0.12);
	}
	if (kind == MEMBRANE) {
		level = mix(level, 0.82, 0.45); // thin skin lets light through: no hard spots on the wings
	}
	level = max(level, bright);
	float tone = tone_of(level);
	vec3 color = paint(cell, tone);
	if (glowing > 0.5) {
		float pulse = floor((0.5 + 0.5 * sin(TIME * 2.2)) * 3.0) / 3.0;
		color = mix(paint(cell, max(tone, 2.0)), vec3(1.0), 0.10 + 0.20 * pulse);
	}
	DIFFUSE_LIGHT += linear(mix(color, vec3(1.0, 0.98, 0.85), flash));
}
