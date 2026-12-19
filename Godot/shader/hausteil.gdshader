shader_type spatial;
global uniform float naesse;
// Anbauteile der Haeuser aus hausformen.gd: Portale, Haustueren, Erker, Gauben.
// CUSTOM0: Lage auf der Brettflaeche in Metern (Faser laengs y) und halbe Ausdehnung.
// UV: Stoffart und fester Wert je Brett.
uniform float fuss = 0.0;   // 1: steht am Boden, unten Spritzwasser und abgestossener Lack

// Gestreckter Einheitswuerfel (Brueckenmodell._sammelnetz): Masse aus der Lage, Stoff je Material.
uniform bool einheit = false;
uniform vec3 farbe : source_color = vec3(0.5);
uniform int stoffart = 0;

varying vec4 brett;
varying flat vec2 stoff;
varying flat float stueck;
varying float hoch;
varying flat float pflege;   // 0 frisch gestrichen, 1 lange nicht mehr

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wert(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float rauschen(vec2 p) {
	return wert(p) * 0.6 + wert(p * 2.13 + 7.1) * 0.4;
}

#include "res://shader/fassadentiefe.gdshaderinc"

void vertex() {
	brett = CUSTOM0;
	stoff = UV;
	stueck = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.137, 0.071, 0.193)) + UV.y);
	hoch = VERTEX.y;
	if (einheit) {
		vec3 mass = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		vec3 o = VERTEX * mass;
		vec4 f = abs(NORMAL.z) > 0.5 ? vec4(o.xy, mass.xy) : (abs(NORMAL.x) > 0.5 ? vec4(o.zy, mass.zy) : vec4(o.xz, mass.xz));
		f.zw *= 0.5;
		brett = f.z > f.w && stoffart != 2 ? f.yxwz : f;
		stoff = vec2(float(stoffart), 0.0);
		COLOR = vec4(farbe, 1.0);
	}
	pflege = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.211, 0.0, 0.317)));
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 n = normalize(NORMAL);
	int art = int(stoff.x + 0.5);
	vec2 p = brett.xy;
	vec2 q = p + vec2(stueck * 37.0, stueck * 61.0);
	float punkt = max(length(dFdx(p)), length(dFdy(p)));
	float sicht = tiefensicht(length(VERTEX));
	float rand = min(brett.z - abs(p.x), brett.w - abs(p.y));
	// Gebrochene Kante, mindestens drei Bildpunkte breit. Auf schmalen Leisten laeuft sie flacher.
	float fase = max(0.006, punkt * 3.0);
	float hoehe = 0.0035 * smoothstep(0.0, fase, rand) * (1.0 - smoothstep(0.005, 0.016, punkt));
	float rau = 0.67;
	float spek = 0.4;
	float metall = 0.0;
	if (art <= 1) {
		// Holz: 0 deckend lackiert, 1 lasiert.
		float lasur = float(art);
		float fein = 1.0 - smoothstep(0.003, 0.009, punkt);
		float mittel = 1.0 - smoothstep(0.012, 0.04, punkt);
		float bogen = 0.035 * rauschen(q * vec2(3.0, 0.9));
		float jahr = rauschen(vec2((q.x + bogen) * 42.0, q.y * 1.1));
		float faser = wert(vec2((q.x + bogen * 0.4) * 165.0, q.y * 5.5));
		c *= 1.0 + mix(0.10, 0.46, lasur) * (jahr - 0.5) * mittel + mix(0.07, 0.26, lasur) * (faser - 0.5) * fein;
		// Kein Brett gleicht dem naechsten, Sonne bleicht fleckig.
		c *= 0.91 + 0.18 * stueck;
		c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))) * 1.25, 0.16 * rauschen(q * 1.7));
		hoehe += (mix(0.0004, 0.0009, lasur) * jahr * mittel + mix(0.0002, 0.0004, lasur) * faser * fein);
		float unten = fuss * (1.0 - smoothstep(0.05, 0.75, hoch));
		// Abgestossene Kanten und Lackplatzer bis aufs graue Holz.
		float kante = 1.0 - smoothstep(0.002, 0.013, rand);
		float platz = rauschen(q * vec2(34.0, 13.0));
		float kahl = smoothstep(0.0, 0.05, platz + 0.15 * kante + 0.10 * unten - mix(1.08, 0.84, pflege * pflege)) * mittel * sicht;
		c = mix(c, mix(vec3(0.22, 0.165, 0.115), vec3(0.15, 0.088, 0.05), lasur) * (0.75 + 0.5 * faser), 0.72 * kahl);
		hoehe -= 0.0006 * kahl;
		c = mix(c, vec3(0.135, 0.12, 0.098), unten * (0.18 + 0.36 * rauschen(q * 5.0)));
		rau = mix(0.43, 0.56, lasur) + 0.14 * (faser - 0.5) * fein + 0.28 * kahl + 0.2 * unten;
	} else if (art == 2) {
		// Gewaende aus Kalkstein: gestockt, mit Poren und Laufspuren.
		float korn = wert(q * 130.0);
		float pore = smoothstep(0.70, 0.82, wert(q * 47.0));
		float fein = 1.0 - smoothstep(0.003, 0.010, punkt);
		c *= 0.86 + 0.20 * rauschen(q * 3.1) + 0.10 * (korn - 0.5) * fein - 0.17 * pore * fein;
		c *= 1.0 - 0.14 * smoothstep(0.50, 0.80, rauschen(vec2(q.x * 19.0, q.y * 1.3)));
		c = mix(c, vec3(0.20, 0.19, 0.15), fuss * 0.42 * (1.0 - smoothstep(0.0, 0.55, hoch)) * rauschen(q * 6.0));
		hoehe += (0.0007 * korn - 0.0013 * pore) * fein;
		rau = 0.88;
	} else if (art == 3) {
		// Zinkblech: wolkige Patina, stumpfer Glanz.
		float wolke = rauschen(q * vec2(7.0, 2.6));
		c = mix(c, vec3(0.30, 0.33, 0.33), 0.42 * wolke);
		hoehe += 0.0012 * rauschen(q * 4.0);
		rau = 0.42 + 0.22 * wolke;
		metall = 0.35;
	} else if (art == 4) {
		// Altes Glas: spiegelt, ganz leicht wellig, Staub am Kitt.
		hoehe = 0.0011 * rauschen(q * 3.2);
		c = mix(c, vec3(0.30, 0.29, 0.26), 0.30 * (1.0 - smoothstep(0.0, 0.07, rand)));
		rau = 0.07;
		spek = 0.62;
	} else if (art == 5) {
		float lauf = rauschen(q * 21.0);
		c *= 0.72 + 0.42 * lauf;
		rau = 0.26 + 0.22 * lauf;
		metall = 0.75;
	}
	NORMAL = tiefennormale(n, dFdx(VERTEX), dFdy(VERTEX), dFdx(hoehe), dFdy(hoehe), sicht);
	// Der Himmel trifft die waagerechten Absätze. Niederschlag dunkelt
	// offenporigen Stein stärker ab als Lack oder poliertes Messing.
	float auflage = max(0.0,dot(n,mat3(VIEW_MATRIX)*vec3(0.0,1.0,0.0)));
	float nass = naesse*(0.23+0.77*auflage);
	float poroes = art==2 ? 0.35 : 0.14;
	c *= 1.0-nass*poroes;
	rau = mix(rau,min(0.32,rau),nass*0.75);
	ALBEDO = max(c, vec3(0.0));
	ROUGHNESS = clamp(rau, 0.05, 1.0);
	SPECULAR = spek;
	METALLIC = metall;
}
