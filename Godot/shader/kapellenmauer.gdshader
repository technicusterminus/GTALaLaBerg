shader_type spatial;

varying vec3 welt;

float streu(vec2 punkt) {
	return fract(sin(dot(punkt, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 lage = vec2(dot(welt.xz, vec2(0.90,-0.44)) / 0.29, welt.y / 0.097);
	lage.x += 0.5 * mod(floor(lage.y), 2.0);
	vec2 r = min(fract(lage), 1.0 - fract(lage));
	float fuge = min(smoothstep(0.025, 0.067, r.x), smoothstep(0.025, 0.087, r.y));
	vec3 ziegel = mix(vec3(0.18,0.093,0.058), vec3(0.35,0.29,0.23), streu(floor(lage)));
	float korn = 0.87 + 0.22 * streu(floor(welt.xz * 61.0 + welt.y * 38.0));
	ALBEDO = mix(vec3(0.26,0.24,0.20), ziegel, fuge) * korn;
	ROUGHNESS = 0.91;
}
