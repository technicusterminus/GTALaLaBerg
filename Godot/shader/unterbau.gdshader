shader_type spatial;
// Gemauerter Unterbau unter Häusern am Hang: Bruchstein in Lagen, oben ein Betonbalken.
// UV: Lauf entlang der Wand in Metern, Abstand zur Oberkante in Metern.
render_mode cull_disabled;
#include "res://shader/naesse.gdshaderinc"
varying vec3 welt;
varying vec3 wn;

void vertex() {
	welt = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wn = NORMAL;
}

void fragment() {
	vec2 fw = max(fwidth(UV),vec2(0.0005));
	float fleck = _n_wert(vec2(UV.x*0.37,welt.y*0.42));
	float nah = 1.0-smoothstep(0.05,0.16,max(fw.x,fw.y));
	vec2 z = vec2(UV.x/0.74,welt.y/0.36);
	float reihe = floor(z.y);
	z.x += 0.5*mod(reihe,2.0)+0.45*_n_hash(vec2(reihe,3.0));
	vec2 k = min(fract(z),1.0-fract(z))*vec2(0.74,0.36);
	float fuge = 0.0;
	float fein = 0.5;
	if (nah > 0.0) {
		fein = _n_wert(vec2(UV.x,welt.y)*6.0);
		fuge = (1.0-smoothstep(0.012,0.026+fw.y,min(k.x,k.y)-fein*0.018))*nah;
	}
	float ton = mix(0.5,_n_hash(floor(z)),nah);
	vec3 c = mix(vec3(0.225,0.210,0.180),vec3(0.350,0.330,0.285),ton)*(0.80+0.34*fleck);
	c = mix(c,vec3(0.130,0.122,0.106),fuge*0.75);
	float balken = 1.0-smoothstep(0.42,0.42+fw.y,UV.y);
	c = mix(c,vec3(0.300,0.292,0.272)*(0.85+0.2*fleck),balken);
	// Regenläufer unter dem Balken, nach unten auslaufend. Moos in den Fugen und am feuchten Fuß.
	if (UV.y < 9.0) {
		float lauf = _n_wert(vec2(UV.x*3.4,UV.y*0.16));
		c *= 1.0-0.34*smoothstep(0.50,0.85,lauf)*(1.0-smoothstep(1.0,9.0,UV.y));
	}
	float moos = fleck*0.50+_n_wert(vec2(UV.x,welt.y)*1.3)*0.28+fein*0.22;
	c = mix(c,vec3(0.105,0.118,0.062),smoothstep(0.50,0.72,moos+0.10*fuge)*0.55*(1.0-balken));
	float rau = 0.95;
	float spek = 0.2;
	nass(c,rau,spek,welt,wn);
	ALBEDO = c;
	ROUGHNESS = rau;
	SPECULAR = spek;
}
