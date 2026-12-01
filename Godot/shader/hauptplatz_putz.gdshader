shader_type spatial;

uniform vec4 farbe : source_color = vec4(0.8, 0.75, 0.67, 1.0);
varying vec3 punkt;

float korn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 t = fract(sin(vec4(dot(i, vec2(21.7, 63.8)), dot(i + vec2(1, 0), vec2(21.7, 63.8)),
		dot(i + vec2(0, 1), vec2(21.7, 63.8)), dot(i + vec2(1, 1), vec2(21.7, 63.8)))) * 4721.51);
	return mix(mix(t.x, t.y, f.x), mix(t.z, t.w, f.x), f.y);
}

void vertex() {
	punkt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(punkt.x * 0.61 + punkt.z * 0.79, punkt.y);
	float alter = korn(p * vec2(1.9, 0.65));
	float struktur = korn(p * 43.0);
	float abstand = length(VERTEX);
	struktur = mix(struktur, 0.5, smoothstep(12.0, 32.0, abstand));
	ALBEDO = farbe.rgb * (0.94 + 0.10 * alter + 0.08 * (struktur - 0.5));
	ROUGHNESS = 0.89;
}
