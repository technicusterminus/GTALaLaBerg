#include "res://shader/strassenspiegel.gdshaderinc"

float zimmerkasten(vec2 p, vec2 mitte, vec2 halb) {
	vec2 d = abs(p-mitte) - halb;
	float aa = max(0.003, max(fwidth(p.x),fwidth(p.y)));
	return 1.0 - smoothstep(-aa,aa,max(d.x,d.y));
}

// Zwei 116-Grad-Aufnahmen aus dem Spiel. Virtuelle Gegenebene in 15 m
// Entfernung. Die Projektion laeuft ueber Fenster und Stockwerke hinweg.
uniform sampler2D glas_altstadt : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D glas_wohnhof : source_color, filter_linear_mipmap, repeat_disable;

vec3 glasumfeld(vec3 reflexpunkt, vec3 richtung, vec3 lot, float winkel) {
	vec2 quer = vec2(lot.z,-lot.x);
	float lauf = dot(reflexpunkt.xz,quer);
	float seite = dot(richtung.xz,quer);
	float hoehe = reflexpunkt.y * 0.06667 + richtung.y/winkel;
	// Hoehenprofil des westlichen Plateaus gegenueber dem Lech.
	float plateau = smoothstep(225.0,580.0,-reflexpunkt.x);
	hoehe -= mix(0.18,1.96,plateau);
	float x = lauf/85.35 + seite/(5.69*winkel);
	// Spiegelwiederholung statt einer Naht beim Wechsel des Ausschnitts.
	vec2 uv = vec2(1.0-abs(mod(x+0.5,2.0)-1.0),0.5-hoehe*0.31243);
	vec3 himmel = mix(vec3(0.09,0.113,0.132),vec3(0.48,0.66,0.86),smoothstep(-0.12,0.54,richtung.y));
	vec3 bild;
	if (reflexpunkt.x < -520.0) {
		bild = texture(glas_wohnhof,uv,0.48).rgb;
	} else {
		bild = texture(glas_altstadt,uv,0.48).rgb;
	}
	float rand = smoothstep(0.37,0.51,abs(uv.y-0.5));
	return mix(bild*vec3(0.86,0.94,1.0),himmel,0.12+0.88*rand);
}

void strassenreflex(vec3 scheibenort, vec3 normal_welt, vec3 blickstrahl, float nachtwert,
		inout vec3 innenfarbe, inout vec3 lichtfarbe) {
	vec3 lot = normalize(normal_welt);
	vec3 ray = reflect(blickstrahl,lot);
	float winkel = clamp(abs(dot(ray,lot)),0.14,1.0);
	vec3 szene = glasumfeld(scheibenort,ray,lot,winkel);
	// Die schräg gespiegelte Gegenfront behält ihren Kontrast.
	float rand = 1.0-winkel;
	float anteil = (0.19+0.73*rand*rand*rand)*(1.0-0.94*nachtwert);
	innenfarbe *= 1.0-anteil;
	lichtfarbe += szene*anteil*(1.0-0.94*strassenspiegel(scheibenort));
}

void wohnraum(vec2 zimmer_uv, vec2 versatz, float frontal, float spiegel_y, float einrichtung,
		bool geriffelt, float nachtanteil, out vec3 farbe_innen, out vec3 schein) {
	vec2 stoff = zimmer_uv - clamp(versatz, vec2(-2.0), vec2(2.0)) * 0.085;
	// Sichtstrahl durch eine Laibung in einen Raum; die erste berührte Fläche
	// kann Rückwand, Decke, Boden oder Seitenwand sein.
	vec2 strahl = -versatz * vec2(0.75,0.64);
	vec2 wandweg = (step(vec2(0.0),strahl)-zimmer_uv) /
		(mix(vec2(-1.0),vec2(1.0),step(vec2(0.0),strahl))*max(abs(strahl),vec2(0.0001)));
	float tiefe = clamp(min(wandweg.x,wandweg.y),0.0,1.0);
	vec2 zimmer = clamp(zimmer_uv + strahl*tiefe,vec2(0.0),vec2(1.0));
	vec3 wand = mix(vec3(0.36, 0.42, 0.40), vec3(0.65, 0.46, 0.29), einrichtung);
	float rueckwand = smoothstep(0.96,1.0,tiefe);
	float seite = 1.0-smoothstep(0.0,0.035,min(zimmer.x,1.0-zimmer.x));
	wand *= mix(0.72+0.17*tiefe,1.0,rueckwand)*(1.0-0.24*seite);
	float boden = 1.0-smoothstep(0.0,0.07,zimmer.y);
	wand = mix(wand,vec3(0.28,0.20,0.13),boden*0.75);
	float lampe = zimmerkasten(zimmer,vec2(0.66,0.27),vec2(0.012,0.16));
	float schirm = zimmerkasten(zimmer,vec2(0.66,0.45),vec2(0.10+(0.52-zimmer.y)*0.27,0.064));
	if (einrichtung < 0.47) {
		wand = mix(wand,vec3(0.24,0.22,0.18),lampe*rueckwand);
		wand = mix(wand,vec3(0.82,0.69,0.51),schirm*rueckwand);
	}
	// Der Stoff sitzt vor den Möbeln. Seitenwahl und Faltenwurf hängen
	// von der Wohnung ab und bleiben beim Vorbeigehen unverändert.
	float stoffwahl = fract(einrichtung*27.19);
	if (stoffwahl>0.54) { stoff.x = 1.0-stoff.x; }
	float gardine = 0.0;
	if (einrichtung < 0.25) {
		float rand = min(stoff.x * (1.0 + einrichtung), 1.0-stoff.x);
		gardine = 1.0 - smoothstep(0.17,0.19,rand+0.095*sin(stoff.y*3.14));
	} else if (einrichtung < 0.44) {
		gardine = 0.84 * (1.0 - smoothstep(0.15,0.19,stoff.x-0.34*stoffwahl+0.08*sin(stoff.y*3.14)));
	} else if (einrichtung < 0.57) {
		gardine = 0.79 * (1.0-smoothstep(0.42,0.44,stoff.y+0.016*cos(stoff.x*53.0)));
	} else if (einrichtung > 0.81) {
		gardine = smoothstep(0.19,0.21,stoff.y-stoffwahl*0.63);
	}
	vec2 brett = zimmer_uv - clamp(versatz,vec2(-2.0),vec2(2.0))*0.055;
	if (einrichtung > 0.54 && einrichtung < 0.79) {
		wand = mix(wand,vec3(0.28,0.19,0.14),zimmerkasten(brett,vec2(0.66,0.15),vec2(0.275,0.020)));
		for (int i=0; i<4; i++) {
			float h = 0.065 + 0.042 * fract(float(i)*0.57+einrichtung);
			vec2 pos = vec2(0.53+float(i)*0.052,0.17+h);
			wand = mix(wand,mix(vec3(0.20,0.30,0.30),vec3(0.48,0.30,0.19),float(i%2)),zimmerkasten(brett,pos,vec2(0.022,h)));
		}
	}
	float falte = einrichtung < 0.81 ? cos(stoff.x * 87.0) * exp(-fwidth(stoff.x) * 50.0) :
		cos(stoff.y * 82.0) * exp(-fwidth(stoff.y) * 50.0);
	vec3 tuch = mix(vec3(0.85,0.82,0.70),vec3(0.74,0.62,0.49),smoothstep(0.26,0.44,einrichtung));
	if (einrichtung>0.81) {
		tuch = mix(vec3(0.39,0.44,0.45),vec3(0.76,0.68,0.54),stoffwahl);
	} else if (stoffwahl<0.25) {
		tuch *= vec3(0.59,0.77,0.86);
	}
	// Hängelampe bzw. seitliches Regal auf halber Raumtiefe.
	// Die Silhouette verschiebt sich vor der Rückwand, hinter der Gardine.
	vec2 vorn = zimmer_uv - clamp(versatz,vec2(-3.0),vec2(3.0))*vec2(0.265,0.217);
	float platz = 0.24+0.5*fract(einrichtung*15.37);
	float birne = 0.0;
	float zarge = zimmerkasten(zimmer,vec2(0.29,0.39),vec2(0.17,0.39));
	float durchgang = zimmerkasten(zimmer,vec2(0.29,0.38),vec2(0.141,0.38));
	wand *= 1.0 - rueckwand*step(0.38,einrichtung)*(0.47*zarge+0.33*durchgang);
	if (einrichtung < 0.61) {
		float kabel = zimmerkasten(vorn,vec2(platz,0.86),vec2(0.006,0.19));
		float stoffschirm = zimmerkasten(vorn,vec2(platz,0.64),vec2(clamp(0.116+(0.64-vorn.y)*0.35,0.06,0.15),0.064));
		birne = zimmerkasten(vorn,vec2(platz,0.581),vec2(0.102,0.015));
		wand *= 1.0-0.76*kabel;
		wand=mix(wand,vec3(0.74,0.51,0.28),stoffschirm);
	} else {
		float schrank = zimmerkasten(vorn,vec2(platz,0.095),vec2(0.29,0.148));
		float topf = zimmerkasten(vorn,vec2(platz-0.08,0.284),vec2(0.057,0.043));
		wand *= 1.0-0.79*max(schrank,topf);
	}
	vec3 innen = mix(wand, tuch * (0.85 + 0.15 * falte), gardine);
	if (geriffelt) {
		float rille = cos(zimmer_uv.x * 77.0) * exp(-fwidth(zimmer_uv.x)*50.0);
		innen = mix(vec3(0.30,0.37,0.35),vec3(0.53,0.57,0.53),zimmer_uv.y) + 0.026*rille;
	}

	// Kontaktverschattung am Sturz und innen an den seitlichen Falzen.
	float randabstand = min(min(zimmer_uv.x,1.0-zimmer_uv.x),1.0-zimmer_uv.y);
	innen *= 0.62+0.38*smoothstep(0.025,0.16,randabstand);
	float himmel = smoothstep(-0.16, 0.27, spiegel_y);
	vec3 glas = mix(vec3(0.19, 0.28, 0.23), vec3(0.53, 0.70, 0.84), himmel);
	float reflex = 0.21 + 0.46 * pow(1.0 - frontal, 2.0);
	// Ein tiefer Raum erhält weniger Tageslicht als der Stoff unmittelbar am Glas.
	vec3 scheibenfarbe = mix(innen * mix(0.32,0.82,gardine), glas*0.63, reflex);
	// Räume gehen mit der Dämmerung zu unterschiedlichen Zeitpunkten an.
	float frei = smoothstep(0.01,0.23,randabstand);
	float tageslicht = himmel*(1.0-nachtanteil)*(1.0-0.52*gardine);
	schein = vec3(0.034,0.056,0.078)*tageslicht*(0.44+0.56*frei);
	farbe_innen = scheibenfarbe*mix(0.68,1.0,frei)*(0.79+0.26*stoffwahl);
	// Unterhalb der frühesten Einschaltzeit ist jede Lampe aus.
	if (nachtanteil <= 0.08) { return; }
	float bewohnt = smoothstep(0.08+einrichtung*0.72,0.29+einrichtung*0.66,nachtanteil)*step(0.42,stoffwahl);
	vec3 licht = mix(vec3(1.0,0.57,0.26),vec3(0.94,0.79,0.56),einrichtung);
	float lampe_an = geriffelt ? 0.10 : 1.0;
	// Verschiedene Lichtfarben, helle Wand hinter dem Schirm und
	// dunkle Seitenflächen statt gleichmäßig leuchtender Rechtecke.
	float art = fract(einrichtung*13.673);
	licht = mix(licht,vec3(0.55,0.73,1.0),smoothstep(0.81,0.92,art)*0.82);
	float lichtfeld = exp(-3.9*length((zimmer-vec2(platz,0.61))*vec2(0.82,1.06)));
	float staerke = mix(0.44,1.27,fract(einrichtung*73.8));
	float streuung = mix(0.49+0.55*rueckwand,0.69,gardine);
	float glutfaden = (1.0-gardine)*birne*1.76;
	schein += licht*bewohnt*lampe_an*(innen*(0.28+1.55*lichtfeld)*streuung*staerke+glutfaden)*(1.0-reflex);
}
