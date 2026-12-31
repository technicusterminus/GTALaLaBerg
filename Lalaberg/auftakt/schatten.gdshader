shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	ALBEDO = vec3(0.055, 0.029, 0.018);
	ALPHA = (1.0 - smoothstep(0.02, 0.49, distance(UV,vec2(0.5)))) * 0.44;
}
