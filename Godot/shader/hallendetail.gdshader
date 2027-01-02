shader_type spatial;
// Bauteile an Hallenwänden: Betonsockel, Dachkante, Stütze, Sektionaltor, Stahltür, Fensterband.
// art wählt das Bauteil. Die Netze sind Einheitsformen, Profile und Fugen rechnen in echten Metern.
#include "res://shader/naesse.gdshaderinc"
uniform int art = 0;      // 0 Sockel, 1 Attika, 2 Stütze, 3 Tor, 4 Tür, 5 Lichtband, 6 Mauerkrone
varying vec3 meter;       // x quer ab Mitte, y ab Unterkante, z nach außen
varying flat vec2 masse;  // Breite, Höhe
varying vec3 welt;
varying vec3 wn;
varying flat float los;

float linie(float d, float halb, float px) {
	return (1.0-smoothstep(halb,halb+px,abs(d)))*min(1.0,halb*2.0/px+0.15);
}

void vertex() {
	masse = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	meter = VERTEX*vec3(masse,1.0);
	welt = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX)*(NORMAL/vec3(masse*masse,1.0)));
	NORMAL = normalize(NORMAL/vec3(masse*masse,1.0));
	los = _n_hash(floor(MODEL_MATRIX[3].xz*2.0));
}

void fragment() {
	float px = max(fwidth(meter.x),0.001);
	float py = max(fwidth(meter.y),0.001);
	float fleck = _n_wert(vec2(dot(welt.xz,vec2(0.71))*1.3,welt.y*1.1));
	float korn = mix(_n_wert(vec2(dot(welt.xz,vec2(0.71)),welt.y)*31.0),0.5,smoothstep(0.02,0.08,px));
	vec3 c = vec3(0.3);
	float rau = 0.8;
	float spek = 0.35;
	bool vorn = wn.y < 0.5;
	if (art == 0) {
		c = vec3(0.270,0.262,0.243)*(0.80+0.24*fleck+0.16*korn);
		// Spritzwasser und Algen am Fuß.
		c = mix(c,vec3(0.105,0.108,0.078),(1.0-smoothstep(0.0,0.26+0.2*fleck,meter.y))*0.62);
		rau = 0.93;
	} else if (art == 1) {
		c = vec3(0.112,0.117,0.123)*(0.92+0.14*fleck);
		float naht = abs(fract(meter.x/3.0+0.5)-0.5)*3.0;
		c *= 1.0-0.45*linie(naht,0.006,px);
		c = mix(c,c*0.55,1.0-smoothstep(0.0,0.03+py,meter.y));
		rau = 0.42;
		spek = 0.5;
	} else if (art == 2) {
		c = vec3(0.205,0.212,0.216)*(0.90+0.16*fleck);
		c = mix(c,vec3(0.17,0.090,0.052),smoothstep(0.62,0.80,fleck)*(1.0-smoothstep(0.1,1.1,meter.y))*0.7);
		rau = 0.55;
	} else if (art == 3) {
		// Sektionaltor: Paneele von 50 cm, in Augenhöhe eine Reihe Sichtfenster.
		vec3 lack = los < 0.42 ? vec3(0.50,0.51,0.51) : los < 0.66 ? vec3(0.070,0.128,0.235) : los < 0.84 ? vec3(0.150,0.158,0.165) : vec3(0.245,0.062,0.052);
		float reihe = floor(meter.y/0.5);
		float fuge = abs(fract(meter.y/0.5+0.5)-0.5)*0.5;
		float sicke = abs(fract(meter.y/0.125+0.5)-0.5)*0.125;
		c = lack*(0.90+0.12*fleck);
		c *= 1.0-0.16*linie(sicke,0.008,py)*(1.0-smoothstep(0.02,0.07,py));
		c *= 1.0-0.55*linie(fuge,0.007,py);
		rau = 0.46;
		vec2 f = vec2(fract((meter.x+masse.x*0.5)/0.9)-0.5,fract(meter.y/0.5)-0.5)*vec2(0.9,0.5);
		if (reihe == 3.0) {
			vec2 r = abs(f)-vec2(0.31,0.14);
			float rahmen = 1.0-smoothstep(0.0,max(px,py),max(r.x,r.y)-0.03);
			float glas = 1.0-smoothstep(0.0,max(px,py),max(r.x,r.y));
			c = mix(c,vec3(0.045),rahmen);
			c = mix(c,vec3(0.050,0.066,0.074)+0.05*f.y,glas);
			rau = mix(rau,0.08,glas);
			spek = mix(spek,0.6,glas);
			EMISSION = vec3(0.85,0.90,1.0)*glas*nacht*0.55*step(0.45,los);
		}
		// Laibung aus Kantprofilen, Dichtlippe und Reifenspuren am Boden.
		float rand = min(masse.x*0.5-abs(meter.x),masse.y-meter.y);
		c = mix(c,vec3(0.082,0.086,0.090),1.0-smoothstep(0.13,0.13+px,rand));
		c = mix(c,vec3(0.030),1.0-smoothstep(0.045,0.045+py,meter.y));
		c *= 1.0-0.30*(1.0-smoothstep(0.05,0.75,meter.y))*fleck;
	} else if (art == 4) {
		c = (los < 0.5 ? vec3(0.225,0.232,0.236) : vec3(0.072,0.135,0.100))*(0.92+0.13*fleck);
		float rand = min(masse.x*0.5-abs(meter.x),masse.y-meter.y);
		c = mix(c,vec3(0.098),1.0-smoothstep(0.055,0.055+px,rand));
		c *= 1.0-0.6*linie(rand-0.06,0.004,px);
		vec2 griff = abs(meter.xy-vec2(0.34,1.05));
		float druecker = step(griff.x,0.065)*step(griff.y,0.013)+step(abs(meter.x-0.385),0.02)*step(griff.y,0.11);
		c = mix(c,vec3(0.42),min(druecker,1.0)*(1.0-smoothstep(0.02,0.06,px)));
		rau = 0.50;
	} else if (art == 6) {
		// Biberschwanz in vier Reihen, Firstziegel, darunter das Traufbrett.
		float lauf = (0.30-meter.z)/0.56*0.78;
		vec2 zf = vec2((meter.x+los*3.0)/0.18,lauf/0.165);
		zf.x += 0.5*mod(floor(zf.y),2.0);
		float ton = _n_hash(floor(zf)+floor(MODEL_MATRIX[3].xz));
		float grob = smoothstep(0.03,0.09,px);
		float fuge = 1.0-smoothstep(0.0,0.05+px*4.0,min(fract(zf.x),1.0-fract(zf.x)));
		float kante = 1.0-smoothstep(0.0,0.16,fract(zf.y));
		c = mix(vec3(0.225,0.085,0.050),vec3(0.330,0.150,0.092),mix(ton,0.5,grob));
		c *= 1.0-(1.0-grob)*0.5*max(fuge,kante);
		c = mix(c,vec3(0.088,0.094,0.052),smoothstep(0.52,0.78,fleck)*0.6);
		c = mix(c,vec3(0.27,0.115,0.072)*(0.8+0.3*fleck),smoothstep(0.64,0.66,lauf));
		if (wn.y < 0.3) { c = vec3(0.105,0.082,0.060)*(0.8+0.3*korn); }
		vorn = true;
		rau = 0.88;
	} else {
		// Fensterband: Aluprofile alle 1,2 m, dahinter dunkle Halle, nachts Neonlicht.
		float teilung = masse.x/max(1.0,round(masse.x/1.2));
		float pf = abs(fract((meter.x+masse.x*0.5)/teilung+0.5)-0.5)*teilung;
		float rand = min(meter.y,masse.y-meter.y);
		float glas = smoothstep(0.028,0.028+px,pf)*smoothstep(0.045,0.045+py,rand);
		float feld = _n_hash(vec2(floor((meter.x+masse.x*0.5)/teilung),los*91.0));
		vec3 scheibe = mix(vec3(0.040,0.054,0.062),vec3(0.135,0.158,0.168),clamp(meter.y/masse.y,0.0,1.0)*0.6+0.3*feld);
		scheibe = mix(scheibe,scheibe*1.6+0.02,0.25*fleck);
		c = mix(vec3(0.36,0.365,0.37)*(0.9+0.12*fleck),scheibe,glas);
		rau = mix(0.45,0.10+0.10*fleck,glas);
		spek = mix(0.4,0.6,glas);
		EMISSION = vec3(0.86,0.92,1.0)*glas*nacht*(los<0.55 ? 0.62 : 0.05)*(0.7+0.3*feld);
	}
	if (!vorn) { c *= 0.9; }
	nass(c,rau,spek,welt,wn);
	ALBEDO = c;
	ROUGHNESS = rau;
	SPECULAR = spek;
	METALLIC = 0.0;
}
