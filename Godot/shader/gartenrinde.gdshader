shader_type spatial;
// Maßstab in Metern entlang des Stamms. Birken haben dunkle Querbänder,
// die älteren Laubbäume längs gerissene, am Fuß bemooste Borke.
uniform bool birke = false;
varying vec3 lokal;
varying vec3 achse;
varying flat float versatz;

float zufall(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float faser(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(zufall(i),zufall(i+vec2(1,0)),f.x),
		mix(zufall(i+vec2(0,1)),zufall(i+1.0),f.x),f.y);
}

void vertex() {
	lokal = VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	achse = NORMAL;
	versatz = fract(dot(MODEL_MATRIX[3].xz,vec2(0.163,0.311)))*35.0;
}

void fragment() {
	float hoehe = lokal.y;
	float nah = 1.0-smoothstep(22.0,54.0,length(VERTEX));
	float u = lokal.x*0.82+lokal.z*0.53+versatz;
	float grund = faser(vec2(u*9.0,hoehe*2.0));
	float fasern = faser(vec2(lokal.z*23.0+grund,lokal.y*5.0+versatz));
	vec2 p = vec2(lokal.x+lokal.z*0.48+versatz,hoehe);
	float riss = faser(p*vec2(63.0,8.0)+vec2(grund*2.2,fasern));
	float fein = faser(p*vec2(135.0,43.0));
	float ton = mix(0.46,0.35*grund+0.18*fasern+0.36*riss+0.11*fein,nah);
	vec3 borke = mix(vec3(0.034,0.021,0.014),vec3(0.235,0.171,0.121),smoothstep(0.24,0.78,ton));
	if (birke) {
		float band = faser(vec2(u*11.0,hoehe*56.0+grund*3.0));
		borke = mix(vec3(0.53,0.50,0.43)*(0.75+0.6*ton),borke*0.48,
			smoothstep(0.65,0.77,band+0.12*(1.0-ton))*nah);
	}
	float moos = (1.0-smoothstep(0.0,0.95,hoehe))*smoothstep(0.24,0.73,grund+0.18*achse.z);
	ALBEDO = mix(borke,vec3(0.066,0.082,0.028)*(0.65+fasern),moos)*mix(0.61,1.0,smoothstep(0.0,0.5,hoehe));
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
