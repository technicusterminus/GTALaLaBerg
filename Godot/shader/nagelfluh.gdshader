shader_type spatial;
// Nagelfluh: runde Kiesel verschiedener Farbe, in graubraunem Bindemittel verbacken.
varying vec3 ort;
varying vec3 richtung;

float zufall(vec3 p) { return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453); }

void vertex() {
	ort = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	richtung = NORMAL;
}

void fragment() {
	vec3 p = ort*17.0;
	vec3 z = floor(p);
	float nah = 9.0;
	float art = 0.0;
	vec3 weg = vec3(0.0);
	for (int x=-1; x<=1; x++) for (int y=-1; y<=1; y++) for (int w=-1; w<=1; w++) {
		vec3 q = z+vec3(float(x),float(y),float(w));
		vec3 m = q+0.2+0.6*vec3(zufall(q),zufall(q+9.0),zufall(q+17.0));
		float r = 0.30+0.32*zufall(q+31.0);
		float d = length(p-m)/r;
		if (d<nah) { nah = d; art = zufall(q+47.0); weg = p-m; }
	}
	float fein = 1.0-smoothstep(0.25,0.9,length(fwidth(p)));
	float kiesel = (1.0-smoothstep(0.82,1.05,nah))*fein;
	vec3 grund = vec3(0.205,0.172,0.142);
	vec3 stein = mix(mix(vec3(0.16,0.15,0.145),vec3(0.36,0.32,0.26),art),vec3(0.27,0.135,0.10),step(0.80,art));
	float oben = 0.5+0.5*(MODEL_MATRIX*vec4(richtung,0.0)).y;
	ALBEDO = mix(grund*(0.85+0.15*zufall(floor(p*4.0))),stein,kiesel)*mix(0.68,1.05,clamp(oben,0.0,1.0));
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*normalize(weg+vec3(0.001))*0.28*kiesel*smoothstep(0.4,0.95,nah));
	ROUGHNESS = mix(0.95,0.72,kiesel);
}
