// Metrisches Bezugssystem entlang der neun Garagentore. Vorflächen und
// Fahrgasse teilen sich die Naht der querenden Leitungsreparatur.
vec2 hof_meter(vec2 welt) {
	vec2 d = welt - vec2(-1645.58,-36.98);
	return vec2(dot(d,vec2(0.96815,-0.25039)),dot(d,vec2(0.25039,0.96815)));
}

float hof_hash(vec2 p) {
	vec3 h = fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float hof_korn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hof_hash(i),hof_hash(i+vec2(1,0)),f.x),
		mix(hof_hash(i+vec2(0,1)),hof_hash(i+1.0),f.x),f.y);
}

float hof_rechteck(vec2 p,vec2 halb) {
	vec2 q = abs(p)-halb;
	return length(max(q,vec2(0)))+min(max(q.x,q.y),0.0);
}

vec3 hof_asphalt(vec2 p,bool vorflaeche) {
	float aa = clamp(length(fwidth(p))*0.7,0.009,0.18);
	float grob = hof_korn(p*1.4);
	float splitt = hof_korn(p*30.0);
	float korn = mix(splitt,0.5,smoothstep(0.018,0.10,aa));
	vec3 alt = (vorflaeche ? vec3(0.231,0.214,0.190) : vec3(0.155,0.149,0.142))
		*(0.81+0.17*grob+0.19*korn);
	// Ein schräg gesägter Graben, ein älterer Belagswechsel vor den Toren
	// und ein kleiner, unregelmäßig ausgebesserter Ausbruch in der Fahrspur.
	float graben = hof_rechteck(vec2(p.x-6.3-p.y*0.31,p.y-4.25),vec2(0.52,3.74));
	float feld = hof_rechteck(vec2(p.x-18.2,p.y-2.2+(p.x-18.2)*0.055),vec2(2.62,1.13));
	float insel = (length((p-vec2(16.8,5.35))*vec2(0.68,1.55))-0.91)+(grob-0.5)*0.30;
	float naht = min(graben,min(feld,insel))+(hof_korn(p*9.0)-0.5)*0.061;
	float frisch = 1.0-smoothstep(-aa,aa,naht);
	vec3 flick = (feld<graben && feld<insel ? vec3(0.158,0.147,0.134) : vec3(0.094,0.093,0.090))
		*(0.82+0.12*grob+0.23*korn);
	vec3 ton = mix(alt,flick,frisch);
	float bitumen = 1.0-smoothstep(0.014,0.035+aa,abs(naht));
	ton *= 1.0-bitumen*0.42;
	// Eine auslaufende Haarfuge am alten Feld. Länge und Kantenbreite in Metern.
	float verlauf = 4.3+0.055*(p.x-14.0)+0.21*sin(p.x*1.9)+0.12*(hof_korn(p*2.8)-0.5);
	float riss = (1.0-smoothstep(0.006,0.016+aa,abs(p.y-verlauf)))
		*smoothstep(10.8,11.5,p.x)*(1.0-smoothstep(16.0,16.7,p.x));
	ton *= 1.0-riss*(1.0-frisch)*0.51;
	float rand = vorflaeche ? min(abs(p.y-0.55),abs(p.y-3.1)) : abs(p.y-3.1);
	float kiesnest = hof_korn(vec2(p.x*0.88,p.y*2.6));
	float abrieb = (1.0-smoothstep(0.025,0.06+0.40*kiesnest,rand))*(0.18+0.78*kiesnest);
	return mix(ton,vec3(0.279,0.253,0.205)*(0.69+0.59*korn),abrieb*(1.0-frisch));
}
