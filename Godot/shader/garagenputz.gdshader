shader_type spatial;
uniform sampler2D putz : filter_linear_mipmap, repeat_enable;
varying vec3 ort;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	// Kontinuierliches Korn ueber die Brettgrenzen, feuchte Spritzwasserzone.
	vec2 uv = vec2(ort.x + ort.z, ort.y);
	float korn = texture(putz,uv * 0.76).r;
	float lauf = texture(putz,uv * vec2(1.9,0.13)).r;
	float sockel = 1.0 - smoothstep(27.45,28.16,ort.y + (lauf-0.5)*0.48);
	ALBEDO = COLOR.rgb * (0.71+0.45*korn+0.14*lauf) * mix(vec3(1.0),vec3(0.63,0.66,0.58),sockel);
	ROUGHNESS = 0.86;
}
