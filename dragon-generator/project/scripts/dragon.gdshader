shader_type canvas_item;
// Puts one dragon together from its parts. The part pictures hold data instead of colours (see art-source/paint.py):
// red = material * 8 + light, green = shade * 32, blue = depth. The nearest part wins, then the palette colours it.

uniform sampler2D skin : filter_nearest, repeat_disable;
uniform sampler2D pattern_bits : filter_nearest, repeat_disable;
uniform sampler2D wings : filter_nearest, repeat_disable;
uniform sampler2D horns : filter_nearest, repeat_disable;
uniform sampler2D tail : filter_nearest, repeat_disable;
uniform sampler2D crest : filter_nearest, repeat_disable;
uniform sampler2D ears : filter_nearest, repeat_disable;
uniform sampler2D palette : filter_nearest, repeat_disable;
/// Where each part sits in the frame: x, y, width, height. Width 0 means the part is missing.
uniform ivec4 boxes[6];
uniform int frame = 0;
/// Which pattern covers the skin, -1 for none.
uniform int pattern = -1;
uniform bool glow = false;
uniform float flash = 0.0;
const int SIZE = 216;
const int SKIN = 1;
const int INK = 7;
const int SHINE = 11;
const int MARK = 14;

ivec3 part(sampler2D picture, ivec4 box, ivec2 p) {
	ivec2 q = p - box.xy;
	if (q.x < 0 || q.y < 0 || q.x >= box.z || q.y >= box.w) {
		return ivec3(0, 0, 255);
	}
	return ivec3(round(texelFetch(picture, ivec2(q.x + frame * box.z, q.y), 0).rgb * 255.0));
}

/// Material * 8 + light, shade, depth, part number of the nearest part at a pixel.
ivec4 nearest(ivec2 p) {
	ivec4 best = ivec4(part(skin, boxes[0], p), 0);
	ivec3 c = part(wings, boxes[1], p);
	if (c.x > 0 && c.z < best.z) best = ivec4(c, 1);
	c = part(horns, boxes[2], p);
	if (c.x > 0 && c.z < best.z) best = ivec4(c, 2);
	c = part(tail, boxes[3], p);
	if (c.x > 0 && c.z < best.z) best = ivec4(c, 3);
	c = part(crest, boxes[4], p);
	if (c.x > 0 && c.z < best.z) best = ivec4(c, 4);
	c = part(ears, boxes[5], p);
	if (c.x > 0 && c.z < best.z) best = ivec4(c, 5);
	return best;
}

bool marked(ivec2 p, ivec4 at) {
	if (pattern < 0 || at.w != 0 || at.x / 8 != SKIN) {
		return false;
	}
	ivec3 bits = part(pattern_bits, boxes[0], p);
	int channel = pattern / 8;
	int value = channel == 0 ? bits.x : (channel == 1 ? bits.y : bits.z);
	return ((value >> (pattern - channel * 8)) & 1) == 1;
}

void fragment() {
	ivec2 p = ivec2(floor(UV * float(SIZE)));
	ivec4 here = nearest(p);
	if (here.x == 0) {
		discard;
	}
	int material = here.x / 8;
	int light = here.x - material * 8;
	bool eye = material >= INK && material <= SHINE;
	bool is_marked = marked(p, here);
	bool outline = false;
	bool line = false;
	float halo = 0.0;
	ivec2 steps[4] = {ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1)};
	for (int i = 0; i < 4; i++) {
		ivec4 next = nearest(p + steps[i]);
		outline = outline || next.x == 0;
		line = line || (next.x > 0 && next.w != here.w && next.z - here.z > 1 && !eye);
		if (glow && !is_marked && here.w == 0 && marked(p + steps[i], next)) {
			halo = 1.0;
		}
	}
	// A thin lit rim on the side that faces the sun.
	if (!outline && !line && !eye && light >= 2 && light <= 3 && nearest(p + ivec2(-1, -2)).x == 0) {
		light = 3;
	}
	if (is_marked) {
		material = MARK;
	}
	int row = outline ? 5 : (line ? 4 : light);
	vec3 color = texelFetch(palette, ivec2(material * 8 + here.y / 32, row), 0).rgb;
	if (glow && !outline) {
		vec3 shine = texelFetch(palette, ivec2(MARK * 8 + 7, 2), 0).rgb;
		float pulse = floor((0.5 + 0.5 * sin(TIME * 2.2)) * 3.0) / 3.0;
		if (is_marked) {
			color = mix(color, min(shine + 0.18, vec3(1.0)), 0.15 + 0.35 * pulse);
		} else if (material == SKIN || material == 2) {
			color = mix(color, shine, halo * (0.22 + 0.16 * pulse));
		}
	}
	COLOR = vec4(mix(color, vec3(1.0, 0.99, 0.92), flash), 1.0);
}
