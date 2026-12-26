shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Draws thin dark outlines over the finished picture, wherever something stands in front of something farther away.

uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 fade = vec2(14.0, 50.0); // the lines get faint between these distances
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float distance_at(ivec2 p, ivec2 size, mat4 unproject) {
	p = clamp(p, ivec2(0), size - 1);
	float z = texelFetch(depth, p, 0).r;
	vec4 v = unproject * vec4((vec2(p) + 0.5) / vec2(size) * 2.0 - 1.0, z * 2.0 - 1.0, 1.0);
	return min(-v.z / v.w, 300.0);
}

void fragment() {
	ivec2 size = textureSize(depth, 0);
	ivec2 p = ivec2(SCREEN_UV * vec2(size));
	vec3 color = texelFetch(screen, p, 0).rgb;
	float here = distance_at(p, size, INV_PROJECTION_MATRIX);
	float jump = 0.0;
	ivec2 steps[2] = {ivec2(1, 0), ivec2(0, 1)};
	for (int i = 0; i < 2; i++) {
		float a = distance_at(p + steps[i], size, INV_PROJECTION_MATRIX) - here;
		float b = distance_at(p - steps[i], size, INV_PROJECTION_MATRIX) - here;
		// on a slope one side is as much nearer as the other is farther: that is no edge
		jump = max(jump, max(a - 2.5 * max(-b, 0.0), b - 2.5 * max(-a, 0.0)));
	}
	float least = 0.12 + here * 0.004;
	if (jump > least && here < 120.0) {
		vec3 ink = color * mix(0.45, 0.16, smoothstep(least * 2.0, least * 6.0, jump)) + vec3(0.010, 0.004, 0.018);
		color = mix(ink, color, clamp(smoothstep(least * 1.6, least, jump) + smoothstep(fade.x, fade.y, here) * 0.85, 0.0, 1.0));
	}
	ALBEDO = color;
}
