shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
// The building grid on the ground: soft tiles where a rock fits, and the squares under the rock in hand.

uniform sampler2D cells : filter_nearest, repeat_disable; // red: 1 where building is possible
uniform vec2 size;       // number of squares
uniform float seen = 0.0;
uniform vec4 spot = vec4(0.0); // first square and size in squares; nothing while the size is 0
uniform vec3 spot_color : source_color = vec3(1.0);

void fragment() {
	vec2 at = UV * size;
	float open = texelFetch(cells, ivec2(at), 0).r;
	vec2 edge = min(fract(at), 1.0 - fract(at));
	float inside = smoothstep(0.02, 0.05, min(edge.x, edge.y));
	vec3 color = vec3(1.0, 0.96, 0.78);
	float alpha = open * mix(0.75, 0.16, inside);
	vec2 off = at - spot.xy;
	if (spot.z > 0.0 && off.x > 0.0 && off.y > 0.0 && off.x < spot.z && off.y < spot.w) {
		vec2 rim = min(off, spot.zw - off);
		color = spot_color;
		alpha = mix(1.0, 0.62, smoothstep(0.06, 0.10, min(rim.x, rim.y)));
	}
	ALBEDO = color;
	ALPHA = alpha * seen;
}
