// Tiefe der Fassaden: ein Hoehenfeld in Metern, aus dem das Licht seine Richtung bekommt.
// Jedes gemalte Detail (Putzkorn, Fugenschnitt, Fasche, Rahmen, Sockelquader, Ladenholz) traegt
// seine wirkliche Hoehe ein. Die Waende haben weder Tangenten noch UVs, deshalb kommt das
// Gefaelle aus den Ableitungen am Bildpunkt (Mikkelsen 2010) - ohne Textur, ohne Dreieck.
const float TIEFE_NAH = 26.0;
const float TIEFE_FERN = 78.0;

float tiefensicht(float abstand) {
	return 1.0 - smoothstep(TIEFE_NAH, TIEFE_FERN, abstand);
}

vec3 tiefennormale(vec3 n, vec3 dpdx, vec3 dpdy, float dhdx, float dhdy, float sicht) {
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 steigung = sign(det) * (dhdx * r1 + dhdy * r2) / max(abs(det), 1e-9);
	// An harten Kanten waere das Gefaelle unendlich: auf eine 45-Grad-Fase begrenzen.
	float steil = length(steigung);
	steigung *= min(1.0, 1.0 / max(steil, 1e-5));
	return normalize(n - steigung * sicht);
}

// Gealterter Kalkputz: Haarrisse und Stellen, an denen die Schale bis auf den Ziegel abgeplatzt
// ist. m: Lage auf der Wand in Metern, haus: fester Wert je Haus, alter: 0 frisch, 1 sehr alt.
void putzschaden(vec2 m, float haus, float alter, float bildpunkt, float sicht, inout vec3 c, inout float hoehe) {
	// Verwitterung gilt jeder Wand, auch in der Ferne: Sonne bleicht in grossen Feldern aus,
	// Regen zieht unter jedem Geschossband Schmutzfahnen, Ecken bleiben stumpf und grau.
	float wetter = 0.40 + 0.60 * alter;
	float feld = rauschen(m * vec2(0.17, 0.21) + haus * 53.0);
	float bleich = smoothstep(0.45, 0.80, feld) * wetter;
	c = mix(c, vec3(dot(c, vec3(0.33, 0.50, 0.17))) * vec3(1.16, 1.09, 0.95), 0.30 * bleich);
	float grau = smoothstep(0.55, 0.20, feld) * wetter;
	c *= 1.0 - grau * vec3(0.13, 0.14, 0.16);
	float fein = 1.0 - smoothstep(0.05, 0.30, bildpunkt);
	if (fein > 0.0) {
		float ab = 1.0 - fract((m.y - 0.4) / 3.25);
		float bahn = rauschen(vec2(m.x * 4.6 + haus * 31.0, floor((m.y - 0.4) / 3.25) * 7.0 + m.y * 0.16));
		float faser = rauschen(vec2(m.x * 17.0, m.y * 0.55 + haus * 9.0));
		float fahne = smoothstep(0.56, 0.82, bahn) * (0.55 + 0.45 * faser) * smoothstep(0.02, 0.10, ab) * (1.0 - smoothstep(0.25, 0.95, ab));
		c = mix(c, c * vec3(0.50, 0.47, 0.41), 0.75 * fahne * wetter * fein);
	}
	if (sicht < 0.01 || alter < 0.05) { return; }
	float grob = rauschen(m * vec2(0.62, 0.78) + haus * 41.0);
	float rand = wert(m * 7.3) * 0.6 + wert(m * 19.0) * 0.4;
	// Risse folgen der Mittellinie eines verbogenen Rauschens und reissen immer wieder ab.
	float linie = abs(rauschen(m * vec2(1.15, 0.72) + vec2(rand * 0.10, haus * 23.0)) - 0.5);
	float breite = 0.0035 + bildpunkt * 0.9;
	float riss = (1.0 - smoothstep(breite * 0.4, breite, linie)) * smoothstep(0.60, 0.70, rauschen(m * 0.43 + haus * 7.0))
			* smoothstep(0.40, 0.56, rauschen(m * 1.9 + haus * 13.0));
	riss *= min(1.0, 0.0045 / breite) * alter * sicht;
	c *= 1.0 - 0.55 * riss;
	hoehe -= 0.003 * riss;

	float schwelle = mix(0.95, 0.80, alter);
	float maske = grob + (rand - 0.5) * 0.085;
	float offen = smoothstep(schwelle, schwelle + 0.006 + bildpunkt * 0.5, maske) * sicht;
	// Feuchter, dunkler Hof rund um die Fehlstelle.
	c *= 1.0 - 0.16 * smoothstep(schwelle - 0.07, schwelle, maske) * (1.0 - offen) * sicht;
	if (offen > 0.0) {
		vec2 z = m / vec2(0.255, 0.078);
		z.x += 0.5 * mod(floor(z.y), 2.0);
		vec2 zw = max(fwidth(m) / vec2(0.255, 0.078), vec2(0.001));
		vec2 k = min(fract(z), 1.0 - fract(z));
		float stein = smoothstep(0.02, 0.055 + zw.x, k.x) * smoothstep(0.06, 0.16 + zw.y, k.y);
		float brand = hash21(floor(z) + 3.0);
		vec3 ziegel = mix(vec3(0.235, 0.088, 0.050), vec3(0.36, 0.165, 0.095), brand) * (0.82 + 0.3 * rand);
		vec3 wand = mix(vec3(0.36, 0.325, 0.27) * (0.8 + 0.3 * rand), ziegel, stein);
		// Die Putzkante wirft oben Schatten auf den Ziegel.
		wand *= 0.72 + 0.28 * smoothstep(schwelle, schwelle + 0.05, maske);
		c = mix(c, wand, offen);
		hoehe += offen * (-0.016 + 0.005 * stein + 0.002 * rand);
	}
}

// Bruchrauer Naturstein: Kissen je Quader mit gehauener Flaeche.
float steinhoehe(vec2 kante, vec2 m, float sorte, float ader) {
	float kissen = smoothstep(0.0, 0.085, kante.x) * smoothstep(0.0, 0.15, kante.y);
	float hieb = wert(m * vec2(23.0, 31.0) + sorte * 19.0);
	return 0.014 * kissen + 0.007 * ader + 0.0032 * hieb + 0.006 * sorte;
}
