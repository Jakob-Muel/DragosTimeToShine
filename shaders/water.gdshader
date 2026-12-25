shader_type spatial;
render_mode unshaded, shadows_disabled;
// Stylised water: soft blues, a white edge that breathes, small glints and rings around whoever wades in it.

uniform sampler2D ground_map : filter_linear, repeat_disable;
uniform vec4 bounds;
global uniform vec3 hero_position;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec3 rgb(int hex) {
	return vec3(float((hex >> 16) & 255), float((hex >> 8) & 255), float(hex & 255)) / 255.0;
}

void fragment() {
	vec2 p = world.xz;
	float edge = (texture(ground_map, (p - bounds.xz) / (bounds.yw - bounds.xz)).g * 255.0 - 128.0) / 127.0 * 3.0 + (noise(p * 3.1) - 0.5) * 0.30;
	if (edge > 0.02) {
		discard;
	}
	vec2 drift = vec2(TIME * 0.12, TIME * 0.05);
	float swell = noise(p * vec2(0.9, 1.8) + drift) * 0.7 + noise(p * vec2(2.6, 4.2) - drift * 1.7) * 0.3;
	vec3 color = mix(rgb(0x2f86dc), rgb(0x55b4f8), smoothstep(0.25, 0.75, swell));
	color = mix(color, rgb(0x6fd0f2), smoothstep(-0.9, 0.0, edge) * 0.55); // shallow water is lighter
	// glints where two wave trains meet
	float glint = noise(vec2(p.x * 2.2 + TIME * 0.35, p.y * 7.0)) * 0.6 + noise(vec2(p.x * 3.1 - TIME * 0.28, p.y * 9.0 + 5.0)) * 0.4;
	color = mix(color, rgb(0xeafaff), smoothstep(0.70, 0.82, glint) * 0.9);
	float foam = 0.10 + 0.05 * sin(TIME * 1.6 + p.x * 3.0);
	color = mix(color, rgb(0xeafaff), smoothstep(-foam - 0.06, -foam + 0.03, edge) * 0.9);
	float away = length(p - hero_position.xz);
	if (hero_position.y < -0.12 && away < 2.6) {
		float ring = abs(fract(away * 1.5 - TIME * 1.3) - 0.5);
		color = mix(color, rgb(0xeafaff), smoothstep(0.14, 0.04, ring) * (1.0 - away / 2.6));
	}
	ALBEDO = color;
}
