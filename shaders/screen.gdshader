shader_type canvas_item;
// Shows the 3D picture on the screen and smooths the stair steps along edges (FXAA).

uniform sampler2D picture : filter_linear, repeat_disable;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(picture, 0));
	vec3 here = texture(picture, UV).rgb;
	float nw = luma(texture(picture, UV + vec2(-0.5, -0.5) * px).rgb);
	float ne = luma(texture(picture, UV + vec2(0.5, -0.5) * px).rgb);
	float sw = luma(texture(picture, UV + vec2(-0.5, 0.5) * px).rgb);
	float se = luma(texture(picture, UV + vec2(0.5, 0.5) * px).rgb);
	float m = luma(here);
	float low = min(m, min(min(nw, ne), min(sw, se)));
	float high = max(m, max(max(nw, ne), max(sw, se)));
	vec2 way = vec2((sw + se) - (nw + ne), (nw + sw) - (ne + se));
	float least = max((nw + ne + sw + se) * 0.03, 0.008);
	way = clamp(way / (min(abs(way.x), abs(way.y)) + least), vec2(-6.0), vec2(6.0)) * px;
	vec3 near = 0.5 * (texture(picture, UV - way / 6.0).rgb + texture(picture, UV + way / 6.0).rgb);
	vec3 wide = 0.5 * near + 0.25 * (texture(picture, UV - way * 0.5).rgb + texture(picture, UV + way * 0.5).rgb);
	float l = luma(wide);
	COLOR = vec4(l < low || l > high ? near : wide, 1.0);
}
