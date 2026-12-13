shader_type spatial;
render_mode cull_disabled;
global uniform float naesse;
uniform vec4 fahrzeug = vec4(-7.34,-9.88,0.97633,-0.21628);
varying vec3 ort;

void vertex() {
	ort = VERTEX;
}

float korn(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031,0.11369,0.13787));
	a += dot(a, a.yzx + 19.19);
	return fract((a.x+a.y)*a.z);
}

float wolke(vec2 p) {
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	vec2 i = floor(p);
	return mix(mix(korn(i),korn(i+vec2(1,0)),f.x),mix(korn(i+vec2(0,1)),korn(i+vec2(1)),f.x),f.y);
}

void fragment() {
	float art = UV2.x;
	bool bord = art > 2.5;
	bool rinne = art > 1.5 && !bord;
	bool spur = art > 0.5 && art < 1.5;
	vec2 mass = bord ? vec2(0.91,1.0) : (rinne ? vec2(0.16,0.19) :
		(spur ? vec2(0.215,0.138) : vec2(0.44,0.296)));
	vec2 p = (bord || rinne) ? UV : ort.xz;
	if (rinne) { p.y -= UV.y<6.0 ? 4.67 : 9.04; }
	vec2 feld = p/mass;
	if (spur || art<0.5) { feld.x += mod(floor(feld.y),2.0)*0.5; }
	vec2 rand = (0.5-abs(fract(feld)-0.5))*mass;
	float kante = bord ? rand.x : min(rand.x,rand.y);
	float pixel = max(0.0004,0.38*length(fwidth(ort)));
	float fuge = (1.0-smoothstep(0.002-pixel,0.005+pixel,kante))*min(1.0,0.016/pixel);
	vec3 ton = bord ? vec3(0.41,0.402,0.375) : (rinne ? vec3(0.147,0.14,0.127) :
		(spur ? vec3(0.155,0.15,0.14) : vec3(0.319,0.30,0.265)));
	float stein = korn(floor(feld));
	float kies = wolke(ort.xz*123.0 + ort.y*83.0)-0.5;
	float patina = wolke(ort.xz*1.15);
	float nah = 1.0-smoothstep(0.003,0.023,pixel);
	ton *= 0.77 + 0.28*stein + 0.18*patina + kies*nah*0.46;
	ton *= 1.0 - fuge*0.67;
	float rad = abs(abs(UV.y-6.95)-0.85);
	if (spur) { ton *= 0.85 + 0.15*smoothstep(0.025,0.37,rad); }
	if (rinne) { ton *= 0.72+0.25*patina; }
	// Die Aufstandsfläche folgt dem Fahrzeug.
	vec2 d = ort.xz - fahrzeug.xy;
	vec2 wagen = abs(vec2(dot(d,fahrzeug.zw),dot(d,vec2(-fahrzeug.w,fahrzeug.z))));
	float schatten = (1.0-smoothstep(2.49,3.25,wagen.x))*(1.0-smoothstep(0.71,1.29,wagen.y));
	ton *= 1.0 - schatten*0.49;
	ton *= 0.77 + 0.23*smoothstep(2.92,3.42,distance(ort.xz,vec2(-8.84,-16.65)));
	ALBEDO = ton * (1.0 - naesse*0.29);
	ROUGHNESS = mix(0.84+0.08*stein,0.41,naesse);
	SPECULAR = 0.28 + 0.15*naesse;
	float relief = (kies*0.0009 - fuge*0.0025) * nah;
	NORMAL = normalize(NORMAL - vec3(dFdx(relief),dFdy(relief),0.0)/pixel*0.24);
}
