float zimmerkasten(vec2 p, vec2 mitte, vec2 halb) {
	vec2 d = abs(p-mitte) - halb;
	float aa = max(0.003, max(fwidth(p.x),fwidth(p.y)));
	return 1.0 - smoothstep(-aa,aa,max(d.x,d.y));
}

// Kontur des gegenüberliegenden Straßenzugs auf einer virtuellen Ebene.
// Weltkoordinaten halten die Reflexion über benachbarte Scheiben zusammen.
void strassenreflex(vec3 scheibenort, vec3 normal_welt, vec3 blickstrahl, float nachtwert,
		inout vec3 innenfarbe, inout vec3 lichtfarbe) {
	vec3 ray = reflect(blickstrahl,normal_welt);
	float winkel = clamp(dot(ray,normal_welt),0.24,1.0);
	vec2 quer = vec2(normal_welt.z,-normal_welt.x);
	float lage = dot(scheibenort.xz,quer)+dot(ray.xz,quer)*13.0/winkel;
	float profil = 0.25 + 0.084*abs(fract(lage*0.069)*2.0-1.0);
	float gruen = 0.21 + 0.105*sin(lage*0.62)+0.026*sin(lage*2.34);
	float y = ray.y/winkel;
	float himmel = smoothstep(profil-0.032,profil+0.024,y);
	float baum = 1.0-smoothstep(gruen-0.05,gruen+0.038,y);
	vec3 szene = mix(vec3(0.19,0.165,0.145),vec3(0.43,0.63,0.83),himmel);
	szene = mix(szene,vec3(0.056,0.102,0.086),baum);
	float anteil = (0.22+0.43*(1.0-winkel)*(1.0-winkel))*(1.0-nachtwert);
	innenfarbe *= 1.0-anteil*0.84;
	lichtfarbe += szene*anteil;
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
	float bewohnt = smoothstep(0.08+einrichtung*0.72,0.29+einrichtung*0.66,nachtanteil)*step(0.42,stoffwahl);
	vec3 licht = mix(vec3(1.0,0.57,0.26),vec3(0.94,0.79,0.56),einrichtung);
	float lampe_an = geriffelt ? 0.10 : 1.0;
	float lichtfeld = exp(-4.0*length((zimmer-vec2(0.66,0.45))*vec2(0.80,1.0)));
	schein = innen * licht * bewohnt * lampe_an * (0.5+0.56*lichtfeld) * (1.0-reflex);
	schein += vec3(0.066,0.13,0.21)*himmel*(1.0-nachtanteil)*(1.0-0.52*gardine);
	farbe_innen = scheibenfarbe;
}
