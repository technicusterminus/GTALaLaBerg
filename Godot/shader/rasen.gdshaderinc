// Rasen und Wiese, gemeinsam fuer shader/stadt.gdshader und shader/stadtrand.gdshader.
// Alles aus der Weltlage, keine Textur: Ein echter Rasen ist nie eine Farbe. Grossflaechig
// sattere und trockenere Partien, in gepflegten Flaechen Maehstreifen (Richtung je Flaeche),
// Klee- und Moosflecken, ausgetretene Stellen, nah am Auge Gaensebluemchen und Loewenzahn.
// Benoetigt hash21() und wert() aus dem einbindenden Shader.

float rasen_flecken(vec2 p, float groesse) {
	return wert(p / groesse) * 0.6 + wert(p / (groesse * 0.43) + vec2(3.7, 1.9)) * 0.4;
}

vec3 rasen(vec3 c, vec2 p, float abstand) {
	// Grossflaechig: satt-blaugruen bis trocken-gelblich.
	float gross = rasen_flecken(p, 38.0);
	vec3 satt = c * vec3(0.86, 1.02, 0.92);
	vec3 trocken = mix(c, vec3(0.33, 0.285, 0.145), 0.58);
	// Trockene Kuppen und feuchtere Senken laufen über die Materialgrenzen hinweg.
	float mosaik = wert(p*0.68+gross);
	c = mix(satt*vec3(0.79,1.04,0.93), trocken, smoothstep(0.39,0.77,gross+0.19*(mosaik-0.5)));
	c *= 0.84 + 0.30 * rasen_flecken(p + vec2(11.0, 5.0), 9.0);

	// Maehstreifen: je 60-m-Feld gemaeht oder nicht, Richtung zufaellig.
	vec2 feld = floor(p / 60.0);
	float gemaeht = step(0.45, hash21(feld + vec2(4.0, 9.0)));
	float w = hash21(feld + vec2(1.0, 2.0)) * 3.14159;
	float entlang = dot(p, vec2(cos(w), sin(w)));
	float streifen = smoothstep(-0.45,0.45,sin(entlang*2.244+gross));
	float nah_streifen = 1.0 - smoothstep(60.0, 140.0, abstand);
	c *= 1.0 + (streifen - 0.5) * 0.10 * gemaeht * nah_streifen;

	// Klee und Moos: dunklere, rundliche Flecken.
	float klee = smoothstep(0.68, 0.80, wert(p / 1.7 + vec2(7.0, 2.0)));
	c = mix(c, c * vec3(0.72, 0.86, 0.70), klee * 0.6);

	// Ausgetretene Stellen und Trampelpfade: erdig.
	float erde = smoothstep(0.74, 0.88, rasen_flecken(p + vec2(41.0, 17.0), 6.0));
	c = mix(c, vec3(0.235, 0.180, 0.115) * (0.8 + 0.4 * wert(p * 3.3)), erde * 0.80);

	// Feines Halmrauschen, in der Ferne geglaettet.
	if (abstand>70.0) { return c; }
	float nah = 1.0 - smoothstep(25.0, 70.0, abstand);
#ifdef FOTOBODEN
	// Fotografierte Halme, Klee und altes Laub; trockene Stellen zeigen Altgras.
	float duerr = smoothstep(1.42,1.08,c.g/max(c.r,0.001));
	vec3 foto = fotokorn(p,FOTO_WIESE,2.0);
	if (duerr>0.02) { foto = mix(foto,fotokorn(p,FOTO_TROCKEN,2.0),duerr); }
	c *= mix(vec3(1.0),foto,nah*0.92);
#else
	c *= 1.0 + (wert(p * 9.0) - 0.5) * 0.32 * nah;
	// Kurze Büschel in zwei Wuchsrichtungen. Die Projektion bleibt an
	// der Wiese verankert, nur die räumlich auflösbaren Halme zeichnen.
	if (abstand < 18.0) {
		vec2 q = mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*p;
		float halm = wert(q*vec2(51.0,17.0)+gross);
		float halm_quer = wert(q.yx*vec2(32.0,12.0)-halm);
		c *= 1.0+(halm*0.58+halm_quer*0.42-0.55)*0.84*(1.0-smoothstep(5.0,18.0,abstand));
	}
#endif

	// Inseln von trockenem Altgras mit weichen, ausgefransten Rändern.
	float stroh = smoothstep(0.54,0.76,wert(p*0.59+gross)*0.64+wert(p*2.3)*0.36);
	c = mix(c,vec3(0.235,0.197,0.079),stroh*nah*0.47);
	if (abstand>=22.0) { return c; }

	// Bluemchen: in manchen Flaechen dicht, sonst vereinzelt. Nur in der Naehe (sonst flimmert es).
	float bluehen = smoothstep(0.35, 0.75, wert(p / 14.0 + vec2(2.0, 8.0))) * (1.0 - erde);
	vec2 zelle = floor(p / 0.22);
	vec2 in_zelle = fract(p / 0.22) - 0.5;
	float h = hash21(zelle);
	float punkt = 1.0 - smoothstep(0.10, 0.18, length(in_zelle - (vec2(hash21(zelle + 3.1), hash21(zelle + 7.3)) - 0.5) * 0.5));
	float bluete = punkt * step(1.0 - 0.05 * bluehen, h) * (1.0 - smoothstep(8.0, 22.0, abstand));
	vec3 farbe_bluete = h > 0.985 ? vec3(0.95, 0.80, 0.10) : vec3(0.95, 0.94, 0.90);
	c = mix(c, farbe_bluete, bluete);
	return c;
}


// Im Flächenraster kam die gesamte Altstadt als versiegelter Platz an.
// Das DOP40 liefert hier den Grünanteil (2,5 m/Pixel), nicht die Bodenfarbe:
// Dächer, parkende Autos und fotografierte Schatten bleiben aus dem Material.
uniform sampler2D stadtgruen : hint_default_black, filter_linear_mipmap, repeat_disable;
float gruenanteil(vec2 p) {
	vec2 uv = (p+vec2(3000.0,2500.0))/5000.0;
	if (any(lessThan(uv,vec2(0.0))) || any(greaterThan(uv,vec2(1.0)))) { return 0.0; }
	return smoothstep(0.26,0.80,texture(stadtgruen,uv).r);
}

// Die Klassengrenze im Export folgt ganzen Dreiecken. Wiese und verdichtete
// Randstreifen deshalb in beiden Geländearten aus derselben Weltposition bilden.
vec3 boeschungsboden(vec2 p, float abstand) {
	float gruen = gruenanteil(p);
	vec3 gras = rasen(vec3(0.105,0.158,0.058)*mix(0.90,1.12,gruen),p,abstand);
	float tritt = (1.0-smoothstep(0.02,0.72,gruen)) * (0.32+0.44*wert(p*0.68));
	return mix(gras,vec3(0.146,0.123,0.079)*(0.81+0.36*wert(p*4.6)),tritt);
}

// Abgeriebene Zuschläge und offene Fugen in Weltmetern. Nur im Nahbereich.
void nutzung(inout vec3 c, inout float rau, vec3 p, vec3 wn, float d, bool strasse) {
	if (d>47.0) {return;}
	float nah = 1.0-smoothstep(18.0,47.0,d);
	bool senkrecht = abs(wn.y)<0.48;
	vec2 uv = senkrecht ? vec2(dot(p.xz,normalize(vec2(-wn.z,wn.x))),p.y) : p.xz;
	float korn = hash21(floor(uv*94.0))-0.5;
	float grob = wert(uv*1.72);
	float staub = wert(uv*0.36+grob);
	float fein = 1.0-smoothstep(0.007,0.032,length(fwidth(uv)));
	if (strasse) {
		// Unterbrochene, feine Ausbrüche im Übergang von alt zu neu.
		float naht = staub+0.032*(wert(uv*18.0)-0.5);
		float breite = max(0.002,fwidth(naht));
		float riss = (1.0-smoothstep(0.001,0.003+breite,abs(naht-0.49)))
				*smoothstep(0.53,0.73,grob)*min(1.0,0.006/breite);
		c *= 1.0+nah*(0.16*(staub-0.5)+0.31*fein*korn-0.46*riss);
		c += vec3(0.034,0.026,0.018)*nah*smoothstep(0.71,0.93,staub);
		rau -= 0.11*nah*smoothstep(0.2,0.78,grob);
	} else {
		float kalk = 0.18*(grob-0.5)+0.19*(staub-0.5)+0.21*korn*fein;
		if (senkrecht) {
			float f = abs(fract(uv.x*0.94)-0.5);
			float fuge = 1.0-smoothstep(0.004,0.012+fwidth(uv.x),f);
			kalk -= 0.12+0.38*fuge*min(1.0,0.025/max(0.001,fwidth(uv.x)));
		}
		c *= 1.0+nah*kalk;
		c = mix(c,vec3(0.172,0.160,0.142),nah*0.22*smoothstep(0.60,0.91,staub));
	}
}
