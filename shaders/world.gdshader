shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
// Everything in the den except the dragon. The red vertex colour picks the material, green its shade.

uniform sampler2D ramps : filter_nearest, repeat_disable;
uniform sampler2D ground_map : filter_linear, repeat_enable; // the endless meadow of the mini games repeats it
uniform vec4 bounds; // x0, x1, z0, z1 of the ground map
global uniform vec3 hero_position;
uniform vec4 haze : source_color = vec4(0.0); // land far below the dragon: how much (a) of which colour
uniform float flashes = 0.0; // 1 for the crowds of the mini games: their instance data makes them flash white

const int PATH = 1;
const int LEAF = 2;
const int BARK = 3;
const int DIRT = 4;
const int STONE = 5;
const int ROCK = 7;
const int MOSS = 10;
const int PINE = 13;
const int GROUND = 50;

varying flat int kind;
varying flat float two_sided;
varying float shade;
varying vec3 local;
varying vec3 world;
varying vec3 world_normal;
varying float cell;
varying float add;
varying vec3 sunlit; // the ground's colours in the sun and in the shade
varying vec3 shaded;
varying flat float flash;

// The palette holds screen colours; the renderer expects linear ones.
vec3 linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	kind = int(round(COLOR.r * 255.0));
	two_sided = COLOR.a;
	shade = COLOR.g;
	flash = flashes * INSTANCE_CUSTOM.r;
	VERTEX.y += COLOR.b * 0.5 * sin(TIME * 17.0 + float(INSTANCE_ID) * 1.9); // beating wings
	local = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Direction from the scattered points around, the near ones counting most: gives foliage soft round clumps of leaves.
vec3 clump(vec3 p) {
	vec3 base = floor(p);
	vec3 sum = vec3(0.0);
	float weights = 0.0001;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 c = base + vec3(float(x), float(y), float(z));
				vec3 d = p - c - hash3(c);
				float weight = exp(-14.0 * dot(d, d));
				sum += d * weight;
				weights += weight;
			}
		}
	}
	return sum / weights;
}

vec3 ramp(int material, int column) {
	return texelFetch(ramps, ivec2(column, material), 0).rgb;
}

void fragment() {
	int material = kind;
	add = 0.0;
	vec3 n = normalize(world_normal);
	float far = length(VERTEX);
	float detail = smoothstep(46.0, 30.0, far); // small marks would flicker far away
	if (kind == GROUND) {
		vec3 map = texture(ground_map, (world.xz - bounds.xz) / (bounds.yw - bounds.xz)).rgb;
		vec2 p = world.xz;
		vec2 q = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p; // turned, so the layers do not line up as a grid
		vec2 r = mat2(vec2(0.45, -0.89), vec2(0.89, 0.45)) * p;
		float fine = mix(0.5, noise(p * 19.0) * 0.5 + noise(q * 31.0) * 0.5, detail);
		float grain = noise(q * 2.3) * 0.34 + noise(r * 5.3) * 0.26 + noise(q * 11.0 + 3.0) * 0.18 + fine * 0.22;
		float pond = (map.g * 255.0 - 128.0) / 127.0 * 3.0 + (noise(p * 3.1) - 0.5) * 0.30;
		float path = (map.b * 255.0 - 128.0) / 127.0 * 3.0 + (noise(p * 3.7) - 0.5) * 0.42 + (noise(p * 13.0) - 0.5) * 0.16;
		// meadow: broad darker patches, light tips and dark roots
		float patch_ = smoothstep(0.48, 0.64, map.r);
		float tips = smoothstep(0.50, 0.78, grain);
		float roots = smoothstep(0.46, 0.22, grain);
		sunlit = mix(ramp(0, 2), ramp(0, 4), patch_);
		sunlit = mix(mix(sunlit, ramp(0, 3), 0.50 * tips), ramp(0, 1), 0.45 * roots);
		shaded = mix(ramp(0, 5), ramp(0, 6), patch_) * (0.93 + 0.14 * grain);
		// sand of the path and the beach, darker where it meets the grass
		vec3 sand = mix(mix(ramp(PATH, 2), ramp(PATH, 3), smoothstep(0.45, 0.70, grain)), ramp(PATH, 4), smoothstep(0.45, 0.25, grain));
		vec3 cool_sand = mix(ramp(PATH, 5), ramp(PATH, 6), smoothstep(0.55, 0.30, grain));
		float on_path = smoothstep(0.07, -0.05, path);
		float on_beach = smoothstep(0.34, 0.24, pond);
		float rim_ = max(on_path * smoothstep(-0.26, 0.0, path), on_beach * smoothstep(0.10, 0.28, pond));
		sand = mix(sand, ramp(PATH, 1), 0.75 * rim_);
		float sandy = max(on_path, on_beach);
		sunlit = mix(sunlit, mix(sand, ramp(PATH, 1), smoothstep(0.05, -0.25, pond)), sandy);
		shaded = mix(shaded, cool_sand, sandy);
		// steep banks are bare earth
		float steep = smoothstep(0.84, 0.76, n.y);
		float layers = noise(vec2(world.x + world.z, world.y * 5.0) * 2.0);
		sunlit = mix(sunlit, mix(ramp(DIRT, 1), ramp(DIRT, 2), smoothstep(0.30, 0.75, layers)), steep);
		shaded = mix(shaded, mix(ramp(DIRT, 5), ramp(DIRT, 0), smoothstep(0.75, 0.30, layers) * 0.5), steep);
	} else if (kind == LEAF) {
		vec3 c = clump(local * 3.4);
		add = 0.30 * (shade - 0.45) + 0.95 * dot(c, normalize(vec3(-0.4, 0.8, 0.45))) + 0.03;
	} else if (kind == PINE) {
		add = 0.45 * (shade - 0.6) + 0.18 * (hash(floor(local.xy * 9.0 + local.z * 7.0)) - 0.5);
	} else if (kind == MOSS) {
		// the hill: moss on top, bare earth below
		if (shade + (noise(local.xz * 4.0) - 0.5) * 0.5 < 0.5) {
			material = DIRT;
			add = 0.25 * smoothstep(0.50, 0.85, noise(vec2(local.x * 1.6, local.y * 7.0)));
		} else {
			add = 0.30 * (noise(local.xz * 7.0) * 0.6 + noise(local.xz * 17.0) * 0.4 - 0.55);
		}
	} else if (kind == BARK) {
		add = (noise(vec2((local.x + local.z) * 9.0, local.y * 1.8)) - 0.5) * 0.7 - 0.2 * (1.0 - shade);
	} else if (kind == STONE || kind == ROCK) {
		add = (shade - 0.9) * 0.8 + 0.30 * (noise(vec2(local.x + local.z * 0.7, local.y) * 5.0) * 0.6 + noise(vec2(local.x - local.z, local.y) * 14.0) * 0.4 - 0.5);
	} else {
		add = (shade - 0.75) * 1.1;
	}
	cell = float(material);
	// Leaves between the camera and the dragon open up, so the player never loses sight of it.
	if (kind == LEAF || kind == PINE || kind == BARK) {
		vec3 eye = CAMERA_POSITION_WORLD;
		vec3 to_hero = hero_position + vec3(0.0, 1.0, 0.0) - eye;
		vec3 to_here = world - eye;
		float along = dot(to_here, to_hero) / dot(to_hero, to_hero);
		float off = length(to_here - to_hero * along);
		float near = length(to_here);
		float hole = 1.5 * along + 0.7;
		if (near < 3.0 || (along > 0.0 && along < 0.93 && off < hole) || (kind == LEAF && !FRONT_FACING)) {
			discard;
		}
	}
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
}

void light() {
	int material = int(cell + 0.5);
	vec3 n = normalize(NORMAL);
	if (two_sided > 0.5 && dot(n, VIEW) < 0.0) {
		n = -n;
	}
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float sun = clamp(dot(n, LIGHT), 0.0, 1.0);
	vec3 color;
	if (kind == GROUND || two_sided > 0.5) {
		// open ground: sunlit colours or shadow colours, plus the marks drawn on it
		float lit = smoothstep(0.25, 0.75, ATTENUATION * smoothstep(0.05, 0.35, sun));
		vec3 in_sun = sunlit;
		vec3 in_shade = shaded;
		if (two_sided > 0.5) {
			// grass tufts and flowers get lighter towards the tips
			in_sun = mix(ramp(material, 1), ramp(material, 3), 0.65 * smoothstep(0.55, 1.0, shade));
			in_shade = ramp(material, kind == 0 ? 0 : 1);
		}
		color = mix(in_shade, in_sun, lit);
	} else {
		float level = 0.34 + 0.16 * dot(n, up) + 0.92 * sun * ATTENUATION + add;
		// neighbouring tones melt into each other
		float tone = smoothstep(0.38, 0.62, level) + smoothstep(0.68, 0.96, level) + smoothstep(1.08, 1.36, level);
		int step_ = int(tone);
		color = mix(texelFetch(ramps, ivec2(step_, material), 0).rgb, texelFetch(ramps, ivec2(min(step_ + 1, 3), material), 0).rgb, fract(tone));
	}
	DIFFUSE_LIGHT += mix(linear(mix(color, vec3(1.0), flash)), haze.rgb, haze.a);
}
