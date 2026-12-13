shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;
global uniform float nacht;
global uniform float naesse;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	float rand = pow(1.0 - abs(dot(n, VIEW)), 3.0);
	// Blickabhängiger Ausschnitt aus der Gegenansicht des Klinikvorplatzes.
	vec2 pos = vec2(0.5 + 0.46 * dot(ray.xz, vec2(0.94, -0.34)), 0.54 - ray.y * 0.61);
	vec3 umfeld = texture(panorama, pos, 1.15).rgb;
	umfeld = mix(umfeld, vec3(0.44,0.60,0.78),smoothstep(0.23,0.67,ray.y));
	EMISSION = umfeld * vec3(0.64,0.83,0.96) * mix(0.54,0.045,nacht);
	ALBEDO = vec3(0.019,0.056,0.074);
	ROUGHNESS = mix(0.13,0.07,naesse);
	SPECULAR = 0.60;
	ALPHA = 0.274 + 0.61 * rand;
}
