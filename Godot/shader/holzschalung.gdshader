shader_type spatial;
varying vec2 meter;

void vertex() {
	vec3 ort = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	meter = vec2(dot(ort.xz,normalize(MODEL_MATRIX[0].xz)),ort.y);
}

float holzton(float i) {
	return fract(sin(mod(i,731.0)*12.9898)*4375.59);
}

void fragment() {
	float u = meter.x * 12.0;
	float aa = max(fwidth(u),0.008);
	float brett = floor(u);
	float rand = min(fract(u),1.0-fract(u));
	float fuge = (1.0-smoothstep(0.023-aa*0.5,0.023+aa*0.5,rand))*(1.0-smoothstep(0.32,0.95,aa));
	float farbton = mix(holzton(brett),0.5,smoothstep(0.30,0.85,aa));
	float faser = sin(u*22.0+sin(meter.y*1.7+brett)*0.85)*exp(-aa*9.0);
	ALBEDO = mix(vec3(0.18,0.166,0.146),vec3(0.35,0.35,0.32),farbton)*(1.0-0.35*fuge+0.036*faser);
	ROUGHNESS = 0.87;
}
