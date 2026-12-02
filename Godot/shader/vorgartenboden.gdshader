shader_type spatial;
render_mode cull_disabled;
varying vec2 meter;

void vertex() {
	meter = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float zufall(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void fragment() {
	vec2 p = vec2(meter.x + meter.y * 0.34, meter.y - meter.x * 0.34);
	vec2 zelle = floor(p * 32.0);
	vec2 innen = fract(p * 32.0) - 0.5;
	float samen = zufall(zelle);
	innen -= (vec2(samen, zufall(zelle.yx)) - 0.5) * 0.30;
	float aa = clamp(length(fwidth(p)) * 16.0, 0.025, 0.5);
	float korn = 1.0 - smoothstep(0.33-aa, 0.33+aa, length(innen * vec2(0.82,1.13)));
	float detail = clamp(1.0 - length(fwidth(p))*16.0, 0.0, 1.0);
	vec3 erde = mix(vec3(0.12,0.079,0.050), vec3(0.21,0.142,0.082), 0.27 + (korn * samen - 0.18)*detail);
	vec3 kies = mix(vec3(0.27,0.24,0.19),vec3(0.53,0.49,0.40), 0.35 + (korn*(0.6+samen*0.4)-0.30)*detail);
	ALBEDO = mix(erde,kies,COLOR.r);
	ROUGHNESS = 0.94;
}
