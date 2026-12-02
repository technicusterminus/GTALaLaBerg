shader_type spatial;
render_mode cull_disabled;

varying vec3 ort;

float zufall(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float rauschen(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	vec2 a = mix(vec2(zufall(i), zufall(i + vec3(0,1,0))),
		vec2(zufall(i + vec3(1,0,0)), zufall(i + vec3(1,1,0))), f.x);
	i.z += 1.0;
	vec2 b = mix(vec2(zufall(i), zufall(i + vec3(0,1,0))),
		vec2(zufall(i + vec3(1,0,0)), zufall(i + vec3(1,1,0))), f.x);
	return mix(mix(a.x, a.y, f.y), mix(b.x, b.y, f.y), f.z);
}

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	float zweig = rauschen(ort * vec3(7.0,3.8,7.0));
	vec3 p = ort * vec3(30.0,18.0,30.0);
	p.y += p.x * 0.42;
	float detail = 1.0 - smoothstep(0.22,1.0,length(fwidth(p)));
	float blatt = mix(0.5,rauschen(p),detail);
	ALBEDO = mix(vec3(0.047,0.083,0.027),vec3(0.22,0.32,0.080),
		smoothstep(0.22,0.81,0.46 * zweig + 0.54 * blatt));
	ROUGHNESS = 0.89;
}
