#include "res://shader/stadtstrecke.gdshaderinc"
#include "res://shader/wohndach.gdshaderinc"
#include "res://shader/rueckweg.gdshaderinc"

#include "res://shader/lechschatten.gdshaderinc"

uniform bool gebaeudeblock = false;
uniform vec3 farbe = vec3(0.7);
uniform float rauheit : hint_range(0.0, 1.0) = 0.9;
uniform float glanz : hint_range(0.0, 1.0) = 0.0;
// Waagerechte Flaechen: feste Normale nach oben im Vertex-Shader, sonst greift
// der Normal-Bias der Schatten nicht (Shadow-Acne am Boden).
uniform bool oben = false;
// 0 flach, 1 Gelaende, 2 Wasser, 3 Wand, 4 Dach, 5 Pflaster, 6 Strasse, 7 Sockel,
// 8 Ladenzone (Schaufenster), 9 Tuer (Holz), 10 echtes Dach (LoD2, Farbe aus dem Orthofoto)
uniform int stil = 0;
// Fassadenart der Waende (stil 3): 0 Buergerhaus, 1 modern, 2 Halle, 3 Garage/Schuppen, 4 Sichtbeton
uniform int fassade = 0;
uniform sampler2D torbild : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D dachstruktur : filter_linear_mipmap_anisotropic, repeat_enable;
// Falzziegeldeckung als Foto (Poly Haven, CC0): Farbe um 0,22 sowie Neigung und Rauheit.
uniform sampler2DArray dachfoto : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray dachfotorelief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_putz : filter_linear_mipmap_anisotropic, repeat_enable;
// Selbst gerechnete Materialkarten (Tools/baue_innenstadttexturen.py):
// RG Gefaelle, B Helligkeit um 0,5, A Fuge.
uniform sampler2D putzkarte : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bogenkarte : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D reihenkarte : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
const float KARTENGEFAELLE = 1.2;
uniform sampler2D inselkarte : hint_default_black, filter_linear, repeat_disable;

// Die Altstadt als Kreis um den Hauptplatz, vom Lechufer bis zum Bayertor
// (dieselben Zahlen wie in moebel.gd). Godot-Meter, (x, z).
const vec2 ALTSTADT_MITTE = vec2(110.0, -40.0);
const float ALTSTADT_R = 330.0;

// Im Kreis der Altstadt liegen auch die breiten Straßen am Hang: Neue Bergstraße, Hofgraben,
// Epfenhauser, Malteser- und Winklhoferstraße. Sie sind asphaltiert, nicht gepflastert.
bool asphaltviertel(vec2 p) {
	if ((p.x > 165.0 && p.y < -45.0) || (p.x > 300.0 && p.y < 98.0) || p.x > 418.0) { return true; }
	float neue_berg = p.y < 70.0 ? 48.0-(p.y-18.0)*0.29 : 33.0-(min(p.y,265.0)-70.0)*0.128;
	if (p.y > 18.0 && p.x > neue_berg-7.0 && (p.x < neue_berg+12.0 || (p.y > 118.0 && p.x <= 115.0))) { return true; }
	float grenze = p.x < 185.0 ? 118.0 : p.x < 240.0 ? min(118.0+(p.x-185.0)*0.63,137.0) : max(137.0-(p.x-240.0)*0.2,117.0);
	return p.x > 115.0 && p.y > grenze;
}
// Wahrzeichen mit eigener Fassade. Hoehen aus den Stadtdaten gemessen.
const vec2 SCHMALZTURM = vec2(49.5, -18.5);
const vec2 RATHAUS = vec2(-49.8, -30.6);

uniform bool platzraster = false;
varying float gitterpunkt;
varying vec3 welt;
// Dieselbe Lage relativ zur Kamera: kleine Zahlen, genaue Ableitungen (siehe fragment).
varying vec3 relativ;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float wert(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

#include "res://shader/fotoboden.gdshaderinc"
#define FOTOBODEN
#include "res://shader/rasen.gdshaderinc"
#include "res://shader/naesse.gdshaderinc"
#include "res://shader/wohnraum.gdshaderinc"
#include "res://shader/ladenraum.gdshaderinc"
#include "res://shader/lechwasser.gdshaderinc"
#include "res://shader/belagrelief.gdshaderinc"

float rauschen(vec2 p) {
	return wert(p) * 0.5 + wert(p * 2.07) * 0.3 + wert(p * 4.3) * 0.2;
}

vec3 kraeftig(vec3 c, float s) {
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	return max(mix(vec3(g), c, s), vec3(0.0));
}

// Rechteck [a, b] in der Zelle, mit einem Hauch Kantenglaettung gegen Flimmern.
float kasten(vec2 f, vec2 a, vec2 b, vec2 w) {
	vec2 lo = smoothstep(a - w, a + w, f);
	vec2 hi = 1.0 - smoothstep(b - w, b + w, f);
	return lo.x * lo.y * hi.x * hi.y;
}

// Hausanstriche nach Fotos (sRGB): Creme, Ocker, Blassgruen, Lachs, Graublau, Altrosa,
// Weiss, Hellgrau und selten Ziegelrot. Der letzte Faktor haelt die Glanzlichter offen.
vec3 anstrich(vec3 srgb) { return pow(srgb/255.0,vec3(2.2))*0.90; }

vec3 altstadtfarbe(float t) {
	if (t<0.18) { return anstrich(vec3(236.0,222.0,180.0)); }
	if (t<0.30) { return anstrich(vec3(222.0,190.0,126.0)); }
	if (t<0.42) { return anstrich(vec3(184.0,203.0,172.0)); }
	if (t<0.54) { return anstrich(vec3(221.0,174.0,152.0)); }
	if (t<0.63) { return anstrich(vec3(178.0,189.0,200.0)); }
	if (t<0.79) { return anstrich(vec3(234.0,231.0,222.0)); }
	if (t<0.82) { return anstrich(vec3(184.0,174.0,196.0)); }
	if (t<0.90) { return anstrich(vec3(204.0,201.0,192.0)); }
	if (t<0.96) { return anstrich(vec3(204.0,158.0,150.0)); }
	if (t<0.98) { return anstrich(vec3(176.0,92.0,70.0)); }
	return anstrich(vec3(166.0,163.0,128.0));
}

vec3 wohnfarbe(float t) {
	if (t<0.32) { return anstrich(vec3(238.0,236.0,229.0)); }
	if (t<0.52) { return anstrich(vec3(240.0,231.0,207.0)); }
	if (t<0.66) { return anstrich(vec3(240.0,221.0,172.0)); }
	if (t<0.76) { return anstrich(vec3(236.0,209.0,180.0)); }
	if (t<0.84) { return anstrich(vec3(209.0,218.0,198.0)); }
	if (t<0.94) { return anstrich(vec3(214.0,214.0,210.0)); }
	return anstrich(vec3(222.0,182.0,152.0));
}

// --- Segmentbogenpflaster ------------------------------------------------------
// Der Landsberger Hauptplatz ist im Segmentbogen gepflastert: Boegen aus kleinen
// Granitwuerfeln, Reihe ueber Reihe versetzt, wie Fischschuppen. Je Punkt der
// Bogen, zu dem er gehoert (die hoehere Reihe liegt oben), darin Ringe und
// Steine entlang des Rings.
void segmentbogen(vec2 p, out float stein, out float fuge) {
	const float B = 1.5;       // Bogenbreite
	const float R = 0.75;      // Bogenhalbmesser
	float best_j = -1e9;
	vec2 q_best = vec2(0.0);
	vec2 id_best = vec2(0.0);
	float j0 = floor(p.y / (R * 0.5));
	for (float dj = -2.0; dj <= 1.0; dj += 1.0) {
		float j = j0 + dj;
		float versatz = mod(j, 2.0) * B * 0.5;
		float i = floor((p.x - versatz) / B + 0.5);
		vec2 mitte = vec2(i * B + versatz, j * R * 0.5);
		vec2 q = p - mitte;
		if (length(q) < R && q.y >= 0.0 && j > best_j) {
			best_j = j;
			q_best = q;
			id_best = vec2(i, j);
		}
	}
	float r = length(q_best);
	float ring = r / 0.095;
	float rn = floor(ring);
	float winkel = atan(q_best.x, q_best.y);
	float bogen = winkel * max(r, 0.05) / 0.095 + rn * 0.5;
	float sn = floor(bogen);
	stein = hash21(id_best * 13.1 + vec2(rn, sn));
	float fr = fract(ring), fs = fract(bogen);
	fuge = smoothstep(0.0, 0.16, fr) * smoothstep(1.0, 0.84, fr)
			* smoothstep(0.0, 0.14, fs) * smoothstep(1.0, 0.86, fs);
}

// Geräuscharmes Granitpflaster am Hauptplatz, mit schmalen, alternden Fugen.
bool am_hauptplatz(vec2 p) {
	return p.x > -45.0 && p.x < 48.0 && p.y > -60.0 && p.y < 58.0
			&& p.y > -52.5 + 0.46 * p.x && p.y < 21.0 - p.x * 0.91;
}

// Farbe und Relief aus einer Pflasterkarte. e1, e2: Richtungen der Texturachsen auf dem Boden.
vec3 pflasterkarte(vec4 karte, vec3 granit, float mittel, vec2 p, vec2 e1, vec2 e2, float abstand,
		inout vec3 feinrelief, out float rauheit_stein) {
	float nah_relief = 1.0-smoothstep(22.0,80.0,abstand);
	vec2 g = (karte.rg*2.0-1.0)*KARTENGEFAELLE*nah_relief;
	feinrelief -= vec3(e1.x*g.x+e2.x*g.y,0.0,e1.y*g.x+e2.y*g.y);
	rauheit_stein = mix(0.93,0.70,karte.a);
	// Befahrene Bahnen sind heller poliert, Raender behalten Staub und Moos in den Fugen.
	float feld = rauschen(p*0.17);
	vec3 c = granit*(karte.b/mittel)*(0.90+0.20*feld);
	float moos = (1.0-karte.a)*smoothstep(0.56,0.78,rauschen(p*0.31+9.0));
	return mix(c,vec3(0.060,0.066,0.036),0.55*moos);
}

#ifdef STADTBODEN
#include "res://shader/innenstadtbelag.gdshaderinc"
#endif

vec3 hauptplatz_granit(vec2 p, float abstand) {
	vec2 raster = vec2(dot(p, vec2(0.97, 0.24)), dot(p, vec2(-0.24, 0.97))) / vec2(0.19, 0.12);
	vec2 aa = clamp(fwidth(raster) * 0.55, vec2(0.012), vec2(0.30));
	raster.x += mod(floor(raster.y), 2.0) * 0.50;
	vec2 zelle = floor(raster);
	vec2 rand = min(fract(raster), 1.0 - fract(raster));
	float neben = smoothstep(0.038 - aa.x, 0.038 + aa.x, rand.x);
	float quer = smoothstep(0.047 - aa.y, 0.047 + aa.y, rand.y);
	float detail = (1.0 - smoothstep(12.0, 43.0, abstand)) * (1.0 - smoothstep(0.12, 0.30, max(aa.x, aa.y)));
	float stein = hash21(zelle + vec2(9.0, 23.0));
	vec3 grund = vec3(0.226, 0.221, 0.210) * (0.90 + 0.14 * rauschen(p * 0.19));
	return grund * (1.0 + detail * (0.11 * (stein - 0.5) - 0.27 * (1.0 - neben * quer)));
}

#include "res://shader/turmziegel.gdshaderinc"
#include "res://shader/turmkopf.gdshaderinc"

// Biberschwanzziegel: Reihen waagerecht, versetzt wie im Mauerverband, unten
// gerundet mit dem Schatten der Reihe darueber; Patina in grossen Flecken.
vec3 dachziegel(vec3 ziegel, float u, vec3 wp, float abstand, float altstadt, inout vec3 norm_blick, mat3 ansicht, vec2 traufe) {
	// Der Orthofoto-Ton bestimmt das Deckbild vor der lokalen Patina.
	float deckung = hash21(floor(ziegel.rg*255.0+0.5));
	// Gebrannter Ton verwittert zu Orangebraun: das Karminrot der Umrechnung daempfen,
	// alte Deckungen staerker als junge.
	vec3 lehm = vec3(0.330,0.150,0.088)*mix(0.72,1.18,fract(deckung*9.3));
	ziegel = mix(ziegel,lehm,smoothstep(0.06,0.16,ziegel.r-ziegel.b)*0.55);
	// Am Lech wechseln ältere dunkelrote und jüngere orange Deckungen.
	if (wp.x > -97.0 && wp.x < -64.0 && wp.z > 184.0 && wp.z < 248.0) {
		vec3 ton = vec3(0.29, 0.083, 0.047);
		if (wp.z >= 210.0 && wp.z < 224.0) {
			ton = vec3(0.45, 0.146, 0.074);
		} else if (wp.z >= 224.0 && wp.z < 238.0 && wp.x < -85.0) {
			ton = vec3(0.30, 0.111, 0.065);
		}
		ziegel = mix(ziegel, ton, 0.50) * (0.92 + 0.18 * rauschen(wp.xz * 0.48));
	}
	float falzziegel = step(0.46+0.42*altstadt,deckung);
	vec2 mass = mix(vec2(0.18,0.145),vec2(0.265,0.205),falzziegel);
	// Schmale Doppelmulde, flacher Reformziegel oder kleine Biberschwanzdeckung.
	float flachziegel = falzziegel*step(0.78,deckung);
	mass *= mix(0.94,1.08,fract(deckung*4.7));
	if (falzziegel>0.5) {
		vec2 uv = vec2(u,-wp.y)/vec2(2.86,2.05)+vec2(deckung*3.1,deckung*7.7);
		vec3 foto = texture(dachfoto,vec3(uv,0.0)).rgb/FOTOMITTEL;
		vec2 neigung = texture(dachfotorelief,vec3(uv,0.0)).rg*2.0-1.0;
		vec3 entlang = ansicht*vec3(traufe.x,0.0,traufe.y);
		vec3 hinauf = normalize(cross(norm_blick,entlang));
		if (dot(hinauf,ansicht[1])<0.0) { hinauf = -hinauf; }
		norm_blick = normalize(norm_blick+(entlang*neigung.x+hinauf*neigung.y)*0.8*(1.0-smoothstep(40.0,130.0,abs(abstand))));
		// Regenschatten und Moos in grossen Zuegen, je Haus verschieden alt.
		float alter = fract(deckung*13.7);
		float zug = wert(vec2(u*0.24,wp.y*0.14)+2.4)*0.6+wert(vec2(u*1.3,wp.y*0.4))*0.4;
		vec3 ton = ziegel*mix(1.0,0.72+0.5*zug,0.35+0.65*alter);
		ton = mix(ton,vec3(0.105,0.108,0.066),smoothstep(0.62,0.86,zug)*alter*0.45*(1.0-altstadt));
		return ton*mix(vec3(dot(foto,vec3(0.333))),foto,0.35+0.5*alter);
	}
	vec2 raster_dach = vec2(u,wp.y)/mass;
	float reihe = raster_dach.y;
	float rn = floor(reihe);
	float spalte = raster_dach.x + 0.5 * mod(rn, 2.0)*(1.0-falzziegel);
	float sn = floor(spalte);
	float fr = fract(reihe);
	float fs = fract(spalte);
	// Gerundete Unterkante mit versetzter naechster Lage in den Zwickeln.
	float bogen = (1.0-falzziegel)*0.47*(1.0-sqrt(max(0.0,1.0-3.96*(fs-0.5)*(fs-0.5))));
	if (fr<bogen) {
		rn -= 1.0;
		sn = floor(spalte+0.5);
		fs = fract(spalte+0.5);
		fr += 0.70;
	} else {
		fr -= bogen;
	}
	float stein = hash21(vec2(rn, sn));

	float fuge = smoothstep(0.02, 0.10, fr) * smoothstep(0.0, 0.08, fs) * (1.0-smoothstep(0.92,1.0,fs));
	float schatten = 0.70 + 0.30 * smoothstep(0.0, 0.35, fr);
	// Seitenfalz mit Lichtkante, daneben die flache Mulde.
	float rippe = 1.0-smoothstep(0.025,0.15,abs(fs-0.22));
	float mulde = 1.0-smoothstep(0.02,0.19,abs(fs-0.39));
	schatten = mix(schatten,(0.83+0.14*smoothstep(0.0,0.20,fr))*(1.0+0.16*rippe-0.15*mulde),falzziegel);
	schatten = mix(schatten,0.78+0.22*smoothstep(0.0,0.13,fr)+0.08*rippe,flachziegel);
	// Unterschiedliche Brennfarben innerhalb einer Charge, kein Wechsel des Grundtons.
	vec3 brandton = mix(vec3(0.92,0.83,0.76),vec3(1.06,1.12,1.14),stein);
	vec3 z = ziegel * brandton * (0.88 + 0.14 * stein) * schatten * (0.68 + 0.32 * fuge);
	// Saum unter der Ueberdeckung, trockene Kante und feine Koernung.
	z *= 0.75+0.25*smoothstep(0.0,0.16,fr)+0.21*(1.0-smoothstep(0.0,0.055,abs(fr-0.094)));
	float alt = rauschen(vec2(u, wp.y) * 0.3);
	z = mix(z, z * vec3(0.70, 0.62, 0.55), smoothstep(0.55, 0.85, alt) * 0.6);
	z = mix(z, vec3(0.18, 0.20, 0.10), smoothstep(0.70, 0.90, alt) * 0.4 * (1.0 - altstadt));
	float nah = 1.0 - smoothstep(160.0, 420.0, abs(abstand));
	float fusspunkt = max(fwidth(raster_dach.x),fwidth(raster_dach.y));
	float aufloesung = 1.0-smoothstep(0.20, 0.86, fusspunkt);
	// Licht und Farbe folgen demselben Falz. Eine zweite, anders
	// skalierte Ziegel-Normalenkarte wuerde ein Gitter darueber legen.
	vec3 quer = ansicht*vec3(traufe.x,0.0,traufe.y);
	vec3 hang = normalize(cross(norm_blick,quer));
	if (dot(hang,ansicht[1])<0.0) { hang=-hang; }
	float welle = sin(6.2831853*fs);
	float profil = mix((fs-0.5)*0.19,-0.25*welle+0.14*sin(12.56637*fs),falzziegel);
	float lippe = 0.48*(1.0-smoothstep(0.0,0.14,fr))-0.062;
	norm_blick = normalize(norm_blick+nah*aufloesung*(quer*profil-hang*lippe));
	float brand = texture(dachstruktur,vec2(u+wp.y*0.37,-wp.y+u*0.13)*0.77).r;
	float feld = wert(vec2(u*0.24,wp.y*0.14)+2.4);
	vec3 verwittert = ziegel * (0.64 + 0.23 * alt + 0.18 * feld + 0.19 * (brand-0.50));
	// Breite Patina bleibt auch sichtbar, wenn die Fugen schon ausblenden.
	float patina = smoothstep(0.36,0.84,feld)*smoothstep(0.27,0.76,alt);
	float ablauf = wert(vec2(u*2.9,wp.y*0.54));
	z *= 0.90+0.26*ablauf+0.25*(brand-0.50);
	z *= mix(vec3(0.74,0.69,0.66),vec3(1.20,1.19,1.12),stein);
	vec3 deckfarbe = mix(verwittert, z, nah * aufloesung);
	return deckfarbe * mix(vec3(1.0),vec3(0.79,0.84,0.78),patina*nah);
}

#include "res://shader/katharinenvorstadt.gdshaderinc"
#include "res://shader/fassadentiefe.gdshaderinc"
#ifndef STADTBODEN
#include "res://shader/stadtmauer.gdshaderinc"
varying flat int mauerstueck;
#endif

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	relativ = welt - CAMERA_POSITION_WORLD;
	vec2 raster = (welt.xz-vec2(5.0,0.0))/10.0;
	gitterpunkt = float(all(lessThan(abs(raster-round(raster)),vec2(0.0003))));
#ifndef STADTBODEN
	mauerstueck = 0;
	if ((gebaeudeblock ? int(round(UV2.x))==3 && int(round(UV2.y))==2 : stil==3 && fassade==2) && an_der_stadtmauer(welt.xz)) {
		mauerstueck = 1;
	}
	// Lichtbänder und Hallentore, die der Export an die Stadtmauer gesetzt hat, verschwinden im Mauerkern.
	if ((gebaeudeblock ? int(round(UV2.x)) : stil)/2 == 6 && an_der_stadtmauer(welt.xz)) {
		VERTEX -= normalize(NORMAL)*0.25;
	}
#endif
	if (gebaeudeblock ? int(round(UV2.x))==4 : oben) {
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
}

#ifdef STADTWASSER
void fragment() {
	vec3 farbe_wasser, normale;
	float rau, spiegel;
	lechwasser(welt, VIEW, mat3(VIEW_MATRIX), TIME, farbe_wasser, normale, rau, spiegel);
	ALBEDO = rueckwegbelag(farbe_wasser, welt.xz);
	NORMAL = normale;
	ROUGHNESS = rau;
	SPECULAR = spiegel;
}
#else
void fragment() {
#ifdef STADTBODEN
	int art = stil;
	int wandart = 0;
	bool waagerecht = true;
	vec3 grundton = farbe;
#else
	int art = gebaeudeblock ? int(round(UV2.x)) : stil;
	int wandart = gebaeudeblock ? int(round(UV2.y)) : fassade;
	bool waagerecht = gebaeudeblock ? art==4 : oben;
	vec3 grundton = gebaeudeblock ? COLOR.rgb : farbe;
#ifndef HAUSBLOCK
	if (bad_altweg && alter_badweg(welt.xz)) { discard; }
	if (turmkopf_ersetzt(welt)) { discard; }
#endif
#endif
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	// Dieselbe Normale in Weltkoordinaten, fuer Muster entlang der Flaeche.
	// Normale aus der kamerarelativen Lage: 1,3 km vom Nullpunkt sind die Weltkoordinaten
	// fuer Ableitungen zu grob (32 Bit), die Wandrichtung zitterte um Bruchteile eines Grads
	// und das Fensterraster (ueber die absolute Lage) wurde zu Rauschen.
	vec3 wn = normalize(cross(dFdx(relativ), dFdy(relativ)));
	if (art == 1 && dot(UV2,UV2)>0.000001) {
		wn = normalize(vec3(UV2.x,1.0,UV2.y));
		n = mat3(VIEW_MATRIX)*wn;
	}
	// Die Laufrichtung der Wand rastet auf 0,5-Grad-Schritte ein: so ist sie fuer jeden
	// Bildpunkt einer Wand exakt gleich.
	float wand_winkel = atan(wn.x, -wn.z);
	wand_winkel = round(wand_winkel / 0.0087266) * 0.0087266;
	vec2 t = vec2(cos(wand_winkel), sin(wand_winkel));
	float u = dot(welt.xz, t);
	float abstand = length(VERTEX);
	float altstadt = 1.0 - smoothstep(ALTSTADT_R - 40.0, ALTSTADT_R + 40.0, distance(welt.xz, ALTSTADT_MITTE));
	if ((art == 5 || art == 6) && altstadt > 0.0 && asphaltviertel(welt.xz)) { altstadt = 0.0; }

	// Die Farben der Stadtdaten sind sRGB-Werte aus der Palette in
	// prepare-stadt.cjs. Godot rechnet linear - ohne Umrechnung wurde jeder Ton
	// ausgebleicht.
	vec3 c = pow(max(grundton, vec3(0.0)), vec3(2.2));
	float rau = rauheit;
	vec3 feinrelief = vec3(0.0);
	if (gebaeudeblock) {
		if (art==4 || art==10) { rau=0.75; }
		else if (art==11) { rau=0.95; }
		else if (art==13) { rau=0.5; }
		else if (art==7) { rau=0.90; }
		else if (wandart>0) { rau=0.80; }
	}
	float spek = 0.2 + 0.6 * glanz;
	vec3 leuchten = vec3(0.0);
	float hoehe = 0.0;   // Relief in Metern (fassadentiefe.gdshaderinc)
	float sicht = tiefensicht(abstand);
	int wohnung = 0;
	// Gelesen wird die Maske in der Mitte des Fensterfelds: am Rand der Strecke wechselte die
	// Hausart sonst mitten im Fenster. fassadendetail.gd fragt dieselbe Stelle ab.
	vec2 feldmitte = welt.xz;
	if (art==3 && wandart==0) {
		float feldbreite = distance(welt.xz, ALTSTADT_MITTE) < ALTSTADT_R ? 2.4 : 2.7;
		feldmitte += t*((floor(u/feldbreite)+0.5)*feldbreite-u);
	}
	ivec2 hauspunkt = ivec2(floor(feldmitte+vec2(1500.0,64.0)));
	if (art==3 && (wandart==0 || wandart==1) && abs(wn.y)<0.12 &&
			all(greaterThanEqual(hauspunkt,ivec2(0))) && all(lessThan(hauspunkt,textureSize(streckenmaske,0)))) {
		wohnung = int(round(texelFetch(streckenmaske,hauspunkt,0).b*255.0/40.0));
	}

	if (art == 1) {
		// Von oben projiziert zöge sich der Boden an senkrechten Kanten zu Streifen. Dort läuft
		// das Bild mit der Höhe weiter (Wegkanten aus bodenschnitt.gd, Ufermauern).
		vec3 boden = welt;
		bool kante = abs(wn.y) < 0.2;
		if (kante) { boden.xz += wn.xz * welt.y; }
		float g = wert(boden.xz / 41.0) * 0.55 + wert(boden.xz / 8.0) * 0.3
				+ wert(boden.xz / 1.9) * 0.15;
		// Gruene Flaechen werden Rasen (siehe rasen.gdshaderinc), Erde und Kies bleiben.
		if (c.g > c.r * 1.05 && c.g > c.b) {
			c = rasen(c * mix(0.83,1.09,gruenanteil(boden.xz)), boden.xz, abstand);
		} else if (abs(grundton.r-0.5)<0.001 && abs(grundton.g-0.5)<0.001
				&& (abs(grundton.b-0.5)<0.001 || abs(grundton.b-0.25)<0.001)) {
			c = boeschungsboden(boden.xz,abstand);
		} else if (c.g > c.b * 2.0 && abs(c.r - c.g) < 0.02) {
			c = rasen(vec3(0.105,0.158,0.058)*mix(0.90,1.12,gruenanteil(boden.xz)),boden.xz,abstand);
		} else {
			c *= 0.80 + 0.40 * g;
		}
		float steil = smoothstep(0.93, 0.72, abs(wn.y));
		if (kante) { steil = 0.40; }   // Grasnarbe mit etwas Erde
		c = mix(c, vec3(0.142, 0.112, 0.062) * (0.8 + 0.4 * g), steil);
		fotogelaende(c,rau,feinrelief,boden,steil,abstand);
	} else if (art == 2) {
		lechwasser(welt, VIEW, mat3(VIEW_MATRIX), TIME, c, n, rau, spek);
#ifndef STADTBODEN
	} else if (art == 3 && abs(wn.y) < 0.12 && welt.x > -92.65 && welt.x < -86.0
			&& welt.z > 224.0 && welt.z < 238.1 && welt.y < 12.0) {
		// Das Eckhaus bekommt echte Fenstergeometrie. Über den neuen Fronten
		// und an den Außenecken bleibt der alte Baukörper als verputzter Abschluss.
		float korn = rauschen(vec2(u * 8.0, welt.y * 11.0));
		c = vec3(0.53, 0.46, 0.35) * (0.94 + 0.10 * korn);
		rau = 0.88;
	} else if (art == 3 && abs(wn.y) < 0.12 && welt.x > -396.72 && welt.x < -379.9
			&& welt.z > 372.85 && welt.z < 388.29) {
		// Dünner Kalkputz und stellenweise freiliegende Ziegel an der Kapelle.
		vec2 lage = vec2(u / 0.29, welt.y / 0.096);
		lage.x += 0.5 * mod(floor(lage.y), 2.0);
		vec2 ecke = min(fract(lage), 1.0 - fract(lage));
		float stein = smoothstep(0.06, 0.12, min(ecke.x, ecke.y));
		float offen = smoothstep(0.55,0.85,wert(vec2(u,welt.y)*0.76)+0.11*wert(vec2(u,welt.y)*5.0)) * (0.4+0.48*hash21(floor(lage))) * (1.0 - step(15.3, welt.y) * step(-382.6, welt.x));
		float korn = 0.91 + 0.16 * wert(vec2(u, welt.y) * 15.0);
		c = mix(vec3(0.54, 0.464, 0.349), vec3(0.28, 0.127, 0.078),
				stein * offen * (1.0 - smoothstep(28.0, 75.0, abstand))) * korn;
		rau = 0.91;
	} else if (art == 14) {
		// Kupferblech der Turmhauben: Patina in Laeufen, matter Glanz. Zifferblaetter und
		// vergoldete Kugeln laufen ueber dieselbe Art, nur ihre Farbe unterscheidet sich.
		float patina = step(c.r, c.g * 0.9);
		c *= 0.86 + 0.22 * rauschen(vec2(welt.x + welt.z, welt.y * 0.25) * 3.0);
		c = mix(c, c * vec3(0.55, 0.62, 0.60), patina * 0.5 * smoothstep(0.5, 0.85, rauschen(vec2((welt.x - welt.z) * 5.0, welt.y * 0.5))));
		rau = 0.55;
		spek = 0.55;
	} else if (art == 3 && wandart > 0 && wohnung==0 && abs(wn.y) < 0.12) {
		// === Fassaden nach Gebaeudeart ============================================
		if (wandart == 1) {
			// Modern (Klinik, Schule, Buero): Fensterbaender mit Aluprofilen, Paneele.
			float geschoss = 3.6;
			vec2 zg = vec2(u / 1.35, (welt.y - 0.2) / geschoss);
			vec2 fwz = fwidth(zg);
			float aa = max(fwz.x, fwz.y);
			float fy = fract(zg.y);
			float fx = fract(zg.x);
			float fn = floor(zg.y);
			float band = smoothstep(0.30 - fwz.y, 0.30 + fwz.y, fy) * (1.0 - smoothstep(0.78 - fwz.y, 0.78 + fwz.y, fy));
			float pfosten = 1.0 - smoothstep(0.025, 0.025 + fwz.x * 1.5, min(fx, 1.0 - fx));
			float riegel = 1.0 - smoothstep(0.012, 0.012 + fwz.y * 1.5, min(abs(fy - 0.30), abs(fy - 0.78)));
			float pfeld = fract(u / 2.7);
			float fuge = 1.0 - smoothstep(0.003, 0.003 + fwidth(u / 2.7), min(pfeld, 1.0 - pfeld));
			vec3 paneel = c * (0.93 + 0.08 * hash21(vec2(floor(u / 2.7), fn))) * (1.0 - 0.22 * fuge * (1.0 - band));
			float fres = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);
			vec3 scheibe = mix(vec3(0.05, 0.075, 0.09), vec3(0.42, 0.52, 0.62), 0.12 + fres * 0.7);
			float bueroraum = hash21(vec2(floor(zg.x/2.0),fn));
			float jalousie = step(0.52,bueroraum);
			float saum = 0.39+0.31*fract(bueroraum*6.0);
			float lamelle = 0.92+0.08*cos(welt.y*81.0)*(1.0-smoothstep(0.01,0.035,fwz.y));
			scheibe *= mix(0.6,1.28,fy);
			scheibe = mix(scheibe, vec3(0.62, 0.62, 0.58), jalousie*0.74*lamelle*smoothstep(saum-fwz.y,saum+fwz.y,fy));
			// Verkleidung, Glaston und Profile je Gebaeude einheitlich. Alle vier Meter neu
			// gewuerfelt ergab ein Schachbrett aus hellen und dunklen Platten.
			float modul = hash21(floor(grundton.rg*255.0+0.5)+floor(grundton.b*255.0+0.5));
			vec3 holzton = mix(vec3(0.34,0.205,0.105),vec3(0.11,0.16,0.17),step(0.91,modul));
			// Laerche mit wechselnden Brettern und feiner Maserung oder gefalztes Metall.
			float brett = u / 0.145;
			float nahprofil = 1.0-smoothstep(0.13,0.55,fwidth(brett));
			float rippen = 0.93 + nahprofil*(0.095*cos(u*48.0)
				+ 0.18*(streckenkorn(vec2(floor(brett),modul))-0.5)
				+ 0.12*(wert(vec2(u*47.0,welt.y*1.6))-0.5));
			paneel = mix(paneel,holzton*rippen,0.80*step(0.80,modul));
			// Feine Schalungsabdruecke auf Sichtbeton, gebuerstete Faserzementplatten.
			float struktur = wert(vec2(u,welt.y)* (modul<0.38 ? vec2(0.9,9.0) : vec2(7.0,1.5)));
			paneel *= 1.0+(struktur-0.5)*0.15*(1.0-smoothstep(0.015,0.06,aa));
			// Durchgehende Bruestungen und vertikale Lisenen gliedern lange Fensterbaender.
			vec3 akzent = modul<0.25 ? vec3(0.21,0.31,0.29) :
				(modul<0.52 ? vec3(0.44,0.20,0.104) : vec3(0.16,0.226,0.29));
			float steg = abs(fract(zg.x*0.25+0.5)-0.5);
			float lisene = 1.0-smoothstep(0.029,0.033+fwz.x*0.25,steg);
			float schurz = smoothstep(0.048-fwz.y,0.056+fwz.y,fy)*(1.0-smoothstep(0.252-fwz.y,0.26+fwz.y,fy));
			float gliederung = modul<0.52 ? schurz : max(lisene,schurz*0.45);
			paneel = mix(paneel,akzent*(0.91+0.16*struktur),gliederung*0.75);
			paneel *= 0.74+0.26*smoothstep(0.0,0.09,fract(fy-0.21));
			// Mehrteilige Bürofenster mit verschieden tiefen Raffstores.
			// Die Laibung schattet den oberen Glasrand und die Pfosten ab.
			vec3 glaslicht = vec3(0.0);
			if (band>0.0 && abstand<135.0) {
				vec3 ray = normalize(welt-CAMERA_POSITION_WORLD);
				vec3 norm = dot(wn,ray)>0.0 ? -wn : wn;
				// Raum hinter zwei Scheiben: zurueckliegende Trennwand,
				// Akustikdecke und Leuchtband, vom Fensterrahmen verdeckt.
				vec2 blick = vec2(dot(ray.xz,t),ray.y)/max(0.28,abs(dot(ray,norm)));
				vec2 raum = vec2(fract(zg.x*0.5),(fy-0.30)/0.48)+blick*vec2(0.45,0.62);
				float seite = smoothstep(0.46,0.53,abs(raum.x-0.5));
				float decke = smoothstep(0.91,0.94,raum.y);
				float leuchte = kasten(raum,vec2(0.18,1.035),vec2(0.82,1.088),fwz+vec2(0.003));
				vec3 innen = mix(vec3(0.068,0.085,0.092),vec3(0.31,0.265,0.19),bueroraum);
				innen *= 1.0-0.46*seite-0.29*decke;
				innen += vec3(0.14,0.139,0.116)*leuchte;
				float frei = 1.0-jalousie*smoothstep(saum-fwz.y,saum+fwz.y,fy);
				float einblick = frei*(1.0-smoothstep(35.0,85.0,abstand));
				scheibe = mix(scheibe,innen,0.66*einblick);
				strassenreflex(welt,norm,ray,nacht,scheibe,glaslicht);
				glaslicht += vec3(0.97,0.835,0.62)*leuchte*einblick*step(0.55,bueroraum)*(0.19+0.46*nacht);
				float kante = min(min(fx,1.0-fx),0.78-fy);
				float schatten = smoothstep(0.01,0.105,kante);
				scheibe *= mix(0.52,1.0,schatten);
				glaslicht *= schatten*(1.0-smoothstep(90.0,135.0,abstand));
			}
			// Hinter der Glasfront liegen abwechselnd Bueros und Flure.
			// Die Pfosten werfen einen schmalen Schatten auf das Glas.
			float detail = 1.0-smoothstep(48.0,126.0,abstand);
			float voute = smoothstep(0.02,0.12,min(fx,1.0-fx))*smoothstep(0.0,0.115,0.78-fy);
			scheibe *= (0.77+0.35*modul)*mix(1.0,(0.64+0.65*bueroraum)*(0.62+0.38*voute),detail);
			float oberlicht = 1.0-smoothstep(0.008,0.011+fwz.y,abs(fy-0.665));
			riegel = max(riegel,oberlicht*detail*step(0.42,modul));
			// Horizontale Deckleisten und versetzte Fugen der Faserzementplatten.
			float schnitt = abs(fract(zg.x+0.5*mod(floor(zg.y+0.5),2.0)+0.5)-0.5);
			float stoss = 1.0-smoothstep(0.003,0.009+fwz.x,schnitt);
			float deckleiste = smoothstep(0.78,0.798,fy)*(1.0-smoothstep(0.828,0.85,fy));
			paneel *= 1.0-detail*(0.27*stoss*(1.0-smoothstep(0.014,0.052,fwz.x))+0.19*deckleiste);
			paneel = mix(paneel,akzent*(0.86+0.27*struktur),detail*0.68*deckleiste);
			float sockelband = smoothstep(0.0,0.022,fy-0.225)*(1.0-smoothstep(0.252,0.264,fy));
			paneel *= 1.0-0.45*sockelband;
			vec3 wand = mix(paneel, scheibe, band);
			vec3 alu = mix(vec3(0.14,0.16,0.17),vec3(0.55,0.54,0.49),smoothstep(0.35,0.61,modul));
			wand = mix(wand, alu, clamp(pfosten * band + riegel, 0.0, 1.0));
			float pfad = lisene*step(0.52,modul);
			wand = mix(wand,akzent*(0.76+0.3*smoothstep(0.0,0.027,steg)),pfad);
			band *= 1.0-pfad;
			float zu_fein = smoothstep(0.18, 0.5, aa);
			c = mix(wand, mix(paneel, vec3(0.16, 0.2, 0.24), 0.48), zu_fein);
			float glas = band * (1.0 - pfosten) * (1.0 - zu_fein);
			leuchten += glaslicht*glas;
			rau = mix(0.55, 0.15-0.055*strassenspiegel(welt), glas);
			spek = mix(0.35, 0.95, glas);
			// Nachts: Bueros und Flure kaltweiss, nicht ueberall.
			float buero = step(0.5, hash21(vec2(floor(zg.x / 3.0), fn) + 3.0));
			leuchten += vec3(0.80, 0.88, 1.0) * nacht * (glas * buero * 0.45 + zu_fein * 0.05);
		} else if (wandart == 2 && mauerstueck == 1) {
			stadtmauer(u, welt.y, c, rau, spek, hoehe);
		} else if (wandart == 2) {
			// Halle: Trapezblech mit senkrechten Rippen alle 25 cm, Schmutz- und Rostspuren.
			float r = u / 0.25;
			float fr = fract(r);
			float profil = smoothstep(0.0, 0.1, fr) * (1.0 - smoothstep(0.38, 0.5, fr));
			float zu_fein = smoothstep(0.25, 0.6, fwidth(r));
			c *= mix(0.80 + 0.28 * profil, 0.92, zu_fein);
			c *= 0.94 + 0.08 * rauschen(vec2(u * 0.2, welt.y * 0.3));
			c = mix(c, c * vec3(0.85, 0.8, 0.74), 0.25 * smoothstep(0.6, 0.85, rauschen(vec2(u * 0.6, welt.y * 0.12))));
			rau = 0.45;
			spek = 0.5;
		} else if (wandart == 3) {
			// Garage, Schuppen: senkrechte Holzbretter (braune Toene) oder glatter Putz.
			float brett = fract(u / 0.14);
			float fuge = smoothstep(0.0, 0.07, brett) * smoothstep(1.0, 0.93, brett);
			float holz = step(0.12, c.r - c.b);
			c *= mix(0.92 + 0.1 * rauschen(vec2(u, welt.y) * 2.0),
					(0.75 + 0.25 * fuge) * (0.85 + 0.25 * wert(vec2(u * 30.0, welt.y * 1.5))), holz);
			rau = 0.85;
		} else if (wandart == 5) {
			// Betonglasfenster der Nachkriegskirchen (Dalle de Verre): handgeschlagene
			// Dickglasbrocken in Betonstegen, zwischen kraeftigen Betonpfosten alle 1,2 m.
			// Tagsueber von aussen dunkel und satt, nachts leuchtet der Kirchenraum durch.
			float pf = fract(u / 1.2);
			float pfosten = 1.0 - smoothstep(0.06, 0.06 + fwidth(u / 1.2) * 1.5, min(pf, 1.0 - pf));
			vec2 z = vec2(u, welt.y) / vec2(0.23, 0.19);
			z.x += 0.5 * mod(floor(z.y), 2.0);
			z += 0.35 * vec2(wert(z * 0.9), wert(z.yx * 0.9 + 4.0));
			vec2 zf = fract(z);
			vec2 zw = fwidth(z);
			float steg = 1.0 - smoothstep(0.045, 0.045 + max(zw.x, zw.y) * 1.5, min(min(zf.x, 1.0 - zf.x), min(zf.y, 1.0 - zf.y)));
			float h = hash21(floor(z));
			// Ueberwiegend Blau, dazu Rubinrot, Bernstein, Gruen, Violett - nach Hoehe
			// zum Licht hin heller (oben Gelb und Weiss wie in den Fenstern der Zeit).
			float oben_licht = smoothstep(4.0, 11.0, welt.y - 26.9);
			vec3 glas = h < 0.42 ? vec3(0.08, 0.16, 0.48) : h < 0.58 ? vec3(0.50, 0.06, 0.07)
					: h < 0.72 ? vec3(0.62, 0.40, 0.06) : h < 0.82 ? vec3(0.10, 0.34, 0.18)
					: h < 0.90 ? vec3(0.30, 0.12, 0.40) : vec3(0.70, 0.68, 0.58);
			glas = mix(glas, vec3(0.78, 0.66, 0.30), oben_licht * step(0.5, hash21(floor(z) + 7.0)) * 0.6);
			float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
			vec3 beton = vec3(0.58, 0.57, 0.54) * (0.9 + 0.15 * rauschen(vec2(u, welt.y) * 1.5));
			float zu_fein = smoothstep(0.3, 0.8, max(zw.x, zw.y));
			vec3 scheibe = mix(glas * 0.9, vec3(0.40, 0.44, 0.50), fres * 0.2);
			c = mix(mix(scheibe, beton * 0.85, steg), mix(beton * 0.8, glas * 0.9, 0.6), zu_fein);
			// Unten ein Meter Betonbruestung auf dem Umgangsdach (Oberkante 26,9 m).
			pfosten = max(pfosten, step(26.5, welt.y) * (1.0 - smoothstep(27.85, 27.95, welt.y)));
			c = mix(c, beton, pfosten);
			float licht = (1.0 - steg) * (1.0 - pfosten);
			rau = mix(0.9, 0.35, licht);
			spek = mix(0.25, 0.35, licht);
			leuchten += glas * 1.6 * nacht * licht;
		} else if (wandart == 6) {
			// Glatter Kalkputz der Kirchen und Tuerme: keine Geschosse, keine Wohnfenster.
			c *= 0.93 + 0.10 * rauschen(vec2(u, welt.y) * 0.7);
			c *= 0.97 + 0.05 * wert(vec2(u, welt.y) * 9.0);
			c = mix(c, c * vec3(0.84, 0.81, 0.75), 0.35 * smoothstep(0.52, 0.88, rauschen(vec2(u * 1.6, welt.y * 0.16))));
			rau = 0.92;
		} else if (wandart == 7) {
			// Bleiverglasung: kleine Rauten im Bleinetz, nachts warm aus dem Kirchenraum.
			vec2 raute = vec2(u + welt.y * 0.7, u - welt.y * 0.7) / 0.21;
			vec2 rw = max(fwidth(raute), vec2(0.001));
			vec2 rf = min(fract(raute), 1.0 - fract(raute));
			float blei = 1.0 - smoothstep(0.05, 0.05 + max(rw.x, rw.y) * 1.5, min(rf.x, rf.y));
			float ferne = smoothstep(0.25, 0.7, max(rw.x, rw.y));
			float h = hash21(floor(raute));
			float fres = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);
			vec3 glas = mix(vec3(0.085, 0.105, 0.115), vec3(0.17, 0.185, 0.17), h);
			glas = mix(glas, vec3(0.42, 0.50, 0.58), 0.08 + 0.45 * fres);
			c = mix(glas, vec3(0.05), blei * (1.0 - ferne) * 0.8);
			rau = 0.28;
			spek = 0.6;
			leuchten += vec3(0.85, 0.56, 0.25) * 0.5 * nacht * (1.0 - blei * (1.0 - ferne));
		} else {
			// Sichtbeton: Schalungstafeln 2,5 x 1,25 m, Ankerloecher, Wasserflecken.
			vec2 tafel = vec2(u / 2.5, welt.y / 1.25);
			vec2 ft = fract(tafel);
			vec2 fwt = fwidth(tafel);
			float fein = max(fwt.x, fwt.y);
			float fuge = 1.0 - smoothstep(0.004, 0.004 + fein * 1.5, min(min(ft.x, 1.0 - ft.x), min(ft.y, 1.0 - ft.y)));
			vec2 loch = abs(fract(tafel * 2.0) - 0.5);
			float anker = 1.0 - smoothstep(0.03, 0.05, length(loch * vec2(2.5, 1.25)));
			c = vec3(0.56, 0.55, 0.52) * (0.86 + 0.18 * rauschen(vec2(u, welt.y) * 0.8)) * (1.0 - 0.25 * fuge)
					* (1.0 - 0.4 * anker * (1.0 - smoothstep(0.1, 0.3, fein)));
			c *= 1.0 - 0.12 * smoothstep(0.55, 0.85, rauschen(vec2(u * 2.0, welt.y * 0.3)));
			rau = 0.9;
		}
	} else if (art == 3 && abs(wn.y) < 0.12) {
		// Waende sind in den Daten exakt senkrecht; schon leicht geneigte Flaechen
		// sind steile Dachschraegen (Zwerchgiebel) - siehe den Zweig darunter.
		// === Wand ================================================================
		// Graublau dampfen (aus dem blassen Landsberger Graublau wurde nach der
		// Umrechnung Kobalt), die anderen Toene klar lassen.
		// Echte Altstadtputze sind gedaempft: Ocker, Sandgelb, Altrosa, Salbei,
		// Grauweiss - kalkig, gealtert, nie bonbonbunt. Die Palette der Daten ist
		// im Exporter um 45 % gesaettigt; das hier nimmt es zurueck, waermt den
		// Ton an (Kalkputz vergilbt) und dunkelt leicht ab. Blau wird zu Grau.
		float blaustich = smoothstep(0.0, 0.08, c.b - max(c.r, c.g));
		c = kraeftig(c, mix(0.55, 0.25, blaustich));
		// Vorstadt (ausserhalb der Altstadt): Bonbonrosa und Flieder der Datenpalette werden
		// gebrochenes Weiss, Creme und Ocker - dort gibt es kaum Altrosa, das Rathaus ausgenommen.
		float rosa = smoothstep(0.03, 0.10, c.r - c.g) * (1.0-smoothstep(0.0, 0.06, c.g - c.b));
		float lila = max(smoothstep(0.0, 0.05, c.b - c.g), rosa) * (1.0 - altstadt);
		float grau_w = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(c, vec3(grau_w) * vec3(1.06, 1.0, 0.88), lila * 0.75);
		c *= vec3(1.0, 0.96, 0.89);
		// Ausserhalb der Altstadt helle Anstriche: zusammen mit Korn und Flecken wurde
		// aus Kalkweiss sonst ein schmutziges Grau.
		c *= mix(1.10, 0.84, altstadt);

		float turm = 1.0 - smoothstep(6.0, 7.5, distance(welt.xz, SCHMALZTURM));
		float rathaus = 1.0 - smoothstep(9.0, 11.0, distance(welt.xz, RATHAUS));
		// Das Historische Rathaus: Dominikus Zimmermanns Stuckfassade, altrosa
		// mit weissem Stuck.
		c = mix(c, vec3(0.62, 0.44, 0.40), rathaus);

		// Alterung: grosse Wasserflecken, feine Kalkkoernung, senkrechte
		// Laufspuren vom Regen und nach oben hin unter der Traufe dunkler.
		// Das Material der Gebäudefläche bleibt über alle Dreiecke gleich.
		// Keine zufälligen Farbwechsel innerhalb eines langen Giebels.
		vec3 pigmente = floor(grundton*127.0+0.5);
		float hausart = fract(dot(pigmente,vec3(0.217,0.437,0.317))+round(wand_winkel/0.0087266)*0.137);
		// Der Farbton haengt nur am Haus, nicht an der Wandrichtung: sonst traegt jede
		// Seite desselben Hauses einen anderen Anstrich.
		float ton = fract(dot(pigmente,vec3(0.217,0.437,0.317)));
		// Anstriche nach Fotos vom Hauptplatz und aus den Wohnvierteln.
		// Eigener Schluessel: Tools/farbschluessel.py verteilt damit die Wandflaechen so,
		// dass Nachbarn verschiedene Toene tragen und kein Ton die Stadt beherrscht.
		vec3 stufen = floor(grundton*255.0+0.5);
		float farbton = fract(mod(dot(stufen,vec3(217.0,437.0,317.0)),1000.0)*549.0/1000.0+0.0002);
		vec3 kalk = distance(welt.xz,ALTSTADT_MITTE)<ALTSTADT_R ? altstadtfarbe(farbton) : wohnfarbe(farbton);
		// Kalkfarben bleiben an der gesamten Hausfront zusammenhaengend.
		float individuell = (1.0-max(rathaus,turm))*0.86;
		c = mix(c,kalk,individuell);
		// Kalklasur, Scheibenputz und feiner Reibeputz. Die Aufnahme ist
		// sehr hell (Mittelwert 236/255, Streuung nur 2.6/255).
		float grob = fract(ton*3.71);
		vec2 meter = vec2(u,welt.y);
		float putz = rauschen(meter * 0.9);
		float kalkwolke = rauschen(meter*0.235 + ton*17.0);
		// Kellenstrich, senkrechter Kratzputz und ungerichtetes Kalkkorn.
		// Ausrichtung und Massstab sind je Haus fest, auch an langen Waenden.
		vec2 strich = grob<0.30 ? vec2(0.31,1.35) : (grob<0.57 ? vec2(1.15,0.36) : vec2(0.54));
		float korn = texture(detail_putz, meter*strich + vec2(ton,1.0-ton)).r;
		float relief = clamp((korn-0.925)*38.0,-2.5,2.5);
		float nahe_wand = 1.0-smoothstep(14.0,58.0,abstand);
		// Gröberes Kalkkorn bleibt in der Straßenansicht lesbar.
		float schicht = texture(detail_putz,meter.yx*vec2(0.165,0.21)+ton).r;
		float schlag = clamp((schicht-0.925)*36.0,-1.7,1.7);
		relief = relief*0.81 + 0.47*schlag;
		float tiefe = mix(0.052,0.103,grob)*nahe_wand;
		// Gestrichener Putz ist ruhig: nur ein Hauch Wolkigkeit, das Korn traegt die Naehe.
		// Kornputz aus der Karte, je Haus anders verschoben und gespiegelt.
		vec2 drall = vec2(fract(ton*7.0)<0.5 ? 1.0 : -1.0,1.0);
		vec4 kornbild = texture(putzkarte,meter*drall/2.4+vec2(ton*3.7,ton*1.9));
		float kornnah = 1.0-smoothstep(18.0,70.0,abstand);
		vec2 korngefaelle = (kornbild.rg*2.0-1.0)*KARTENGEFAELLE*drall*kornnah*mix(0.65,1.15,grob);
		vec3 putzrelief = -(vec3(t.x,0.0,t.y)*korngefaelle.x+vec3(0.0,1.0,0.0)*korngefaelle.y);
		c *= 0.97 + 0.055*(putz-0.5) + 0.05*(kalkwolke-0.5) + (kornbild.b-0.5)*1.5 + relief*tiefe*0.25;
		float laeufe = rauschen(vec2(u * 3.5, welt.y * 0.25));
		float handwerk = (1.0-max(turm,rathaus))*(1.0-smoothstep(54.0,135.0,abstand));
		// Nur etwa jedes fuenfte Haus wartet auf den Maler; die uebrigen sind gepflegt.
		float alter = smoothstep(0.76,0.98,fract(ton*5.27));
		float lasur = (kalkwolke-0.5)*0.28 + (putz-0.5)*0.16;
		c *= 1.0 + handwerk*lasur*alter - mix(0.012,0.15,alter)*smoothstep(0.55,0.85,laeufe);
		// Gezogener Fugenschnitt im Kalkputz vor den Fensterlaibungen.
		// Feuchte Fließspuren im Putz vor dem Einsetzen der Fenster.
		float kalkspur = smoothstep(0.55,0.84,laeufe+0.19*(kalkwolke-0.5));
		float kreide = handwerk*(0.02+0.26*alter);
		c *= 1.0+kreide*(0.63*(putz-0.5)-kalkspur*0.65);
		c = mix(c,c*vec3(1.12,1.035,0.88),kreide*kalkspur);
		float lage = welt.y / 0.405;
		float breite = max(0.001,fwidth(lage));
		float schnitt = abs(fract(lage+0.5)-0.5);
		float kerbe = 1.0-smoothstep(0.009,0.025+breite*0.5,schnitt);
		float stuckputz = handwerk*step(0.90,grob)*altstadt*step(farbton,0.96);
		c *= 1.0-0.29*kerbe*stuckputz*min(1.0,0.045/breite)*(1.0-smoothstep(0.25,0.65,breite));
		// Putzkorn, von Hand abgezogene Flaeche und Fugenschnitt als Relief.
		float putzhoehe = relief*mix(0.0002,0.0006,grob) + putz*mix(0.004,0.014,altstadt)*alter - 0.009*stuckputz
				*(1.0-smoothstep(0.006,0.03+breite*2.2,schnitt))*(1.0-smoothstep(0.10,0.30,breite));
		// Hausweise Materialwechsel, an die Pigmente aller Wandseiten
		// gebunden. Der Bestand am Rathaus und Turm bleibt erhalten.
		float materialwahl = fract(ton*8.463);
		float fussabdruck=max(fwidth(u),fwidth(welt.y));
		float ausbau = (1.0-max(turm,rathaus))*(1.0-smoothstep(110.0,235.0,abstand));
		if (materialwahl<0.03 && altstadt<0.5) {
			// Bretter mit schmaler Schattenfuge und wettergrauen Fasern.
			float x = u*6.5;
			float faser = rauschen(vec2(u*49.0,welt.y*0.88));
			float brett = hash21(vec2(floor(x),ton));
			float fuge = (1.0-smoothstep(0.018,0.056+fussabdruck*3.0,abs(fract(x+0.5)-0.5)))*(1.0-smoothstep(0.025,0.102,fussabdruck));
			vec3 holz = mix(vec3(0.29,0.151,0.082),vec3(0.486,0.396,0.301),ton);
			holz *= (0.72+0.28*brett+0.25*faser)*(1.0-0.63*fuge);
			c=mix(c,holz,ausbau*0.86);
			putzhoehe+=ausbau*(0.003*faser-0.009*fuge);
		}
		putzschaden(meter, ton, alter*altstadt*(1.0-max(turm,rathaus)), fwidth(u)+fwidth(welt.y), sicht, c, putzhoehe);

		// Fensterraster: Geschoss 3,25 m, Achse 2,4 m in der Altstadt (schmale
		// Buergerhaeuser), 2,7 m draussen. Fenster 0,95 x 1,55 m.
		// Harte Grenze bei ALTSTADT_R statt Mischzone: ein gemischtes Achsmass zerrt die
		// Fenster und laesst sich in Tools/fensterfelder.py nicht nachrechnen.
		float achse = distance(welt.xz, ALTSTADT_MITTE) < ALTSTADT_R ? 2.4 : 2.7;
		vec2 zelle = vec2(u / achse, (welt.y - 0.4) / 3.25);
		vec2 nr = floor(zelle);
		vec2 f = fract(zelle);
		// WandBlind (Tools/fensterfelder.py): hier passt kein ganzes Fenster auf die Wand.
		if (gebaeudeblock && abs(UV2.y-0.25)<0.1) { f.x = 0.02; }
		float h = hash21(nr + vec2(17.0,3.0) + floor(grundton.rg*73.0));
		float hs = hash21(vec2(floor(u / 14.0), 9.0));     // je Hausbreite gleich
		float nah = 1.0 - smoothstep(220.0, 380.0, abs(abstand));
		// Kantenglaettung aus der Ableitung der Zelle selbst (fract springt an der
		// Zellgrenze, seine Ableitung waere dort riesig). Faellt mehr als gut ein
		// Drittel Zelle auf einen Bildpunkt - schraeger Blick, Ferne -, wird das Raster
		// zu Rauschen: dann blendet das Muster in seinen Mittelwert (wie Mipmapping).
		vec2 fwz = fwidth(zelle);
		vec2 aa = fwz * 0.8;
		float zu_fein = smoothstep(0.18, 0.5, max(fwz.x, fwz.y));
		nah *= 1.0 - zu_fein;

		// Raster und Breite sind fest: Laeden, Fensterbaenke, Tueren und Balkone aus
		// fassadendetail.gd sitzen auf genau diesen Achsen.
		float bx = 0.475 / achse;           // halbe Fensterbreite in Zellenanteilen
		if (wohnung>0) {
			bx *= wohnung==2 || wohnung==5 ? 1.42 : (wohnung==3 ? 1.15 : 1.0);
		}
		vec2 fa = vec2(0.5 - bx, 0.27);
		vec2 fb = vec2(0.5 + bx, 0.27 + 1.55 / 3.25);
		vec2 rahmen_d = vec2(0.065 / achse, 0.065 / 3.25);
		float oeffnung = kasten(f, fa, fb, aa);
		float glasfeld = kasten(f, fa + rahmen_d, fb - rahmen_d, aa);
		// Mittelpfosten und Kaempfer (Oberlicht im oberen Viertel).
		float pfosten = step(abs(f.x - 0.5), 0.022 / achse);
		float kaempfer = step(abs(f.y - (fa.y + (fb.y - fa.y) * 0.74)), 0.022 / 3.25);
		float glas = glasfeld * (1.0 - clamp(pfosten + kaempfer, 0.0, 1.0));
		// --- Laibung mit echter Tiefe (Parallax) ---------------------------------
		// Die Wand ist flach, das Fenster nicht: das Glas sitzt 16 cm hinter der
		// Fassade. Der Blickstrahl wird in die Fensteroeffnung verfolgt; er trifft
		// entweder die Scheibe oder vorher eine der vier Laibungsflaechen. So
		// verschieben sich Rahmen und Laibung beim Vorbeigehen wie in echt.
		vec3 nach_aussen = vec3(wn.x, 0.0, wn.z);
		if (dot(nach_aussen, CAMERA_POSITION_WORLD - welt) < 0.0) nach_aussen = -nach_aussen;
		vec3 entlang = vec3(t.x, 0.0, t.y);
		vec3 strahl = normalize(welt - CAMERA_POSITION_WORLD);
		float rt = dot(strahl, entlang);
		float ry = strahl.y;
		float rn = min(dot(strahl, nach_aussen), -0.02);
		// Im flachen Winkel liefe die Laibung ins Unendliche: Tiefe dort auslaufen lassen.
		float steil = smoothstep(0.12, 0.35, -rn);
		float W = (fb.x - fa.x) * achse, H = (fb.y - fa.y) * 3.25;
		float px = (f.x - fa.x) * achse, py = (f.y - fa.y) * 3.25;
		float TIEFE = 0.16 * steil;
		float s_glas = TIEFE / -rn;
		float s_seite = 1e6;
		float seite = 0.0;  // 1 links/rechts, 2 unten, 3 oben
		if (rt < 0.0) { float sl = -px / rt; if (sl < s_seite) { s_seite = sl; seite = 1.0; } }
		if (rt > 0.0) { float sr = (W - px) / rt; if (sr < s_seite) { s_seite = sr; seite = 1.0; } }
		if (ry < 0.0) { float sb = -py / ry; if (sb < s_seite) { s_seite = sb; seite = 2.0; } }
		if (ry > 0.0) { float so = (H - py) / ry; if (so < s_seite) { s_seite = so; seite = 3.0; } }
		bool trifft_laibung = s_seite < s_glas;
		vec2 g = vec2(px + rt * s_glas, py + ry * s_glas) / vec2(W, H);   // Punkt auf der Scheibe, 0..1
		// Rahmen, Pfosten und Kaempfer liegen in der Scheibenebene.
		float r_rand = step(g.x, 0.07) + step(0.93, g.x) + step(g.y, 0.045) + step(0.955, g.y);
		float r_pfosten = step(abs(g.x - 0.5), 0.025) * step(g.y, 0.74);
		float r_kaempfer = step(abs(g.y - 0.74), 0.022);
		if (wohnung==0 && altstadt<0.35 && hausart>0.45) {
			r_pfosten = step(abs(g.x-(hausart>0.76 ? 0.34 : 0.5)),0.024);
			r_kaempfer = 0.0;
		}
		if (wohnung>0) {
			float teilung = wohnung==2 ? 0.33 : (wohnung==5 ? 0.67 : 0.50);
			r_pfosten = (wohnung==3 ? 0.0 : 1.0-step(0.023,abs(g.x-teilung)));
			if (wohnung==5) { r_pfosten=max(r_pfosten,1.0-step(0.018,abs(g.x-0.33))); }
			r_kaempfer *= wohnung==1 || wohnung==4 ? 1.0 : 0.0;
		}
		// Schmale Sprossen an historischen Kreuzstockfenstern.
		float buergerhaus = altstadt*(1.0-max(turm,rathaus));
		if (buergerhaus>0.5 && hausart<0.73 && wohnung==0) {
			float sprosse = 1.0-smoothstep(0.008,0.011+fwz.y*1.6,abs(g.y-0.394));
			r_kaempfer = max(r_kaempfer,sprosse*(1.0-smoothstep(0.008,0.028,fwz.y)));
			if (hausart<0.38) { r_pfosten = step(abs(g.x-0.5),0.022); }
		}
		float im_rahmen = clamp(r_rand + r_pfosten + r_kaempfer, 0.0, 1.0);
		// Laibung: Putz, oben im Schatten des Sturzes, unten die Fensterbank innen.
		vec3 laibung = mix(c, vec3(0.80, 0.78, 0.74), 0.5) * (seite == 3.0 ? 0.45 : (seite == 2.0 ? 0.95 : 0.70));
		// Faschenbreite nach Haus, mit festem Raster für die Anbauteile.
		float stilanteil = (1.0-max(rathaus,turm))*(wohnung==0 ? 1.0 : 0.0)*nah;
		float breite_fasche = mix(0.13,ton<0.32 ? 0.065 : (ton<0.68 ? 0.155 : 0.20),stilanteil);
		vec2 fasche_d = breite_fasche/vec2(achse,3.25);
		float fasche = kasten(f, fa - fasche_d, fb + fasche_d, aa) * (1.0 - oeffnung);
		// Fensterbank aus Blech oder Stein, etwas breiter.
		float bank = kasten(f, vec2(fa.x - 0.07 / achse, fa.y - 0.055 / 3.25), vec2(fb.x + 0.07 / achse, fa.y), aa);
		// Unter jeder Fensterbank laeuft im Lauf der Jahre ein Regenschatten herab.
		float regen = step(fa.x, f.x) * step(f.x, fb.x) * smoothstep(fa.y - 0.30, fa.y - 0.02, f.y) * step(f.y, fa.y);
		// Fensterlaeden gibt es nur ausserhalb der Altstadt.
		// Fensterlaeden sind echte Geometrie (scripts/fassadendetail.gd), hier nicht mehr gemalt.
		vec3 wand = c;
		// Gezogene Putzprofile mit Schattenfuge und flachen Fensterstürzen.
		float band = kasten(f,vec2(-1.0,0.065),vec2(2.0,0.10),aa);
		float kante = kasten(f,vec2(-1.0,0.043),vec2(2.0,0.065),aa);
		float sturz = kasten(f,vec2(fa.x-0.087,fb.y+0.028),vec2(fb.x+0.087,fb.y+0.066),aa);
		float stuckanteil = (1.0-zu_fein)*max(altstadt*step(0.42,hausart),step(0.94,hausart))*(1.0-max(turm,rathaus));
		// Abtropfspuren beginnen an den beiden Enden der Fensterbank.
		float unter_bank = (fa.y-f.y)*3.25;
		float tropfen = abs(abs(f.x-0.5)-bx)*achse;
		float spur = (1.0-smoothstep(0.018,0.115+aa.x*achse,tropfen))*step(0.0,unter_bank)
				*(1.0-smoothstep(0.0,0.28+0.55*laeufe,unter_bank));
		wand *= 1.0 - 0.13 * regen - 0.22*spur*nahe_wand - 0.29*kante*stuckanteil;
		// Flanken des Reliefs mindestens drei Bildpunkte breit: die Ableitung laeuft ueber Paare
		// von Bildpunkten, schmalere Kanten zerfielen in Striche.
		vec2 flanke = aa*3.0+vec2(0.012/achse,0.012/3.25);
		float h_fasche = kasten(f,fa-fasche_d,fb+fasche_d,flanke);
		float h_band = kasten(f,vec2(-1.0,0.065),vec2(2.0,0.10),vec2(1.0,flanke.y));
		float h_sturz = kasten(f,vec2(fa.x-0.087,fb.y+0.028),vec2(fb.x+0.087,fb.y+0.066),flanke);
		float h_grob = 1.0-smoothstep(0.02,0.06,max(aa.x,aa.y));
		hoehe = (1.0-oeffnung)*(putzhoehe*(1.0-0.75*fasche) + h_grob*(0.022*h_fasche*(1.0-turm)
				+ stuckanteil*(0.030*h_band+0.045*h_sturz)));
		feinrelief += putzrelief*(1.0-oeffnung)*(1.0-0.8*fasche)*(1.0-turm);
		wand = mix(wand,vec3(0.89,0.83,0.69),stuckanteil*(0.55*band+0.75*sturz));
		wand = mix(wand, mix(wand, vec3(0.78, 0.76, 0.72), 0.45), fasche);
		// Schmale Natursteinrahmen, helle Kalkfaschen oder getönter Reibeputz.
		vec3 einfassung = ton<0.14 ? vec3(0.50,0.48,0.43) :
			(ton<0.78 ? vec3(0.84,0.82,0.76) : c*vec3(0.74,0.72,0.70));
		wand = mix(wand,einfassung,0.80*fasche*stilanteil);
		float bruestung = kasten(f,vec2(fa.x-fasche_d.x,0.115),vec2(fb.x+fasche_d.x,0.24),aa);
		wand = mix(wand,c*vec3(0.73,0.68,0.59),bruestung*stilanteil*step(0.79,ton)*(1.0-altstadt));
		wand = mix(wand, mix(vec3(0.55,0.55,0.54),vec3(0.29,0.31,0.30),stilanteil*step(0.68,ton)), bank);
		// Kassetten im Bruestungsfeld, mit abgesetzter Schatten- und Lichtkante.
		// Blindfelder behalten den Putz. Das Raster ist an die Fensterbank gebunden.
		float detailgrad = handwerk*(1.0-zu_fein);
		if (detailgrad>0.0 && f.x>0.025 && f.x<0.975) {
			vec2 feld = vec2(abs(f.x-0.5)*achse, (f.y-0.177)*3.25);
			vec2 weich = max(aa*vec2(achse,3.25),vec2(0.002));
			if (altstadt>0.5 && wohnung==0) {
				float breite_feld = bx*achse+0.108;
				float aussen = kasten(feld,vec2(-1.0,-0.19),vec2(breite_feld,0.19),weich);
				float innen = kasten(feld,vec2(-1.0,-0.142),vec2(breite_feld-0.052,0.142),weich);
				float raute = feld.x*0.52+abs(feld.y);
				float reliefband = hausart<0.26 && mod(nr.y,2.0)<1.0 ? 1.0-smoothstep(0.082,0.097+weich.y,raute) : 0.0;
				vec3 kalkstein = vec3(0.86,0.786,0.64)*(0.95+0.1*putz);
				vec3 grund = mix(kalkstein,c*0.72,innen*(1.0-reliefband));
				grund *= 1.0-0.22*step(0.106,feld.y)*innen;
				wand = mix(wand,grund,detailgrad*aussen*(hausart<0.18 ? 0.88 : 0.0));
				float h_aussen = kasten(feld,vec2(-1.0,-0.19),vec2(breite_feld,0.19),weich*3.0+0.01);
				float h_innen = kasten(feld,vec2(-1.0,-0.142),vec2(breite_feld-0.052,0.142),weich*3.0+0.01);
				hoehe += (hausart<0.18 ? h_grob : 0.0)*(0.020*h_aussen-0.016*h_innen*(1.0-reliefband));
			} else if (wohnung>0 || ton>0.95) {
				// Wohnzeilen: schmale Laerchenbretter oder farbige Keramikfelder.
				float schirm = kasten(feld,vec2(-1.0,-0.31),vec2(bx*achse+0.108,0.231),weich);
				float brett = (f.x-0.5)*achse/0.116;
				float spalt = abs(fract(brett+0.5)-0.5);
				float latten = 1.0-smoothstep(0.025,0.06+weich.x*3.0,spalt);
				vec3 holz = vec3(0.395,0.213,0.097)*(0.91+0.16*laeufe+0.14*putz);
				holz *= 1.0-0.44*latten*(1.0-smoothstep(0.024,0.072,weich.x));
				vec3 keramik = mix(vec3(0.128,0.245,0.235),vec3(0.37,0.141,0.075),step(0.8,ton));
				vec3 tafel = (wohnung==2 || hausart<0.46) ? holz : keramik*(0.91+putz*0.17);
				wand = mix(wand,tafel,schirm*detailgrad*0.84);
				float h_schirm = kasten(feld,vec2(-1.0,-0.31),vec2(bx*achse+0.108,0.231),weich*3.0+0.01);
				float h_latte = (1.0-smoothstep(0.02,0.08+weich.x*9.0,spalt))*(1.0-smoothstep(0.012,0.03,weich.x));
				hoehe += h_grob*h_schirm*(0.018-((wohnung==2 || hausart<0.46) ? 0.012*h_latte : 0.0));
			}
		}
		// Weisse Rahmen, Pfosten, Kaempfer.
		// Die Oeffnung zeigt, was der Strahl in ihr trifft: Laibung, Rahmen oder Glas.
		vec3 im_loch;
		float loch_glas = 0.0;
		vec3 scheibe = vec3(0.14,0.17,0.18);
		vec3 zimmerlicht = vec3(0.0);
		if (oeffnung > 0.0 && !trifft_laibung && im_rahmen < 0.5) {
			wohnraum(clamp(g,vec2(0),vec2(1)), -vec2(rt,ry)/max(0.25,-rn), -rn,
				reflect(strahl,nach_aussen).y, h, false, nacht, scheibe, zimmerlicht);
			strassenreflex(welt,nach_aussen,strahl,nacht,scheibe,zimmerlicht);
			// Teilweise geschlossene Rollos im Wohngebiet. Je Fenster stabil.
			float rollo = step(0.74,h)*(1.0-altstadt)*detailgrad;
			float saum = 0.28+0.61*fract(h*28.7);
			float stoff = smoothstep(saum-0.012,saum+0.012,g.y)*rollo;
			float rippe = cos(g.y*164.0)*(1.0-smoothstep(0.003,0.011,fwz.y));
			scheibe = mix(scheibe,vec3(0.45,0.414,0.35)*(0.9+0.14*rippe),stoff);
			zimmerlicht *= 1.0-0.86*stoff;
		}
		vec3 profilfarbe = hausart < 0.16 ? vec3(0.112,0.17,0.16) :
			(hausart>0.82 ? vec3(0.28,0.145,0.085) : vec3(0.80,0.79,0.72));
		if (wohnung>0) {
			if (wohnung==2 || wohnung==4) { profilfarbe = wohnung==2 ? vec3(0.29,0.22,0.15) : vec3(0.19,0.23,0.23); }
		}
		if (trifft_laibung) {
			im_loch = laibung;
		} else if (im_rahmen > 0.5) {
			im_loch = profilfarbe;
		} else {
			im_loch = scheibe;
			loch_glas = 1.0;
		}
		wand = mix(wand, im_loch, oeffnung);
		glas = oeffnung * loch_glas;
		leuchten += zimmerlicht * glas * nah;

		// Rathaus: weisse Stuckpilaster zwischen den Achsen und geschwungene
		// Fensterverdachungen ueber jedem Fenster.
		if (rathaus > 0.0) {
			float pilaster = 1.0 - kasten(f, vec2(0.10, -1.0), vec2(0.90, 2.0), aa);
			float dach_y = fb.y + fasche_d.y + 0.015;
			float verdachung = kasten(f, vec2(fa.x - 0.18 / achse, dach_y), vec2(fb.x + 0.18 / achse, dach_y + 0.05), aa);
			float bogen = step(length(vec2((f.x - 0.5) * achse, (f.y - dach_y - 0.05) * 3.25) * vec2(1.0, 2.2)), 0.55)
					* step(dach_y + 0.05, f.y);
			float stuck = clamp(pilaster + verdachung + bogen, 0.0, 1.0) * (1.0 - oeffnung) * rathaus;
			wand = mix(wand, vec3(0.93, 0.92, 0.88), stuck);
		}
		// Mittelwert des Rasters fuer die Ferne: Putz, Faschen und dunkle Scheiben anteilig.
		float anteil_fenster = (fb.x - fa.x) * (fb.y - fa.y);
		vec3 mittel = mix(mix(c, vec3(0.74, 0.72, 0.68), 0.12), vec3(0.08, 0.085, 0.09), anteil_fenster * 0.8);
		c = mix(mix(c, mittel, zu_fein), wand, nah);
		float nachbar = strassenspiegel(welt);
		rau = mix(rau, 0.19-0.084*nachbar, glas * nah);
		spek = mix(spek, 0.44+0.50*nachbar, glas * nah);
		// Nachts brennt in gut jedem dritten Fenster Licht: warm, verschieden hell, hinter
		// dem Store gedaempft. In der Ferne als Mittelwert, damit die Stadt nicht erlischt.
		leuchten += vec3(1.0,0.68,0.42) * nacht * anteil_fenster * 0.08 * (1.0-nah) * (1.0-turm);

		// Schmalzturm: Kalktuff und Backstein.
		if (turm > 0.0) {
			// Uhr, Dach und Laterne stehen im Modell schmalzturm.gd.
			float ziegeltiefe;
			vec3 turmfarbe = turmziegel(u, welt.y, ziegeltiefe);
			c = mix(c, turmfarbe, turm);
			hoehe = mix(hoehe, ziegeltiefe, turm);
			rau = mix(rau, 0.85, turm);
			spek = mix(spek, 0.3, turm);
		}
	} else if (art == 3 && abs(wn.y) < 0.97) {
		// Schraege Flaechen in Wand- und Giebelabschnitten sind Dachflaechen: der
		// Exporter legt bei Reihenhaeusern mit Zwerchgiebeln einen Teil der
		// Dachschraegen mit der Giebelfarbe an. Sie standen als graue Dreiecke
		// zwischen den Ziegeldaechern. Jetzt Ziegel in der Dachfarbe der Palette.
		vec3 ziegel = kraeftig(mix(vec3(0.25, 0.072, 0.035) * 1.3, vec3(0.40, 0.13, 0.06), 0.35), 0.85);
		c = dachziegel(ziegel, u, welt, abstand, altstadt, n, mat3(VIEW_MATRIX), t);
		rau = 0.7;
	} else if (art == 3) {
		// Waagerechte Teile (Gesimse, Simse): weiss abgesetzt wie auf den Fotos.
		c = mix(kraeftig(c, 0.5) * 0.85, vec3(0.70, 0.68, 0.64), 0.4);
	} else if (art == 4) {
		// === Dach: Biberschwanz =================================================
		// Auf den Fotos leuchtend orangerot; die Palette der Daten liegt nach der
		// Umrechnung bei Braunrot. Deshalb Richtung Ziegelorange angehoben.
		// Gealterter Ton: von weitem rot, aus der Naehe ein Gemisch aus Rot,
		// Braun und verwittertem Grau.
		// Graue Dachfarben der Daten (Schiefer, Blech) werden in der Altstadt zu
		// Ziegel: dort sind praktisch alle Daecher gebrannter Ton. Sonst standen
		// bei den Reihenhaeusern hellgraue Schraegen zwischen den roten.
		float grau_dach = 1.0 - smoothstep(0.03, 0.10, max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)));
		c = mix(c, vec3(0.25, 0.075, 0.038), grau_dach * altstadt);
		vec3 ziegel = kraeftig(mix(c * 1.3, vec3(0.40, 0.13, 0.06), 0.35), 0.85);
		// Zusammenhängende Ziegeldeckung der vier Häuser gegenüber dem Holzbau.
		vec2 haus = welt.xz-vec2(-1694.99,30.56);
		vec2 reihe = vec2(dot(haus,vec2(0.312,0.950)),dot(haus,vec2(0.950,-0.312)));
		if (reihe.x > -0.8 && reihe.x < 30.75 && reihe.y > -0.75 && reihe.y < 14.3) {
			ziegel = vec3(0.42,0.128,0.065)*(0.95+0.08*rauschen(welt.xz*0.34));
		}
		if (abs(wn.y) > 0.97) {
			c = vec3(0.30, 0.29, 0.27) * (0.8 + 0.25 * rauschen(welt.xz * 3.0));  // Flachdach, Kies
		} else {
			c = dachziegel(ziegel, u, welt, abstand, altstadt, n, mat3(VIEW_MATRIX), t);
		}
		rau = 0.7;
#endif
	} else if (art == 5 || (art == 6 && altstadt > 0.5)) {
		// === Pflaster ==========================================================
		// Plaetze im Segmentbogen, Gassen und Gehwege der Altstadt ebenso;
		// draussen Gehwegplatten.
		float nah = 1.0 - smoothstep(70.0, 170.0, abs(abstand));
		vec3 granit = vec3(0.17, 0.165, 0.155);
		if (am_hauptplatz(welt.xz)) {
#ifdef STADTBODEN
			flechtpflaster(welt.xz,abstand,c,rau,feinrelief);
			platzdetails(welt.xz,abstand,c,rau,feinrelief);
#else
			vec2 e1 = vec2(0.97,0.24), e2 = vec2(-0.24,0.97);
			vec4 karte = texture(reihenkarte,vec2(dot(welt.xz,e1),dot(welt.xz,e2))/5.6);
			karte.b = mix(0.460,karte.b,mix(0.55,1.0,1.0-karte.a));
			c = pflasterkarte(karte,vec3(0.248,0.242,0.229),0.460,welt.xz,e1,e2,abstand,feinrelief,rau);
#endif
		} else if (altstadt > 0.5) {
			// Bei flachem Blick über die Brücke deckt ein Pixel mehrere
			// Granitsteine ab. Dann nur die gemittelte Steinfarbe zeichnen.
			// (das uebernehmen die Mipstufen der Karte).
			vec4 karte = texture(bogenkarte,welt.xz/3.0);
			c = pflasterkarte(karte,vec3(0.134,0.137,0.141),0.410,welt.xz,vec2(1.0,0.0),vec2(0.0,1.0),
					abstand,feinrelief,rau);
		} else {
			vec2 p = welt.xz / 0.30;
			vec2 fs = fract(p);
			float platte = hash21(floor(p));
			float fuge = smoothstep(0.0, 0.04, fs.x) * smoothstep(0.0, 0.04, fs.y);
			c = vec3(0.300, 0.296, 0.283) * (0.88 + 0.16 * platte) * mix(0.6, 1.0, mix(1.0, fuge, nah));
			rau = 0.85;
		}
	} else if (art == 6) {
		// === Asphalt: Koernung, ausgebesserte Flecken ============================
		float k = rauschen(welt.xz * 0.9);
		float flicken = smoothstep(0.66, 0.72, rauschen(welt.xz * 0.12));
		c = vec3(0.11, 0.11, 0.115) * (0.85 + 0.3 * k);
		c = mix(c, vec3(0.075, 0.075, 0.08), flicken * 0.7);
		c *= 0.92 + 0.12 * wert(welt.xz * 18.0);
		rau = 0.8;
#ifndef STADTBODEN
	} else if (art == 7 && wandart == 1) {
		// === Kamin: Klinker im Laeuferverband, oben verrusst, Kopfplatte aus Moertel ==
		if (grundton.g > 0.45 && grundton.b < grundton.g*0.7) {
			rau = 0.35;                       // Turmkreuz: vergoldet
		} else if (abs(wn.y) > 0.35) {
			c = vec3(0.24,0.235,0.22)*(0.8+0.35*rauschen(welt.xz*5.0));
		} else {
			vec2 z = vec2(u/0.25,welt.y/0.077);
			z.x += 0.5*mod(floor(z.y),2.0);
			vec2 zw = max(fwidth(vec2(u/0.25,welt.y/0.077)),vec2(0.001));
			vec2 k = min(fract(z),1.0-fract(z));
			float stein = smoothstep(0.015,0.04+zw.x*1.5,k.x)*smoothstep(0.05,0.12+zw.y*1.5,k.y);
			float fein = 1.0-smoothstep(0.25,0.8,max(zw.x,zw.y));
			float brand = hash21(floor(z)+floor(welt.xz*0.2));
			vec3 ziegel = mix(vec3(0.21,0.079,0.048),vec3(0.35,0.158,0.092),brand);
			vec3 mittel = vec3(0.265,0.125,0.082);
			c = mix(mittel,mix(vec3(0.31,0.29,0.25),ziegel,stein),fein);
			c *= 0.80+0.36*rauschen(vec2(u*1.7,welt.y*0.8));
			hoehe = (0.007*stein+0.003*brand)*fein;
		}
		rau = max(rau,0.35);
	} else if (art == 7) {
		// === Sockel: Naturstein in Quadern =======================================
		vec2 block = vec2(u/0.9,welt.y/0.45);
		vec2 pixel = max(fwidth(block),vec2(0.001));
		block.x += 0.5*mod(floor(block.y),2.0);
		vec2 kante = min(fract(block),1.0-fract(block));
		vec2 stein = smoothstep(vec2(0.008,0.016)-pixel*0.5,vec2(0.008,0.016)+pixel*0.5,kante);
		float nah = 1.0-smoothstep(0.2,0.68,max(pixel.x,pixel.y));
		float sorte = streckenkorn(floor(block));
		vec3 fels = mix(vec3(0.255,0.265,0.27),vec3(0.39,0.345,0.275),sorte);
		float ader = rauschen(vec2(u*1.6,welt.y*7.0+u*0.83)+sorte);
		// Wohnhaeuser stehen auf einem grau gestrichenen Putzsockel. Gequaderter
		// Naturstein bleibt der Altstadt vorbehalten, dort in grossen Hausabschnitten.
		float naturstein = altstadt*step(0.62,hash21(floor(welt.xz/17.0)+5.0));
		vec3 sockelputz = mix(vec3(0.27,0.265,0.25),vec3(0.36,0.345,0.315),hash21(floor(welt.xz/23.0)));
		vec4 sockelkorn = texture(putzkarte,vec2(u,welt.y)/2.4);
		float korn_s = (sockelkorn.b-0.5)*18.0;
		vec2 sockelgefaelle = (sockelkorn.rg*2.0-1.0)*KARTENGEFAELLE*(1.0-smoothstep(18.0,70.0,abstand))*(1.0-naturstein);
		feinrelief -= vec3(t.x,0.0,t.y)*sockelgefaelle.x+vec3(0.0,1.0,0.0)*sockelgefaelle.y;
		float spritzer = smoothstep(0.42,0.80,rauschen(vec2(u*1.9,welt.y*3.1)));
		sockelputz *= (1.0+0.055*korn_s*nah)*(1.0-0.13*spritzer);
		c = mix(vec3(0.30,0.292,0.26),fels*(0.76+0.36*ader)*(0.65+0.35*stein.x*stein.y),nah);
		c = mix(sockelputz,c,naturstein);
		rau = 0.9;
		if (sicht>0.0 && naturstein>0.5) {
			hoehe = steinhoehe(kante,vec2(u,welt.y),sorte,ader)*nah;
			// Moos und Schmutz sitzen in den Fugen, abgestossene Kanten sind heller.
			float tal = 1.0-smoothstep(0.0,0.12,min(kante.x*2.0,kante.y));
			c = mix(c,vec3(0.105,0.112,0.072),0.42*tal*smoothstep(0.42,0.75,rauschen(vec2(u,welt.y)*1.3))*nah*sicht);
		}
	} else if (art == 8) {
		// === Ladenzone: Schaufenster ============================================
		// Je Joch 3,4 m: ein Pfeiler im Hausputz, dann das Schaufenster mit
		// schmalem dunklem Rahmen.
		float joch = u / 3.4;
		float jn = floor(joch);
		float fj = fract(joch);
		// Zwei benachbarte Auslagen teilen Ausbau und Sortiment. Parallele
		// Straßenseiten bekommen anhand der Wandebene eigene Varianten.
		float ebene = round(dot(welt.xz,vec2(-t.y,t.x))*0.5);
		vec2 adresse = vec2(floor(jn*0.5),ebene);
		// Ein Sortiment pro Ladenpaar, leicht versetzte Ware je Auslage.
		float handel = ladenzufall(adresse+7.0);
		float hj = 0.67*handel+0.33*ladenzufall(vec2(jn,ebene));
		float lackwahl = ladenzufall(adresse+47.0);
		float bauart = ladenzufall(adresse+23.0);
		float detailgrad = 1.0-smoothstep(34.0,76.0,abstand);
		float feld_x = (fj-0.12)/0.88;
		vec3 lack = handel<0.22 ? vec3(0.028,0.155,0.112) :
			(handel<0.40 ? vec3(0.39,0.098,0.044) :
			(handel<0.61 ? vec3(0.64,0.51,0.33) :
			(handel<0.80 ? vec3(0.075,0.163,0.24) : vec3(0.226,0.045,0.072))));
		lack *= 0.85+0.32*lackwahl;
		float pfeiler = step(fj, 0.12);
		float rahmen = step(0.12, fj) * (step(fj, 0.145) + step(0.975, fj));
		float sprosse = step(abs(fj - 0.56), 0.007) * step(bauart, 0.32);
		if (bauart>0.76) {
			sprosse = step(abs(abs(feld_x-0.5)-0.31),0.009);
		}
		vec3 pfeilerfarbe = vec3(0.70, 0.66, 0.60) * (0.9 + 0.12 * rauschen(vec2(u, welt.y) * 3.0));
		vec3 innen = mix(vec3(0.018, 0.022, 0.028), vec3(0.16, 0.11, 0.06), hj * 0.35);
		vec3 auslagenlicht = vec3(0.0);
		if (abstand<90.0 && abs(wn.y)<0.20 && fj>0.12) {
			vec3 v = normalize(CAMERA_POSITION_WORLD-welt);
			vec2 versatz = vec2(dot(v.xz,t),v.y)/max(0.25,abs(dot(v,wn)));
			vec3 auslage;
			ladenraum(vec2((fj-0.12)/0.88,UV.y),versatz,hj,nacht,auslage,auslagenlicht);
			vec3 lot = normalize(vec3(wn.x,0.0,wn.z));
			lot *= dot(v,lot)<0.0 ? -1.0 : 1.0;
			float cosinus = clamp(dot(v,lot),0.14,1.0);
			vec3 szene = glasumfeld(welt,reflect(-v,lot),lot,cosinus);
			float spiegelanteil = (0.13+0.46*pow(1.0-cosinus,3.0))*(1.0-nacht);
			auslage *= 1.0-spiegelanteil;
			auslagenlicht = mix(auslagenlicht,szene,spiegelanteil*(1.0-0.94*strassenspiegel(welt)));
			float sichtbar=1.0-smoothstep(52.0,90.0,abstand);
			innen=mix(innen,auslage,sichtbar);
			auslagenlicht*=sichtbar;
		}
		vec3 rahmenfarbe = mix(vec3(0.08, 0.08, 0.08), vec3(0.80, 0.80, 0.78), step(0.55, hj));
		// Holzkassetten, Messingleiste und Oberlicht auf der lokalen
		// Ladenhöhe. Keine waagerechten Schnitte quer durch die Steigung.
		float hoch = UV.y;
		float bogen = max(0.0,1.0-4.0*(feld_x-0.5)*(feld_x-0.5));
		float querholz = bauart<0.32 ? 0.69+0.16*bogen : (bauart<0.76 ? 0.84 : 0.70);
		float licht = step(querholz,hoch)*step(hoch,0.94);
		float stege = step(abs(fract(feld_x*(bauart<0.32 ? 8.0 : 4.0))-0.5),0.035)*licht*detailgrad;
		float sockel = mix(0.075,0.21,lackwahl);
		float kopf = bauart<0.32 ? 0.91 : 0.86;
		float holz = max(step(hoch,sockel),step(kopf,hoch));
		float stab = max(step(abs(hoch-querholz),0.017),stege);
		// Stoffrollo hinter dem Glas, mit Bogenkante und Schatten auf der Auslage.
		float stoff = 0.0;
		if (bauart>=0.32 && bauart<0.68) {
			// Webkante und Rapport je Laden, nicht je Fensterscheibe.
			float rapport = feld_x*6.283185*floor(4.0+4.0*lackwahl);
			float rand = 0.71+0.026*cos(rapport)*step(0.43,bauart)-0.11*hj;
			stoff = smoothstep(rand-0.005,rand+0.005,hoch)*step(hoch,querholz);
			float streifen = mix(0.5,smoothstep(-0.08,0.08,cos(rapport)),detailgrad);
			if (bauart<0.43) {
				streifen = 0.13+0.78*(1.0-smoothstep(0.012,0.021,hoch-rand));
			}
			innen *= 0.71+0.29*smoothstep(0.0,0.09,rand-hoch);
			innen = mix(innen,mix(lack*1.32,vec3(0.66,0.56,0.39),streifen),stoff);
		}
		// Emailliertes Kopfbrett mit goldener Zierlinie und Rautenmedaillon.
		float gold = step(abs(hoch-sockel),0.007);
		vec2 mitte = vec2((feld_x-0.5)*1.15,hoch-(kopf+1.0)*0.5);
		float raute = abs(mitte.x)+abs(mitte.y);
		float linie = max(abs(mitte.y)-0.004,0.071-abs(mitte.x));
		float ornament = min(abs(raute-0.033)-0.004,max(linie,abs(mitte.x)-0.44));
		float email = 1.0-smoothstep(-0.003,0.003+fwidth(hoch),ornament);
		stab *= 1.0-holz;
		rahmenfarbe = mix(lack,rahmenfarbe,0.21);
		c = innen * (1.05 + 0.43*hj) + licht*vec3(0.067,0.086,0.102);
		// Lackierte Bretter mit eingesetzten Kassetten und heller Innenfase.
		float teilung = feld_x*(bauart<0.5 ? 3.0 : 5.0);
		vec2 feld = abs(vec2(fract(teilung),hoch/sockel)-0.5);
		float randfeld = max(feld.x-0.405,feld.y-0.345);
		float aa_feld = max(0.01,max(fwidth(teilung),fwidth(hoch)/sockel)*0.6);
		float falz = 1.0-smoothstep(0.015,0.035+aa_feld,abs(randfeld));
		float fase = falz*min(1.0,0.042/aa_feld)*detailgrad;
		float maserung = wert(vec2(u*36.0,welt.y*2.7))-0.5;
		c = mix(c,lack*(0.91+0.21*maserung*detailgrad+fase*mix(-0.51,0.47,step(0.0,randfeld))),holz);
		c = mix(c,vec3(0.77,0.54,0.235),max(gold,email*holz*detailgrad));
		c = mix(c, rahmenfarbe, clamp(rahmen + sprosse + stab, 0.0, 1.0));
		// Unterschiedliche Ladenkoepfe: Messingrosette, gerahmtes
		// Emailfeld oder Konsolen mit schmalem Gesims.
		float leiste = abs(hoch-0.972);
		if (bauart>0.36 && hoch>kopf && feld_x>0.0) {
			vec2 q = vec2((feld_x-0.5)*1.26,hoch-0.927);
			float zierrand = abs(max(abs(q.x)-0.515,abs(q.y)-0.042));
			float steg = 1.0-smoothstep(0.003,0.007+aa_feld*0.04,zierrand);
			vec3 innenlack = mix(lack*0.52,vec3(0.76,0.61,0.35),steg);
			if (bauart>0.72) {
				float konsole = step(0.517,abs(q.x))*step(abs(q.x),0.56);
				innenlack = mix(lack,vec3(0.68,0.50,0.23),max(konsole,step(leiste,0.009)));
			}
			c = mix(c,innenlack,detailgrad);
		}
		// Flache Steinpfeiler mit seitlicher Schattenfuge und Kapitell.
		float nut = smoothstep(0.0,0.018,fj)*(1.0-smoothstep(0.096,0.12,fj));
		pfeilerfarbe *= 0.68+0.32*nut;
		pfeilerfarbe *= 1.0-0.28*step(abs(hoch-0.831),0.014);
		c = mix(c, pfeilerfarbe, pfeiler);
		// Rahmen, Kopfbrett, Kaempfer und Kassetten als Relief mit weichen Flanken.
		vec2 hw = vec2(fwidth(u)/3.0,fwidth(hoch))*3.0+vec2(0.004,0.005);
		float h_rand = max(1.0-smoothstep(0.028,0.028+hw.x,feld_x),smoothstep(0.972-hw.x,0.972,feld_x));
		float h_holz = max(1.0-smoothstep(sockel,sockel+hw.y,hoch),smoothstep(kopf-hw.y,kopf,hoch));
		float h_quer = 1.0-smoothstep(0.012,0.02+hw.y,abs(hoch-querholz));
		float h_kassette = (1.0-smoothstep(-0.07-aa_feld*2.0,0.0,randfeld))*(1.0-smoothstep(sockel*0.93,sockel,hoch));
		float h_pfeiler = smoothstep(0.0,0.012+hw.x,fj)*(1.0-smoothstep(0.108-hw.x,0.12,fj));
		hoehe = pfeiler>0.5 ? 0.045*h_pfeiler : max(0.030*h_rand,max(0.022*h_holz,0.018*h_quer))
				-0.013*h_kassette+0.0012*maserung*holz;
		float glas = (1.0-pfeiler)*(1.0-holz)*(1.0-gold)*(1.0-clamp(rahmen+sprosse+stab,0.0,1.0));
		float gasse = strassenspiegel(welt);
		rau = mix(0.85, 0.12-0.035*gasse, glas);
		spek = mix(0.3, 0.5+0.44*gasse, glas);
		leuchten += auslagenlicht * glas * (1.0-stoff);
	} else if (art == 9) {
		// === Tuer: senkrechte Bretter, dunkles Holz ================================
		float brett = fract(u / 0.13);
		float fuge = smoothstep(0.0, 0.08, brett) * smoothstep(1.0, 0.92, brett);
		float maser = wert(vec2(u * 30.0, welt.y * 2.0));
		c = c * (0.75 + 0.25 * fuge) * (0.85 + 0.25 * maser);
		rau = 0.7;
#endif
	}
#ifndef STADTBODEN
	if (art == 11) {
		// === Flachdach: Kies (hell), Bitumenbahnen (dunkel) oder Gruendach (gruen) ==========
		float k = rauschen(welt.xz * 4.0);
		if (c.g > c.r * 1.15) {
			c *= 0.72 + 0.5 * rauschen(welt.xz * 1.3);
			c = mix(c, vec3(0.42, 0.20, 0.12), smoothstep(0.62, 0.8, rauschen(welt.xz * 0.7 + 3.0)) * 0.6);
		} else if (dot(c, vec3(0.33)) < 0.25) {
			float bahn = fract(dot(welt.xz, vec2(0.7071)) / 1.0);
			c *= (0.9 + 0.1 * k) * (1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.03, min(bahn, 1.0 - bahn))));
		} else {
			c *= 0.78 + 0.35 * k * (0.7 + 0.3 * wert(welt.xz * 25.0));
		}
		c *= 1.0 - 0.15 * smoothstep(0.6, 0.9, rauschen(welt.xz * 0.12));
		rau = 0.95;
	}
	if (art == 12) {
		// Lichtband: Stegplatten, milchig, senkrechte Stege.
		float steg = fract(u / 0.04);
		c = vec3(0.78, 0.80, 0.80) * (0.9 + 0.1 * smoothstep(0.2, 0.5, abs(steg - 0.5)));
		rau = 0.35;
		spek = 0.6;
	}
	if (art == 13) {
		// Sektional- und Garagentor: waagerechte Paneele mit Sicken.
		float paneel = fract(welt.y / 0.5);
		float sicke = 1.0 - smoothstep(0.0, 0.06, min(paneel, 1.0 - paneel));
		float rille = fract(welt.y / 0.125);
		c *= (1.0 - 0.3 * sicke) * (0.95 + 0.05 * smoothstep(0.3, 0.5, abs(rille - 0.5)));
		rau = 0.45;
		spek = 0.5;
	}
	if (art == 10) {
		// === Echtes Dach ========================================================
		// Form aus dem amtlichen LoD2, Farbe je Haus aus dem Orthofoto. Kraeftige
		// Toene sind gebrannter Ton (Biberschwanz), graue sind Blech mit Stehfalz
		// in Fallrichtung oder Kies auf dem Flachdach. Nichts wird umgefaerbt:
		// das Dach hat die Farbe, die es in Landsberg hat.
		float satt = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
		if (abs(wn.y) > 0.97) {
			c *= 0.80 + 0.25 * rauschen(welt.xz * 3.0);
			rau = 0.92;
		} else {
			float ton = smoothstep(0.035, 0.09, satt);
			vec3 ziegel = dachziegel(c * 0.95, u, welt, abstand, altstadt, n, mat3(VIEW_MATRIX), t);
			float bahn = u / mix(0.43,0.68,hash21(floor(grundton.rg*255.0+0.5)));
			float falz = fract(bahn);
			float kante = smoothstep(0.0, 0.04, falz) * (1.0-smoothstep(0.93, 1.0, falz));
			kante = mix(kante,0.945,smoothstep(0.08,0.42,fwidth(bahn)));
			float nah = 1.0 - smoothstep(120.0, 360.0, abstand);
			vec3 blech = c * mix(1.0, (0.80 + 0.20 * kante) * (0.94 + 0.10 * wert(vec2(u * 1.8, welt.y * 0.25))), nah);
			c = mix(blech, ziegel, ton);
			rau = mix(0.42, 0.72, ton);
			spek = mix(0.45, 0.25, ton);
		}
	}
#ifndef HAUSBLOCK
	if (welt.x>43.0 && welt.x<57.0 && welt.z>-25.0 && welt.z< -12.0) {
		vec2 p=welt.xz-vec2(49.74,-18.59);
		float lauf=dot(p,vec2(0.9265,0.3763));
		float quer=abs(dot(p,vec2(-0.3763,0.9265)))/0.86;
		float h=(welt.y-12.73-0.035*lauf)/0.90;
		float bogen=min(min(4.82-0.6163*quer,5.0168-0.8451*quer),min(6.065-1.5128*quer,10.133-3.5882*quer));
		// Auch die waagerechten Gesimse und Scheiben des alten Ladenbands
		// gehören nicht in die Laibung. Der Straßenbelag bleibt erhalten.
		if ((art==8 || art==9 || art==7) && abs(lauf)<4.2 && quer<4.7) { discard; }
		if (!waagerecht && abs(lauf)<=5.0 && quer<2.13 && h<bogen && abs(wn.y)<0.52) { discard; }
	}
	if (art>=3 && art!=5 && art!=6 && welt.x>370.0 && welt.x<401.0 && welt.z>100.0 && welt.z<118.0) {
		vec2 p=welt.xz-vec2(376.35,111.04);
		float lauf=dot(p,vec2(0.9892,-0.1466));
		float quer=abs(dot(p,vec2(0.1466,0.9892)));
		float h=welt.y-55.82-0.035*lauf;
		float bogen=min(min(4.82-0.6163*quer,5.0168-0.8451*quer),min(6.065-1.5128*quer,10.133-3.5882*quer));
		if (lauf>=-5.0 && lauf<=23.0 && quer<2.13 && h<bogen && (h>0.1 || abs(wn.y)<0.52)) { discard; }
		bool turmwand = abs(lauf)<4.92 && quer<4.92 && h>0.0 && h<31.15;
		bool vortor = lauf>17.5 && lauf<24.4 && quer<6.0 && h<7.2;
		if ((turmwand || vortor) && (art==3 || art==7 || art==8)) {
			leuchten = vec3(0.0);
			rau = 0.91;
			spek = 0.2;
			float fuge=smoothstep(0.87,0.97,fract(h/0.38));
			float putz=wert(welt.xz*2.4+welt.y*1.3);
			c=mix(vec3(0.66,0.55,0.39),vec3(0.76,0.68,0.52),putz);
			c*=1.0-0.16*fuge*(1.0-smoothstep(0.0,1.0,h-1.5));
			if (turmwand && lauf>3.80 && h>=6.45 && abs(wn.y)<0.15) {
				vec2 uv = vec2(0.5-dot(p,vec2(0.1466,0.9892))/8.93, (31.15-h)/24.70);
				c=texture(torbild,vec2(clamp(uv.x,0.002,0.998),clamp(uv.y,0.001,0.999)*0.75)).rgb;
			} else if(h>8.0 && h<28.4 && fract(h/6.0)>0.42 && fract(h/6.0)<0.64 && quer<0.18) {
				c=vec3(0.105,0.103,0.086);
			}
		}
	}
#endif
#endif
	if (platzraster && gitterpunkt>0.999 && !am_hauptplatz(welt.xz)) {
		float gruen = gruenanteil(welt.xz);
		if (altstadt < 0.5) {
			c = mix(c,vec3(0.232,0.226,0.212)*(0.86+0.19*wert(welt.xz*0.51)),0.70);
		}
		if (gruen>0.0) {
			c = mix(c,rasen(vec3(0.105,0.158,0.058),welt.xz,abstand),gruen);
			rau = mix(rau,0.97,gruen);
		}
	}
	if (streckenfahrbahn) {
		if (altstadt<0.5) { c = deckschicht(c,welt.xz); }
		c = strassenbelag(c,welt.xz);
	}
	if (streckenfahrbahn && altstadt<=0.5) {
		// Polierte Bindemittelflächen zwischen den matten Splittkörnern.
		float koernung = texture(asphaltkorn,welt.xz/2.8).r;
		float freier_stein = smoothstep(0.36,0.53,koernung);
		float nah = 1.0-smoothstep(19.0,58.0,abstand);
		rau = mix(rau,0.53+0.38*freier_stein,nah);
		spek = mix(spek,0.35-0.14*freier_stein,nah);
		c *= 1.0+nah*(freier_stein-0.46)*0.28;
	}
#ifdef STADTBODEN
	if (altstadt>0.5 && (art==5 || art==6)) {
		if (!gassenbelag(welt.xz,abstand,c,rau,feinrelief)) { torweg(welt.xz,abstand,c,rau,feinrelief); }
	}
#endif
	// Am Vorplatz treffen sich mehrere schmale Wege, die der Import als Asphalt
	// über einen weißen Platz gelegt hat. Unter den Baumkronen bleibt die
	// Achse vom Vortor zur östlichen Straße frei; die seitlichen Wiesen folgen dem DOP.
	if ((platzraster || art==5 || streckenfahrbahn) && welt.x>396.0 && welt.x<445.0 && welt.z>84.0 && welt.z<131.0) {
		vec2 bezug = welt.xz-vec2(398.7,108.2);
		float lauf = dot(bezug,vec2(0.9892,-0.1466));
		float quer = abs(dot(bezug,vec2(0.1466,0.9892)));
		float innen = smoothstep(-2.5,1.2,lauf)*(1.0-smoothstep(39.0,45.0,lauf))*(1.0-smoothstep(15.5,20.0,quer));
		float strassenrand = 426.0+(welt.z-103.0)*0.26;
		float fahrbahn = smoothstep(strassenrand-0.14,strassenrand+0.14,welt.x);
		float spur = smoothstep(2.05,2.70,quer);
		float gruen = gruenanteil(welt.xz)*spur*(1.0-fahrbahn);
		float korn = wert(welt.xz*24.0)-0.5;
		float schotter = wert(welt.xz*0.61);
		vec3 vorplatz = vec3(0.254,0.226,0.187)*(0.87+0.21*schotter+0.20*korn);
		float stein, fuge;
		segmentbogen(welt.xz,stein,fuge);
		float detail = 1.0-smoothstep(12.0,39.0,abstand);
		vec3 torweg = vec3(0.193,0.183,0.165)*(0.86+0.23*schotter+detail*(0.20*(stein-0.5)-0.19*(1.0-fuge)));
		vorplatz = mix(torweg,vorplatz,spur);
		vorplatz = mix(vorplatz,rasen(vec3(0.098,0.146,0.052),welt.xz,abstand),gruen);
		vec3 strasse = vec3(0.143,0.140,0.131)*(0.91+0.14*schotter+0.21*korn);
		vorplatz = mix(vorplatz,strasse,fahrbahn);
		float saum = 1.0-smoothstep(0.09,0.16,abs(welt.x-strassenrand));
		vorplatz = mix(vorplatz,vec3(0.30,0.287,0.264)*(0.88+0.16*stein),saum);
		c=mix(c,vorplatz,innen);
	}
	if (art==1 && welt.x>-370.0 && welt.x< -150.0 && welt.z>-192.0 && welt.z<13.0) {
		vec3 maske=texture(inselkarte,(welt.xz-vec2(-370.0,-192.0))/vec2(220.0,205.0)).rgb;
		float korn=wert(welt.xz*26.0)-0.5;
		c=mix(c,rasen(vec3(0.14,0.216,0.076),welt.xz,abstand),maske.r);
		c=mix(c,vec3(0.38,0.34,0.27)*(0.96+0.48*korn+0.12*wert(welt.xz*0.83)),maske.g);
		vec2 stein=welt.xz*mat2(vec2(0.77,0.638),vec2(-0.638,0.77))/vec2(0.24,0.15);
		vec2 fw=fwidth(stein);
		stein.x+=mod(floor(stein.y),2.0)*0.5;
		vec2 e=min(fract(stein),1.0-fract(stein));
		float fuge=1.0-min(smoothstep(0.02,0.065+fw.x*0.25,e.x),smoothstep(0.02,0.065+fw.y*0.25,e.y));
		float nah=1.0-smoothstep(0.24,0.82,max(fw.x,fw.y));
		c=mix(c,vec3(0.29,0.28,0.26)*(0.93+0.22*korn+0.09*wert(floor(stein))*(nah)-0.21*fuge*nah),maske.b);
	}
	if (art==4 || art==10) { c=deckung_im_wohnhof(c,welt.xz); }
	if ((art == 4 || art == 10) && abs(wn.y) < 0.96 && welt.x > -396.74 && welt.x < -379.9
			&& welt.z > 372.48 && welt.z < 388.50 && welt.y > 11.5 && welt.y < 19.7) {
		c = dachziegel(vec3(0.35, 0.094, 0.053), u, welt, abstand, altstadt, n, mat3(VIEW_MATRIX), t);
		rau = 0.78;
	}
	if ((art == 4 || art == 10) && welt.x > -382.55 && welt.x < -380.35
			&& welt.z > 373.45 && welt.z < 375.54 && welt.y > 20.18 && welt.y < 25.75) {
		// Dunkler Turmhelm mit feinen Stehfalzen auf den schrägen Bahnen.
		float falz = min(fract(u / 0.36), 1.0 - fract(u / 0.36));
		c = vec3(0.049, 0.074, 0.068) * (0.82 + 0.28 * smoothstep(0.012, 0.053, falz));
		rau = 0.54;
	}
	bool vorstadt = welt.x < -157.0 && welt.x > -543.0 && welt.z > 204.0 && welt.z < 600.0;
	bool deckung = (art == 4 || art == 10) && abs(wn.y) > 0.28 && abs(wn.y) < 0.94
			&& !(welt.y > 20.12 && distance(welt.xz,vec2(-381.44,374.5)) < 1.65);
	if (vorstadt && (art == 1 || art == 3 || deckung)) {
		float anteil = katharinenvorstadt(welt.xz);
		if (deckung) {
			// Flache Blechdächer und der Helm der Kapelle bleiben unverändert.
			c = mix(c,vorstadt_ton(c,welt,u,wn.y),anteil);
			rau = mix(rau,0.8,anteil);
		} else if (art == 1 && grundton.g > grundton.b*1.35) {
			// Der Import liefert für die Grünstreifen auch olivgelbe Grundfarben.
			if (anteil>0.0) {
				c = mix(c,gartenrasen(welt.xz,abstand),anteil);
			}
			c = hofpflaster(c,welt.xz);
		} else if (art == 3 && abs(wn.y)<0.10) {
			float wolke = wert(vec2(u*0.51,welt.y*0.74));
			float korn = texture(detail_putz,vec2(u,welt.y)*0.41).r;
			c *= 1.0+anteil*(0.115*(wolke-0.54)+0.88*(korn-0.91));
		}
	}
	c=rueckwegbelag(c,welt.xz);
	if (abs(wn.y)>0.88) {
		c=viertelbelag(c,welt,art==1,platzraster || art==5 || streckenfahrbahn,length(VERTEX));
	}
	if (altstadt<=0.5 && (art==5 || (art==6 && streckenfahrbahn))) {
		nutzung(c,rau,welt,wn,abstand,art==6);
	}
	if (art != 2) {
		nass(c, rau, spek, welt, wn);
	}
	// In der Totale bleibt der Eisenoxidton erhalten. Helles Blech aussparen.
	if (art==4 || art==10) {
		float ziegelton = smoothstep(0.045,0.16,c.r-c.b)*smoothstep(40.0,155.0,abstand);
		c *= mix(vec3(1.0),vec3(0.86,0.74,0.64),ziegelton);
	}
	ALBEDO = c * lechschatten(welt,abstand);
	ROUGHNESS = rau;
	SPECULAR = spek;
	METALLIC = 0.0;
	EMISSION = leuchten;
	bool kartenpflaster = altstadt>0.5 && (art==5 || art==6);
	if (!kartenpflaster && !(deckung && reliefart==3 && (art==4 || grundton.r-grundton.b>0.075)) && !(vorstadt && deckung && katharinenvorstadt(welt.xz)>0.5) && (!gebaeudeblock || ((art==4 || art==10) && grundton.r-grundton.b>0.075))) {
		belagrelief(welt, length(VERTEX), mat3(VIEW_MATRIX), naesse, n);
	}
#ifndef STADTBODEN
	n = tiefennormale(n, dFdx(VERTEX), dFdy(VERTEX), dFdx(hoehe), dFdy(hoehe), sicht);
#endif
	if (dot(feinrelief,feinrelief)>0.0) { n = normalize(n+mat3(VIEW_MATRIX)*feinrelief); }
	NORMAL = n;
}
#endif
