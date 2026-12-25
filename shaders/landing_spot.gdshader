shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;

void fragment() {
	if (length(UV - 0.5) > 0.48 || mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) > 0.5) {
		discard;
	}
	ALBEDO = vec3(0.10, 0.07, 0.22);
}
