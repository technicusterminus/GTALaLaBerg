#include "res://shader/stadtstrecke.gdshaderinc"
#include "res://shader/wohndach.gdshaderinc"
#include "res://shader/rueckweg.gdshaderinc"
#include "res://shader/garagenasphalt.gdshaderinc"

uniform vec3 farbe = vec3(0.4);
instance uniform bool klinikplatz = false;
instance uniform bool garagenhof = false;
uniform float rauheit = 0.86;
uniform bool oben = false;
// 0 = fest, 1 = Gelände, 2 = Wasser, 3 = Fassade, 4 = Sockel, 5 = Ladenzone.
uniform int stil = 0;
uniform bool hat_detail = false;
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float kachel_m = 2.0;
uniform bool ist_dach = false;
uniform int wohnweg_belag = 0;
uniform bool hat_hartmann_belag = false;
uniform sampler2D hartmann_belag : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool hat_katharinen_belag = false;
uniform sampler2D katharinen_belag : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform bool hat_breslauer_belag = false;
uniform sampler2D breslauer_belag : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool hat_katharinenachse_belag = false;
uniform sampler2D katharinenachse_belag : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 welt;
varying vec3 zum_auge;
varying vec3 blickposition;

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

uniform bool rasterwiese = false;
#include "res://shader/fotoboden.gdshaderinc"
#define FOTOBODEN
#include "res://shader/rasen.gdshaderinc"
#include "res://shader/naesse.gdshaderinc"
#include "res://shader/wohnraum.gdshaderinc"
#include "res://shader/ladenraum.gdshaderinc"
#include "res://shader/lechwasser.gdshaderinc"
#include "res://shader/belagrelief.gdshaderinc"

float rechteck(vec2 p, vec2 halb, float aa) {
	vec2 d = abs(p) - halb;
	return 1.0 - smoothstep(-aa, aa, max(d.x, d.y));
}

vec2 breslauer_raster(vec2 ort) {
	vec2 d = ort - vec2(-1456.30, 0.80);
	return vec2(dot(d, vec2(0.868745, -0.495259)), dot(d, vec2(0.495259, 0.868745)));
}

float weg(vec2 p, vec2 a, vec2 b, float breite) {
	vec2 v = b - a;
	float anteil = clamp(dot(p - a, v) / dot(v, v), 0.0, 1.0);
	return 1.0 - smoothstep(breite, breite + 0.38, distance(p, a + v * anteil));
}

// Dieselben drei gemessenen Achsen wie im Belagplan. In Pixelkoordinaten
// bestimmen, dann die exakte Breite der Grünstreifen in Metern anwenden.
float friedastreifen(vec2 p, vec2 a, vec2 b) {
	vec2 v = b - a;
	float t = clamp(dot(p-a,v) / dot(v,v), 0.0, 1.0);
	return length(p - a - t*v) * 0.291 - 1.20;
}

vec3 schulhof(vec3 c, vec2 p) {
	float aa = clamp(max(fwidth(p.x), fwidth(p.y)) * 0.55, 0.025, 0.35);
	vec2 rasen = p - vec2(-1131.0, -602.0);
	float spielfeld = rechteck(rasen, vec2(24.0, 28.5), 0.60);
	c = mix(c, vec3(0.092, 0.151, 0.065) * (0.93 + 0.11 * cos(rasen.y * 0.69)), spielfeld);
	vec2 hof = p - vec2(-1114.6, -548.2);
	vec2 laufbahn = p - vec2(-1104.8, -600.2);
	float rot = max(rechteck(hof, vec2(10.1, 13.6), 0.18),
			rechteck(laufbahn, vec2(2.70, 31.5), 0.13));
	float aussen = rechteck(hof, vec2(8.7, 11.6), aa) - rechteck(hof, vec2(8.61, 11.51), aa);
	float mitte = rechteck(hof, vec2(8.7, 0.045), aa);
	float kreis = 1.0 - smoothstep(0.035, 0.035 + aa, abs(length(hof) - 2.15));
	float spur = 1.0 - smoothstep(0.036, 0.036 + aa, abs(fract((laufbahn.x + 2.04) / 1.33 + 0.5) - 0.5) * 1.33);
	spur = max(spur, rechteck(vec2(0.0, abs(laufbahn.y) - 27.0), vec2(1.0, 0.045), aa));
	vec3 belag = vec3(0.31, 0.124, 0.096) * (0.83 + 0.24 * wert(p * 0.68));
	c = mix(c, belag, rot);
	c = mix(c, vec3(0.52, 0.45, 0.33), max(max(aussen, mitte), kreis) * 0.78);
	c = mix(c, vec3(0.52, 0.45, 0.33), spur * rechteck(laufbahn, vec2(2.18, 29.7), aa) * 0.83);
	float rundweg = 1.0 - smoothstep(1.35, 2.0, abs(distance(p, vec2(-1147.15, -498.8)) - 23.0));
	float wege = max(rundweg, weg(p, vec2(-1151.0, -521.0), vec2(-1157.0, -572.0), 1.42));
	wege = max(wege, weg(p, vec2(-1157.0, -572.0), vec2(-1157.0, -630.5), 1.04));
	wege = max(wege, weg(p, vec2(-1157.0, -573.0), vec2(-1107.5, -573.0), 1.0));
	wege = max(wege, weg(p, vec2(-1185.0, -582.0), vec2(-1173.0, -592.0), 1.18));
	wege = max(wege, weg(p, vec2(-1173.0, -592.0), vec2(-1187.0, -610.0), 1.10));
	return mix(c, vec3(0.25, 0.227, 0.182) * (0.90 + 0.18 * wert(p)), wege);
}

vec3 schulwand(vec3 c, vec2 uv) {
	vec2 d = welt.xz - vec2(-1147.15, -498.8);
	if (welt.x <= -1167.5 && welt.x >= -1213.0 && welt.z > -500.1 && welt.z < -480.0
			&& welt.y < 24.60 && length(d) > 21.65) {
		vec2 p = vec2(fract(uv.x * 1.55) - 0.5, welt.y - 22.65);
		float fenster = rechteck(p, vec2(0.32, 1.09), 0.03);
		float lamellen = 0.76 + 0.24 * cos(welt.y * 72.0)
				* (1.0 - smoothstep(0.018, 0.055, fwidth(welt.y)));
		return mix(vec3(0.37, 0.070, 0.054), vec3(0.186, 0.207, 0.214) * lamellen, fenster);
	}
	if (welt.x > -1156.1 && welt.x < -1129.9 && welt.z > -563.4 && welt.z < -532.3) {
		float band = smoothstep(24.6, 24.72, welt.y) - smoothstep(26.17, 26.26, welt.y);
		float sprosse = smoothstep(0.44, 0.48, abs(fract(uv.x * 2.0) - 0.5));
		return mix(vec3(0.48, 0.49, 0.45), vec3(0.064, 0.104, 0.135), band * (1.0 - sprosse));
	}
	if (length(d) < 22.2 && length(d) > 19.7 && welt.y < 27.10) {
		float bogen = atan(d.y, d.x);
		float raster = bogen * (32.0 / 6.2831853);
		float hoehendetail = mod(welt.y - 20.3, 3.52) - 1.72;
		vec2 p = vec2(fract(raster) - 0.5, hoehendetail);
		float aa = clamp(fwidth(raster) * 0.55, 0.01, 0.18);
		float metall = 0.85 + 0.15 * cos(bogen * 846.0)
				* (1.0 - smoothstep(0.0018, 0.0065, fwidth(bogen)));
		float blau = smoothstep(22.91, 22.97, welt.y) - smoothstep(24.0, 24.06, welt.y);
		vec3 blech = mix(vec3(0.53, 0.55, 0.56) * metall, vec3(0.054, 0.122, 0.24), blau);
		float rahmen = rechteck(p, vec2(0.355, 1.16), aa);
		float glas = rechteck(p, vec2(0.323, 1.05), aa);
		float jalousie = step(0.40, hash21(vec2(floor(raster), floor((welt.y - 20.3) / 3.52))));
		vec3 fuellung = mix(vec3(0.061, 0.114, 0.145), vec3(0.54, 0.56, 0.57) * metall, jalousie);
		blech = mix(blech, vec3(0.51, 0.125, 0.081), rahmen);
		return mix(blech, fuellung, glas);
	}
	return c;
}

vec3 klinikwand(vec2 uv, inout float rau, inout float glanz) {
	vec2 raster = vec2(uv.x * 1.65, uv.y);
	vec2 p = fract(raster) - 0.5;
	vec2 f = fwidth(raster);
	float aa = clamp(max(f.x, f.y) * 0.62, 0.001, 0.14);
	float blech = abs(fract(welt.y / 0.25) - 0.5);
	float falz = (1.0 - smoothstep(0.030, 0.030 + aa, blech))
			* (1.0 - smoothstep(0.04, 0.20, fwidth(welt.y / 0.25)));
	vec3 c = vec3(0.235, 0.282, 0.325) * (1.0 - 0.14 * falz);
	float obere_reihe = step(39.2, welt.y);
	vec2 einfassung = vec2(mix(0.495, 0.443, obere_reihe), mix(0.188, 0.299, obere_reihe));
	float rahmen = rechteck(p, einfassung, aa);
	float fuellung = rechteck(p, einfassung - vec2(0.040, 0.025), aa);
	float nummer = mod(floor(raster.x), 5.0);
	float akzent = rechteck(p - vec2(0.329, 0.0), vec2(0.101, einfassung.y - 0.034), aa)
			* (1.0 - obere_reihe);
	vec3 akzentfarbe = mix(vec3(0.04, 0.20, 0.34), vec3(0.68, 0.42, 0.054), step(1.0, mod(nummer, 3.0)));
	float scheibenton = hash21(floor(raster));
	vec3 glas = mix(vec3(0.035, 0.069, 0.089), vec3(0.118, 0.184, 0.218), scheibenton);
	glas *= mix(0.79, 1.24, smoothstep(-0.2, 0.31, p.y));
	c = mix(c, vec3(0.65, 0.69, 0.70), rahmen * 0.87);
	c = mix(c, glas, fuellung);
	c = mix(c, akzentfarbe, akzent * fuellung);
	rau = mix(0.6, 0.27, fuellung * (1.0 - akzent));
	glanz = mix(0.25, 0.47, fuellung);
	return c;
}

// Blickrichtung in der Fassadenebene; die Raumtiefe bleibt beim Vorbeigehen stabil.
vec3 raumscheibe(vec2 feld, float variante, out vec3 licht) {
	vec3 nw = normalize(cross(dFdx(zum_auge), dFdy(zum_auge)));
	vec3 v = normalize(zum_auge);
	if (dot(nw,v)<0.0) { nw=-nw; }
	vec3 rechts = normalize(vec3(nw.z,0,-nw.x));
	float frontal = max(0.25,dot(nw,v));
	vec3 farbwert;
	wohnraum(clamp(feld,vec2(0),vec2(1)),vec2(dot(v,rechts),v.y)/frontal,frontal,
		reflect(-v,nw).y,variante,false,nacht,farbwert,licht);
	strassenreflex(welt,nw,-v,nacht,farbwert,licht);
	return farbwert;
}

// Massstab in Metern, unabhaengig von Geschosshoehe und Fensterteilung.
float reibeputz(float sorte) {
	// Aufrechte Kratzspuren, waagerechter Kellenzug oder runder Scheibenputz.
	vec2 p = vec2(welt.x+welt.z*0.83,welt.y);
	vec2 mass = sorte<0.32 ? vec2(29.0,6.0) : (sorte<0.63 ? vec2(5.0,25.0) : vec2(18.0));
	vec2 raster = p*mass;
	float koernung = wert(raster);
	vec2 pixel = fwidth(raster);
	float sichtbar = 1.0-smoothstep(0.35,1.25,max(pixel.x,pixel.y));
	float feld = wert(vec2(p.x+welt.z*0.45,p.y)*vec2(0.76,0.39)+sorte*13.0);
	float lasur = mix(0.12,0.33,fract(sorte*4.3));
	return 0.93 + lasur*(feld-0.5) + sichtbar*(koernung-0.5)*mix(0.14,0.32,sorte);
}

vec3 hartmann_fassade(vec2 uv, vec2 anker, float moden, inout float rau, inout float glanz, inout vec3 licht) {
	vec2 adresse = floor(anker / 5.0 + 0.5);
	float haus = hash21(adresse);
	vec2 p = fract(uv) - vec2(0.5, 0.49);
	float aa = clamp(max(fwidth(uv.x), fwidth(uv.y)) * 0.6, 0.004, 0.13);
	float bruestung = mix(0.225, 0.29, moden) + 0.045*(haus-0.5);
	float fenster = rechteck(p, vec2(bruestung, 0.265 + 0.09 * moden), aa);
	float rahmen = rechteck(p, vec2(bruestung + 0.023, 0.295 + 0.09 * moden), aa);
	float wohnung = hash21(floor(uv)+adresse*5.0);
	float rollo = fract(wohnung*17.3);
	float jalousie = step(0.72,rollo)*smoothstep(0.5-aa,0.5+aa,p.y+2.53*(rollo-0.72)+0.07);
	float lamelle = 0.82 + 0.18 * cos(welt.y * 93.0)
			* (1.0 - smoothstep(0.012, 0.055, fwidth(welt.y)));
	vec3 putz = mix(vec3(0.48, 0.40, 0.30), vec3(0.60, 0.58, 0.52), haus);
	putz = mix(putz, vec3(0.56, 0.56, 0.51), moden * 0.75);
	vec3 kalk = mix(vec3(0.65,0.455,0.296),vec3(0.68,0.64,0.54),smoothstep(0.0,0.52,haus));
	kalk = mix(kalk,vec3(0.34,0.455,0.42),smoothstep(0.62,1.0,haus));
	putz = mix(putz,kalk,0.86);
	// Gerahmte Fensterachsen, farbige Bruestungen oder zurueckgesetzte Holzfelder.
	float paar = abs(fract(uv.x*0.5)-0.5);
	float zweier = 1.0-smoothstep(0.421-aa*0.5,0.421+aa*0.5,paar);
	float achse = 1.0-smoothstep(bruestung+0.077-aa,bruestung+0.077+aa,abs(p.x));
	float band = 1.0-smoothstep(0.39-aa,0.39+aa,abs(p.y));
	vec3 deckton = haus<0.36 ? vec3(0.35,0.156,0.084) :
		(haus<0.69 ? vec3(0.18,0.29,0.30) : vec3(0.77,0.70,0.53));
	float feld = haus<0.36 ? achse : (haus<0.69 ? zweier*band : band);
	putz=mix(putz,deckton,feld*(0.38+0.4*moden));
	putz *= reibeputz(haus) * mix(0.93, 1.03, wert(welt.xz * 1.6 + welt.y * 1.7));
	// Verkleidete Bruestungen und Putzpfeiler gliedern die langen Zeilen.
	// Zwischen zwei Fensterpaaren bleibt jeweils ein breiteres Putzfeld.
	float nah = 1.0-smoothstep(0.019,0.067,aa);
	float hoehe = 0.265+0.09*moden;
	float leiste = rechteck(p+vec2(0,hoehe+0.092),vec2(bruestung+0.048,0.044),aa);
	float holz = 0.9+0.17*wert(vec2(uv.x*76.0,welt.y*1.7));
	float nut = abs(fract(uv.x*18.0)-0.5);
	holz *= 1.0-0.36*(1.0-smoothstep(0.02,0.075+aa*8.0,nut))*nah;
	vec3 fuellung = haus>0.56 ? vec3(0.33,0.158,0.079)*holz : vec3(0.095,0.18,0.19);
	putz = mix(putz,fuellung,leiste*nah*0.88);
	float pfeiler = 1.0-smoothstep(0.047-aa,0.047+aa,0.5-paar);
	putz = mix(putz,kalk*vec3(1.0,0.94,0.80),pfeiler*nah*0.77);
	float schatten = 1.0-smoothstep(0.0,0.035+aa,abs(0.43-paar));
	putz *= 1.0-0.14*schatten*nah;
	if (uv.y < 0.28) {
		putz *= mix(0.67, 1.0, smoothstep(-0.08, 0.25, uv.y));
	}
	float teilung = haus<0.32 ? 0.0 : bruestung*0.32;
	float sprosse = rechteck(vec2((haus>0.74 ? abs(p.x) : p.x)-teilung,p.y), vec2(0.012,0.38),aa);
	if (haus<0.32) {
		sprosse = max(sprosse,rechteck(p-vec2(0,0.117),vec2(bruestung,0.012),aa));
	}
	vec3 glas = vec3(0.13,0.17,0.18);
	if (fenster > 0.0 && jalousie < 1.0) {
		glas = raumscheibe(vec2(0.5)+p/(2.0*vec2(bruestung,0.265+0.09*moden)),
			wohnung,licht);
		// Schatten des Sturzes und seitliche Laibung, weich bis zur Scheibe.
		float rand = min(bruestung-abs(p.x),hoehe-p.y);
		float schutz = mix(1.0,0.53+0.47*smoothstep(0.0,0.07,rand),nah);
		glas *= schutz*(0.78+0.39*wohnung);
		licht *= schutz;
		licht *= fenster*(1.0-sprosse)*(1.0-jalousie);
	}
	glanz = mix(0.25, 0.42, fenster * (1.0 - jalousie));
	rau = mix(rau, 0.40, fenster * (1.0 - jalousie));
	vec3 profil = haus<0.32 ? vec3(0.12,0.19,0.17) : (haus<0.74 ? vec3(0.73,0.70,0.62) : vec3(0.23,0.13,0.075));
	vec3 c = mix(putz, profil, rahmen);
	c = mix(c, mix(glas, vec3(0.29, 0.30, 0.27) * lamelle, jalousie), fenster * (1.0 - sprosse));
	// Schattenfuge und helle Fensterbank, auch bei schräger Sicht.
	float bank = rechteck(p+vec2(0.0,0.31+0.09*moden),vec2(bruestung+0.043,0.019),aa);
	c = mix(c,vec3(0.66,0.64,0.57),bank);
	float sturz = rechteck(p-vec2(0.0,0.234+0.09*moden),vec2(bruestung,0.033),aa);
	c *= 1.0-0.26*sturz;
	return c;
}

vec3 katharinen_schulwand(vec2 schule, inout float rau, inout float glanz) {
	float x = abs(schule.y + 8.75) > 7.7 ? schule.x : schule.y;
	vec2 p = vec2(mod(x + 2.0, 4.0) - 2.0,
			welt.y - (welt.y < 28.5 ? 26.9 : 30.56));
	float aa = clamp(fwidth(x) * 0.6, 0.012, 0.17);
	float kopf = max(p.y - 0.48, 0.0) * 2.3;
	float bogen = max(abs(p.x) * 1.30 + kopf * kopf, -p.y);
	float rahmen = 1.0 - smoothstep(0.97 - aa, 0.97 + aa, bogen);
	float scheibe = 1.0 - smoothstep(0.85 - aa, 0.85 + aa, bogen);
	float kreuz = 1.0 - smoothstep(0.042, 0.042 + aa, min(abs(p.x), abs(p.y - 0.15)));
	vec3 c = vec3(0.62, 0.55, 0.43) * mix(0.90, 1.06, wert(welt.xz * 1.4 + welt.y));
	c *= mix(0.62, 1.0, smoothstep(24.88, 25.35, welt.y));
	c = mix(c, vec3(0.68, 0.64, 0.52), rahmen);
	c = mix(c, vec3(0.059, 0.096, 0.101), scheibe * (1.0 - kreuz));
	rau = mix(0.83, 0.37, scheibe);
	glanz = mix(0.25, 0.39, scheibe);
	return c;
}

vec3 fassade(vec3 c, vec2 uv, inout float rau, inout float glanz, inout vec3 licht) {
	vec2 uv_dx = dFdx(uv);
	vec2 uv_dy = dFdy(uv);
	float det = uv_dx.x * uv_dy.y - uv_dx.y * uv_dy.x;
	if (abs(det) < 0.0000001) {
		return c;
	}
	// Aus den UV-Ableitungen folgt der gemeinsame Bezugspunkt einer Wand.
	// Farbe und Fensterbauart bleiben über die Stockwerke hinweg konstant.
	// Kamerarelative Ableitungen halten die Adresse auch 1,5 km vom
	// Ursprung stabil. Die Weltposition selbst bleibt fuer den Anker erhalten.
	vec3 dx = -dFdx(zum_auge);
	vec3 dy = -dFdy(zum_auge);
	vec3 u = (dx * uv_dy.y - dy * uv_dx.y) / det;
	vec3 v = (dy * uv_dx.x - dx * uv_dy.x) / det;
	// Der LoD2-Hauptbau hat 18,87 m Fassadenhöhe bei 5,1875 UV-Einheiten.
	if (welt.x > -1655.0 && welt.x < -1534.0 && welt.z > 78.0 && welt.z < 198.0
			&& abs(v.y - 3.6376) < 0.045) {
		return klinikwand(uv, rau, glanz);
	}
	vec2 anker = (welt - u * uv.x - v * uv.y).xz;
	if (welt.x > -1765.4 && welt.x < -1705.2 && welt.z > 135.6 && welt.z < 169.0
			&& welt.y > 27.5 && welt.y < 35.5 && abs(v.y - 3.6376) > 0.2) {
		vec2 p = fract(uv * vec2(1.23, 1.0)) - vec2(0.5, 0.5);
		float aa = clamp(fwidth(uv.x) * 0.7, 0.01, 0.12);
		float band = rechteck(p, vec2(0.39, 0.31), aa);
		float lamelle = 0.84 + 0.16 * cos(welt.y * 83.0)
				* (1.0 - smoothstep(0.020, 0.060, fwidth(welt.y)));
		vec3 glas = mix(vec3(0.061, 0.115, 0.136), vec3(0.34, 0.36, 0.35) * lamelle,
				step(0.60, hash21(floor(uv))));
		return mix(vec3(0.53, 0.56, 0.55), glas, band);
	}
	if (welt.x > -752.0 && welt.x < -720.0 && welt.z > 1038.0 && welt.z < 1095.0
			&& welt.y > 24.70 && welt.y < 32.68) {
		vec2 offset = welt.xz - vec2(-744.20, 1068.75);
		vec2 schule = vec2(dot(offset, vec2(0.259, 0.966)), dot(offset, vec2(-0.966, 0.259)));
		if (abs(schule.x) < 26.5 && schule.y > -17.8 && schule.y < 0.4) {
			return katharinen_schulwand(schule, rau, glanz);
		}
	}
	bool katharinen_wohnhoefe = welt.x > -795.0 && welt.x < -476.0
			&& welt.z > 929.0 && welt.z < 1250.0;
	bool friedalage = welt.x > -1720.0 && welt.x < -1548.0 && welt.z > -56.0 && welt.z < 77.0;
	bool roemerhang = welt.x > -1506.0 && welt.x < -1372.0 && welt.z > 44.0 && welt.z < 302.0;
	bool hartmann_sued = welt.x > -1660.0 && welt.x < -1405.0 && welt.z > 318.0 && welt.z < 750.0;
	vec2 bres = breslauer_raster(welt.xz);
	bool breslauer = bres.y > 275.0 && bres.y < 905.0 && bres.x > -43.0 && bres.x < 39.0;
	if (friedalage || roemerhang || hartmann_sued || katharinen_wohnhoefe || breslauer) {
		float modern = roemerhang ? 0.86 : (hartmann_sued && welt.z < 470.0 ? 1.0 : 0.25);
		modern = katharinen_wohnhoefe ? 0.77 : modern;
		if (breslauer) {
			modern = mix(0.22, 0.85, max(step(665.0, bres.y), step(16.0, bres.x) * 0.42));
		}
		return hartmann_fassade(uv, anker, modern, rau, glanz, licht);
	}
	vec2 kennung = floor(anker / 4.0 + 0.5);
	float typ = hash21(kennung);
	float details = hash21(kennung + 19.0);
	bool altstadt = welt.x > -240.0 && welt.x < 410.0 && abs(welt.z) < 430.0;
	vec2 koordinaten = vec2(uv.x, 1.0 - uv.y);
	// Die Platzfront des Historischen Rathauses hat eine eigene Fensterordnung.
	bool rathaus = abs(welt.x + 40.5) < 0.23 && abs(welt.z + 27.25) < 6.22
			&& welt.y > 6.0 && welt.y < 22.22;
	if (rathaus) {
		koordinaten.y = 1.0 - (uv.y - 0.85) * (3.0 / 4.15);
	}
	vec2 p = fract(koordinaten) - vec2(0.5, 0.48);
	float aa = clamp(max(fwidth(uv.x), fwidth(uv.y)) * 0.62, 0.001, 0.115);
	float roh = texture(detail, koordinaten).r;
	float putz = clamp(roh, 0.37, 0.52);
	float koernung = wert(welt.xz * 0.71 + welt.y * 0.52);
	c *= reibeputz(details) * mix(0.88, 1.13, typ) * mix(0.91, 1.06, koernung) * mix(0.94, 1.05, (putz - 0.37) / 0.15);
	if (altstadt) {
		vec3 pigment = mix(vec3(0.43, 0.28, 0.19), vec3(0.19, 0.31, 0.27), details);
		c = mix(c, pigment, 0.13 + 0.23 * typ);
	}
	vec2 halb = altstadt ? vec2(mix(0.138, 0.205, typ), mix(0.209, 0.282, details)) :
			vec2(mix(0.175, 0.214, details), mix(0.160, 0.219, typ));
	vec3 rahmenfarbe = mix(vec3(0.68, 0.57, 0.42), vec3(0.34, 0.28, 0.19),
			details * (altstadt ? 0.73 : 0.33));
	if (rathaus) {
		vec3 stuck = vec3(0.72, 0.59, 0.42);
		vec3 rosa = vec3(0.52, 0.25, 0.18);
		c = stuck * mix(0.83, 0.99, koernung);
		if (uv.y < 0.85) {
			vec2 tor = vec2(fract(uv.x * 0.6) - 0.5, (uv.y + 0.1875) / 1.0375);
			float kontur = length(vec2(tor.x, max(0.0, tor.y - 0.61) * 0.79));
			float tuer = 1.0 - smoothstep(0.146 - aa, 0.146 + aa, kontur);
			float bogen = 1.0 - smoothstep(0.168 - aa, 0.168 + aa, kontur);
			c = mix(c, rosa, bogen * 0.88);
			return mix(c, vec3(0.025, 0.044, 0.052), tuer);
		}
		rahmenfarbe = vec3(0.55, 0.37, 0.18);
		float etage = floor((uv.y - 0.85) * (3.0 / 4.15));
		halb = vec2(0.227, mix(0.206, 0.287, clamp(etage / 2.0, 0.0, 1.0)));
		// Gesimse, Lisenen und zwischen den Fenstern angedeutete Stuckmedaillons.
		float gesims = rechteck(vec2(0.0, p.y + 0.439), vec2(1.0, 0.027), aa);
		float lisene = smoothstep(0.456 - aa, 0.456 + aa, abs(p.x));
		float medal = 1.0 - smoothstep(0.015, 0.015 + aa,
				abs(length(vec2(p.x, (p.y - 0.38) * 1.42)) - 0.093));
		c = mix(c, rosa, max(max(gesims, lisene) * 0.70, medal * 0.77));
	} else if (altstadt && details > 0.47) {
		float breite = mix(0.054, 0.079, typ);
		vec2 laden = vec2(abs(p.x) - halb.x - breite - 0.039, p.y);
		float maske = rechteck(laden, vec2(breite, halb.y + 0.006), aa);
		float lamellen = 0.94 + 0.10 * cos(p.y * 156.0) * (1.0 - smoothstep(0.01, 0.06, aa));
		vec3 lack = mix(vec3(0.106, 0.19, 0.11), vec3(0.23, 0.095, 0.063), typ);
		c = mix(c, lack * lamellen, maske);
	}
	// Die Achsen bleiben fest, die Faschen folgen dem jeweiligen Haustyp.
	float saum = mix(0.72,1.48,smoothstep(0.23,0.81,typ));
	float fasche = rechteck(p, halb + vec2(0.039, 0.031)*saum, aa);
	float sims = rechteck(p - vec2(0.0, halb.y + 0.043), vec2(halb.x + 0.054, 0.016), aa);
	float glas = rechteck(p, halb, aa);
	float sprosse = rechteck(p, vec2(0.010, halb.y), aa);
	if (typ < 0.62 || altstadt) {
		sprosse = max(sprosse, rechteck(p - vec2(0.0, 0.02 - details * 0.09),
				vec2(halb.x, 0.009), aa));
	}
	float scheibe = glas * (1.0 - sprosse);
	float fensterton = hash21(kennung + floor(koordinaten) * vec2(0.73, 1.24));
	vec3 spiegelung = vec3(0.13,0.17,0.18);
	if (scheibe > 0.0) {
		spiegelung = raumscheibe(vec2(0.5)+vec2(p.x,-p.y)/(2.0*halb),fensterton,licht);
		licht *= scheibe;
	}
	vec3 kalkrand = mix(rahmenfarbe,vec3(0.79,0.74,0.64),0.52*step(0.64,typ));
	c = mix(c, kalkrand, fasche * mix(0.62, 0.94, details));
	c = mix(c, rahmenfarbe * 0.76, glas * sprosse);
	c = mix(c, rahmenfarbe * 0.81, sims);
	c = mix(c, spiegelung, scheibe);
	rau = mix(rau, 0.32, scheibe);
	glanz = mix(glanz, 0.43, scheibe);
	return c;
}

vec3 ladenzone(vec2 uv, inout float rau, inout float glanz, inout vec3 raumlicht) {
	float aa = clamp(max(fwidth(uv.x), fwidth(uv.y)) * 0.6, 0.001, 0.105);
	vec2 p = vec2(fract(uv.x) - 0.5, uv.y);
	float ton = ladenzufall(vec2(floor(uv.x*0.5),floor(welt.y-uv.y*2.30+0.5)));
	vec3 holz = ton<0.34 ? vec3(0.24,0.071,0.045) :
		(ton<0.64 ? vec3(0.48,0.32,0.16) : vec3(0.039,0.143,0.138));
	vec3 leiste = mix(holz * 1.65, vec3(0.28, 0.21, 0.13), ton * 0.52);
	float tuer = step(0.66, hash21(vec2(floor(uv.x), floor(welt.y - uv.y * 2.30 + 0.5))));
	float basis = mix(0.42, 0.36, tuer);
	vec2 fenster = p - vec2(0.0, basis);
	float halb = mix(0.269, 0.332, tuer);
	float rahmen = rechteck(fenster, vec2(0.408, halb + 0.034), aa);
	float glas = rechteck(fenster, vec2(0.373, halb), aa);
	float sprossen = max(rechteck(fenster, vec2(0.013, halb), aa),
			rechteck(fenster - vec2(0.0, halb * 0.52), vec2(0.373, 0.012), aa));
	float deckleiste = rechteck(p - vec2(0.0, 0.903), vec2(0.482, 0.064), aa);
	float sockel = 1.0 - smoothstep(0.046, 0.052 + aa, uv.y);
	vec3 c = mix(holz, leiste, max(rahmen, deckleiste * 0.7));
	c = mix(c, vec3(0.22, 0.18, 0.13), sockel);
	float licht = smoothstep(0.19, 0.82, uv.y);
	vec3 scheibe = mix(vec3(0.024, 0.041, 0.046), vec3(0.104, 0.156, 0.168), licht);
	scheibe += vec3(0.07, 0.048, 0.026) * ton * (1.0 - licht);
	glas *= 1.0 - sprossen;
	if (glas>0.0 && length(blickposition)<90.0) {
		vec3 v = normalize(zum_auge);
		vec3 nw = normalize(cross(dFdx(zum_auge),dFdy(zum_auge)));
		if (dot(nw,v)<0.0) {nw=-nw;}
		vec2 tangente=vec2(nw.z,-nw.x);
		vec2 versatz=vec2(dot(tangente,v.xz),v.y)/max(0.25,dot(v,nw));
		vec3 auslage;
		ladenraum(vec2(0.5)+fenster/(vec2(0.373,halb)*2.0),versatz,ton,nacht,auslage,raumlicht);
		float sichtbar=1.0-smoothstep(52.0,90.0,length(blickposition));
		scheibe=mix(scheibe,auslage,sichtbar);
		raumlicht*=glas*sichtbar;
	}
	rau = mix(0.82, 0.28, glas);
	glanz = mix(0.19, 0.42, glas);
	return mix(c, scheibe, glas);
}

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Die alte Gaubenverkleidung und drei freistehende Trennwände ragen
	// aus den Zwerchgiebeln. Nur diese zwei Streifen im Randmodell senken.
	// Das durchgehende LoD2-Hauptdach nutzt einen eigenen Shader.
	if (welt.y>37.4 && welt.y<40.15 && welt.x>-1415.0 && welt.x< -1394.0 && welt.z>128.8 && welt.z<191.8) {
		vec2 d = welt.xz-vec2(-1409.2,128.9);
		float tiefe = dot(d,vec2(-0.97584,0.2185));
		if ((tiefe>2.18 && tiefe<4.0) || abs(tiefe)<0.13) {
			VERTEX.y -= welt.y-36.65;
			welt.y = 36.65;
		}
	}
	zum_auge = CAMERA_POSITION_WORLD - welt;
	blickposition = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (oben) {
		// Auch der Schattenpass braucht eine Normale für seinen Normal-Bias.
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
}

// Durchlaufender Verband über die einzelnen importierten Gehweg- und Straßendreiecke.
// Lokale Achsen folgen der Klinikfront, Ursprung am Baum in der Wendeschleife.
vec3 vorfahrt(vec3 alt, vec2 ort) {
	vec2 d = ort - vec2(-1627.25,109.0);
	vec2 p = vec2(dot(d,vec2(0.94860,-0.31646)),dot(d,vec2(0.31646,0.94860)));
	float r = length(p);
	float rand = min(min(p.x + 8.3, 21.35-p.x),min(p.y+8.05,10.8-p.y));
	if (rand < 0.0) { return alt; }
	float bogen = abs(r - 5.9);
	bool fahrspur = (p.y > 0.0 && bogen < 2.0) || (p.y <= 0.0 && abs(abs(p.x)-5.9) < 2.0);
	bool band = abs(bogen-2.0) < 0.15 && p.y > 0.0;
	if (p.y <= 0.0) { band = abs(abs(abs(p.x)-5.9)-2.0)<0.15; }
	vec2 mass = fahrspur ? vec2(0.25,0.14) : vec2(0.46,0.31);
	vec2 raster = p / mass;
	raster.x += 0.5 * mod(floor(raster.y),2.0);
	vec2 kante = (0.5 - abs(fract(raster)-0.5))*mass;
	float f = min(kante.x,kante.y);
	float pixel = max(0.001,length(fwidth(p))*0.36);
	float fuge = (1.0-smoothstep(0.002-pixel,0.005+pixel,f))*min(1.0,0.012/pixel);
	float ton = hash21(floor(raster));
	vec3 stein = fahrspur ? vec3(0.163,0.159,0.151) : vec3(0.34,0.321,0.286);
	if (band || (r>2.92 && r<3.20)) { stein = vec3(0.48,0.47,0.425); }
	stein *= 0.87 + 0.22*ton + 0.11*(wert(p*1.6)-0.5);
	stein *= 1.0-0.52*fuge;
	stein *= 0.78+0.22*smoothstep(2.9,3.55,r);
	return mix(alt,stein,smoothstep(0.0,0.32,rand));
}

// Längs- und Querabstand zur nächsten Bordkante. Offene Zufahrten
// ausdrücklich auslassen, damit keine Pflasterzeile quer über den Platz läuft.
vec2 platzkante(vec2 best, vec2 p, vec2 a, vec2 b) {
	vec2 d=b-a;
	float l=length(d);
	d/=l;
	vec2 v=p-a;
	float s=dot(v,d);
	float q=abs(dot(v,vec2(-d.y,d.x)));
	return s>=0.0 && s<=l && q<best.y ? vec2(s,q) : best;
}

vec3 danziger_decke(vec3 grund, vec2 p, float dist) {
	vec2 ort=p-vec2(-1005.0,796.0);
	float nah=1.0-smoothstep(34.0,66.0,dist);
	float aa=clamp(length(fwidth(p))*0.42,0.002,0.25);
	vec2 d=p-vec2(-988.15,808.06);
	vec2 achse=normalize(vec2(-0.90,-0.43));
	vec2 ost=vec2(dot(d,achse),dot(d,vec2(-achse.y,achse.x)));
	float wolke=texture(asphaltkorn,ort.yx/15.6).r-0.43;
	float splitt=texture(asphaltkorn,ort/1.65).r-0.43;
	// Im Kurvenbereich liegen heller ausgefahrene Spuren im dunkleren Bindemittel.
	float kurve=length(p-vec2(-947.7,727.5))-90.7;
	float spur=abs(abs(kurve)-2.05);
	float poliert=(1.0-smoothstep(0.12,0.66,abs(spur-0.80)))*(1.0-smoothstep(13.0,18.0,abs(ost.x-10.0)));
	vec3 c=grund*clamp(0.96+1.30*wolke+0.93*splitt+0.075*poliert,0.72,1.22);
	// Aufgeschnittene Versorgungsleitung am östlichen Arm mit Bitumenfuge.
	vec2 lokal=ost-vec2(4.28,-1.47);
	float welle=0.043*sin(lokal.x*2.6)+0.027*sin(lokal.x*6.1)+0.08*splitt;
	float schnitt=max(abs(lokal.x)-3.12,abs(lokal.y+welle)-0.48);
	float naht=1.0-smoothstep(0.009,0.026+aa,abs(schnitt));
	c*=1.0-0.20*(1.0-smoothstep(-aa,aa,schnitt))-0.32*naht*min(1.0,0.018/aa);
	// Kurze oberflächliche Risse an der alten Naht.
	float riss=abs(lokal.y-0.55-0.12*sin(3.1*lokal.x)-0.07*sin(9.6*lokal.x)+0.13*splitt);
	c*=1.0-0.39*(1.0-smoothstep(0.001,0.009+aa,riss))*min(1.0,0.009/aa)*(1.0-smoothstep(1.5,2.4,abs(lokal.x)));
	vec2 k=vec2(0.0,5.0);
	if (p.y>789.0) {
		k=platzkante(k,p,vec2(-993.0,797.53),vec2(-989.0,799.95));
		k=platzkante(k,p,vec2(-989.0,799.95),vec2(-982.0,803.04));
		k=platzkante(k,p,vec2(-982.7,817.03),vec2(-994.9,813.02));
		// Die Einfahrt bis zum südlichen Ast bleibt frei.
		k=platzkante(k,p,vec2(-998.12,820.66),vec2(-997.5,828.0));
		k=platzkante(k,p,vec2(-1012.9,828.0),vec2(-1016.62,799.0));
	} else {
		k=platzkante(k,p,vec2(-1018.9,754.5),vec2(-1019.0,759.4));
		k=platzkante(k,p,vec2(-1006.6,754.5),vec2(-1004.9,779.86));
	}
	if (k.y<0.65) {
		float reihe=step(0.145,k.y);
		float stein=k.x/0.235+0.5*reihe;
		float fuge=min(abs(fract(stein+0.5)-0.5)*0.235,abs(k.y-0.145));
		float hell=streckenkorn(vec2(floor(stein),reihe));
		vec3 granit=vec3(0.24,0.223,0.20)*(0.82+0.27*hell+1.2*splitt);
		granit*=1.0-0.53*(1.0-smoothstep(0.003,0.010+aa,fuge))*min(1.0,0.012/aa);
		c=mix(c,granit,1.0-smoothstep(0.28-aa,0.28+aa,k.y+0.05*splitt));
		c=rinnensaum(c,k,k.y,dist);
		// Gusseiserne Einläufe in der Rinne, bündig mit der Oberfläche.
		float s=abs(k.x-6.65);
		float rahmen=max(s-0.24,abs(k.y-0.16)-0.135);
		float rippe=abs(fract(k.x*24.0)-0.5);
		float schlitz=(1.0-smoothstep(0.20,0.31+aa*8.0,rippe))*step(rahmen,-0.026);
		vec3 guss=vec3(0.085,0.071,0.057)*(1.0-0.85*schlitz+splitt);
		c=mix(c,guss,1.0-smoothstep(-aa,aa,rahmen));
	}
	float rand=1.0-smoothstep(0.81,1.0,max(abs(ort.x)/36.0,abs(ort.y)/45.0));
	return mix(grund,c,nah*rand);
}

// Danziger Platz. Fahrbahnmarkierungen auf der tatsächlichen Deckschicht
// statt zusätzlicher schwebender Polygone. Koordinaten in Metern.
vec3 platzmarken(vec3 grund, vec2 p) {
	vec2 d = p-vec2(-988.15,808.06);
	vec2 achse = normalize(vec2(-0.90,-0.43));
	vec2 ost = vec2(dot(d,achse),dot(d,vec2(-achse.y,achse.x)));
	float aa = clamp(length(fwidth(p))*0.36,0.008,0.18);
	// Haltelinie vor der Einmündung und unterbrochene Führung im Bogen.
	float marke = rechteck(ost-vec2(-0.62,2.0),vec2(0.19,1.95),aa);
	marke = max(marke,rechteck(ost-vec2(-3.75,0.0),vec2(3.30,0.092),aa));
	float radius = length(p-vec2(-947.7,727.5));
	if (ost.x>0.0 && ost.x<30.0) {
		float teil = mod(ost.x+0.45,4.8)-2.4;
		marke = max(marke,rechteck(vec2(teil,radius-mix(90.47,91.0,smoothstep(0.0,8.0,ost.x))),vec2(0.86,0.084),aa));
	}
	// Kurze Leitlinie an der südlichen Zufahrt, bis zur vorhandenen Furt.
	vec2 sued = p-vec2(-1004.0,818.4);
	sued = mat2(vec2(0.992,-0.125),vec2(0.125,0.992))*sued;
	marke = max(marke,rechteck(sued-vec2(0.0,2.02),vec2(0.085,3.0),aa));
	marke = max(marke,rechteck(sued-vec2(2.69,-0.65),vec2(2.63,0.19),aa));
	// Zwei unterbrochene Randlinien der Querung, quer zum südlichen Arm.
	if (abs(sued.x)<5.2) {
		float rand = abs(sued.y+2.32)-1.04;
		float takt = mod(sued.x+0.95,1.9)-0.95;
		marke = max(marke,rechteck(vec2(takt,rand),vec2(0.49,0.11),aa));
	}
	// Dezente Laufspuren im Bogen und ein nachträglich eingesetzter Schacht.
	float abrieb = min(abs(radius-92.01),abs(radius-93.48));
	float reifen = (1.0-smoothstep(0.08,0.41,abrieb))*smoothstep(-6.0,2.0,ost.x)*(1.0-smoothstep(26.0,31.0,ost.x));
	grund *= 1.0-0.09*reifen;
	vec2 schacht = p-vec2(-998.30,804.48);
	if (dot(schacht,schacht)<1.0) {
		float splitt = hof_korn(schacht*30.0);
		float schnitt = hof_rechteck(schacht,vec2(0.61,0.54))+(splitt-0.5)*0.04;
		grund *= 0.82+0.18*smoothstep(-aa,aa,schnitt);
		grund = schachtdeckel(grund,schacht,aa,splitt,mix(splitt,0.5,smoothstep(0.018,0.10,aa)));
	}
	// Geringer Abrieb in der Radspur, weniger Kontrast in der Ferne.
	float deckung = 0.88-0.12*smoothstep(0.4,0.85,wert(p*4.3));
	return mix(grund,vec3(0.58,0.55,0.49),marke*deckung*(1.0-smoothstep(0.35,1.1,length(fwidth(p)))));
}

void fragment() {
#ifdef BADMARKIERUNG
	if (bad_altweg && alter_badweg(welt.xz)) { discard; }
#endif
	vec3 n = normalize(cross(dFdx(blickposition), dFdy(blickposition)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	vec3 wn = mat3(INV_VIEW_MATRIX) * n;
	if (stil == 1 && dot(UV2,UV2)>0.000001) {
		wn = normalize(vec3(UV2.x,1.0,UV2.y));
		n = mat3(VIEW_MATRIX)*wn;
	}
#ifdef HOFKANTE
	// Am Stellplatz und an der Querstraße enden die senkrechten Seiten
	// des Gehwegs im offenen Fahrbereich. Die Oberseiten bleiben erhalten.
	if (garagenhof && wohnweg_belag == 1 && abs(wn.y)<0.12 && welt.y<27.6) {
		vec2 einfahrt = welt.xz-vec2(-1683.7,-28.3);
		float quer = dot(einfahrt,vec2(0.950,-0.313));
		float tief = dot(einfahrt,vec2(0.313,0.950));
		if (quer > -5.0 && quer < 1.95 && tief>2.8 && tief<8.1) { discard; }
		vec2 strasse = welt.xz-vec2(-1707.6,-17.6);
		if (abs(dot(strasse,vec2(0.951,-0.309)))<2.73 && abs(strasse.y)<3.2) { discard; }
	}
#endif
	vec3 c = farbe;
	float rau = rauheit;
	float glanz = 0.25;
	float metallisch = 0.0;
	vec3 raumlicht = vec3(0.0);
	vec3 feinrelief = vec3(0.0);
	bool platanenschule = welt.x > -1214.0 && welt.x < -1099.0 && welt.z > -634.0 && welt.z < -475.0;

	if (stil == 1) {
		float variation = wert(welt.xz / 27.0) * 0.72 + wert(welt.xz / 5.0) * 0.28;
		// Begrünter Uferstreifen am Lech, auf die Geländeflächen beschränkt.
		float ufer_x = -278.0 + (welt.z - 160.0) * 0.35;
		float ufer = (1.0 - smoothstep(12.0, 23.0, abs(welt.x - ufer_x)))
				* smoothstep(121.0, 150.0, welt.z) * (1.0 - smoothstep(214.0, 245.0, welt.z));
		c = mix(c, vec3(0.113, 0.158, 0.067), ufer * 0.91);
		if (rasterwiese) {
			c = boeschungsboden(welt.xz,length(blickposition));
		} else if (c.g > c.r * 1.05 && c.g > c.b) {
			c = rasen(c * mix(0.83,1.09,gruenanteil(welt.xz)), welt.xz, length(blickposition));
		} else {
			c *= mix(0.72, 1.23, variation);
		}
		float hang = 1.0 - smoothstep(0.73, 0.94, abs(wn.y));
		c = mix(c, vec3(0.142, 0.112, 0.062) * mix(0.85, 1.25, variation), hang * 0.8);
		fotogelaende(c,rau,feinrelief,welt,hang,length(blickposition));
		if (platanenschule && welt.x > -1192.0) {
			c = schulhof(c, welt.xz);
		}
	} else if (stil == 2) {
		lechwasser(welt, VIEW, mat3(VIEW_MATRIX), TIME, c, n, rau, glanz);
	} else if (stil == 4) {
		float entlang = abs(wn.z) > abs(wn.x) ? welt.x : welt.z;
		float reihe = floor(welt.y / 0.37);
		vec2 mauer = vec2(entlang / 0.82 + mod(reihe, 2.0) * 0.5, welt.y / 0.37);
		vec2 in_stein = fract(mauer);
		float kante = min(min(in_stein.x, 1.0 - in_stein.x), min(in_stein.y, 1.0 - in_stein.y));
		float fugen = 1.0 - smoothstep(0.022, 0.022 + 1.2 * max(fwidth(mauer.x), fwidth(mauer.y)), kante);
		fugen *= 1.0 - smoothstep(0.07, 0.32, max(fwidth(mauer.x), fwidth(mauer.y)));
		float stein = hash21(floor(mauer));
		c *= mix(0.83, 1.16, stein) * mix(1.0, 0.74, fugen);
	} else if (stil == 5 && abs(wn.y) < 0.65) {
		c = ladenzone(UV, rau, glanz, raumlicht);
	}

	if (hat_detail && stil != 1) {
		if (stil == 3) {
			c = fassade(c, UV, rau, glanz, raumlicht);
		} else {
			vec3 muster = texture(detail, welt.xz / kachel_m).rgb;
			float struktur = dot(muster, vec3(0.299, 0.587, 0.114));
			c *= clamp(mix(1.0, struktur * 2.0, 0.54), 0.68, 1.23);
		}
	}
	if (platanenschule && stil == 3) {
		c = schulwand(c, UV);
	}
	if (ist_dach && platanenschule) {
		vec2 d = welt.xz - vec2(-1147.15, -498.8);
		if (length(d) < 22.30 && welt.y > 27.04 && welt.y < 28.05) {
			float winkel = atan(d.y, d.x);
			float naht = 1.0 - smoothstep(0.011, 0.011 + min(0.22, fwidth(winkel) * 16.0),
					abs(fract(winkel * (72.0 / 6.2831853)) - 0.5));
			c = vec3(0.56, 0.60, 0.63) * (1.0 - 0.18 * naht);
			rau = 0.57;
		} else if (welt.x > -1156.1 && welt.x < -1129.9 && welt.z > -563.4 && welt.z < -532.3
				&& welt.y > 27.97 && welt.y < 28.19) {
			float rand = rechteck(welt.xz - vec2(-1143.0, -547.9), vec2(12.0, 14.34), 0.20);
			float moos = wert(welt.xz * 1.19);
			c = mix(vec3(0.53, 0.55, 0.51), mix(vec3(0.17, 0.19, 0.085), vec3(0.28, 0.29, 0.123), moos), rand);
		} else if (welt.x <= -1167.5 && welt.z > -500.1 && welt.z < -480.0 && welt.y < 25.06) {
			c = vec3(0.32, 0.33, 0.32) * (0.91 + 0.15 * wert(welt.xz * 0.71));
		}
	}
	if (ist_dach) {
		bool marktdach = welt.x > -1562.0 && welt.x < -1477.0 && welt.z > -56.0
				&& welt.z < 23.0 && welt.y > 24.34 && welt.y < 25.56;
		bool westliche_neubauten = welt.x > -1608.0 && welt.x < -1460.0
				&& welt.z > 327.0 && welt.z < 467.0;
		bool roemerhang = welt.x > -1508.0 && welt.x < -1385.0
				&& welt.z > 114.0 && welt.z < 281.0;
		bool kinderhaus = welt.x > -1765.4 && welt.x < -1705.2 && welt.z > 135.6
				&& welt.z < 169.0 && abs(welt.y - 35.94) < 0.12;
		bool klinikdach = welt.x > -1655.0 && welt.x < -1534.0 && welt.z > 78.0
				&& welt.z < 198.0 && welt.y > 42.0;
		if (marktdach) {
			float sedum = wert(welt.xz * 0.38) * 0.73 + wert(welt.xz * 2.31) * 0.27;
			c = mix(vec3(0.155, 0.128, 0.086), vec3(0.251, 0.232, 0.141), sedum);
		} else if (kinderhaus) {
			c = vec3(0.48, 0.50, 0.49) * (0.93 + 0.13 * wert(welt.xz * 1.84));
		} else if (klinikdach) {
			vec2 d = welt.xz - vec2(-1590.0, 135.0);
			float quer = dot(d, vec2(0.319, 0.948));
			float band = step(0.64, fract((quer + 1.70) / 9.75));
			float kies = wert(welt.xz * 2.7);
			c = mix(vec3(0.275, 0.280, 0.254), vec3(0.55, 0.56, 0.53), band);
			c *= (0.90 + 0.19 * kies);
		} else if (westliche_neubauten) {
			float kies = wert(welt.xz * 3.4);
			bool flach = abs(wn.y) > 0.97;
			c = flach ? mix(vec3(0.21, 0.158, 0.102), vec3(0.37, 0.31, 0.23), kies)
					: vec3(0.093, 0.106, 0.117) * (0.90 + kies * 0.20);
		} else if (roemerhang) {
			float gewellt = 0.93 + 0.07 * cos(welt.z * 14.8);
			c = mix(c, vec3(0.12, 0.113, 0.102) * gewellt, 0.65);
		}
	}
	if (hat_hartmann_belag && !streckenfahrbahn) {
		vec2 karte = (welt.xz - vec2(-1940.0, -148.0)) / vec2(660.0, 898.0);
		if (all(greaterThan(karte, vec2(0.0))) && all(lessThan(karte, vec2(1.0)))) {
			vec4 lack = texture(hartmann_belag, karte);
			float korn = wert(welt.xz * 2.0);
			if (welt.x > -1669.0 && welt.x < -1540.0 && welt.z > -82.0 && welt.z < 53.0) {
				// Der lokale Belagplan hat 32-cm-Texel. Den Rand zwischen Grün und
				// Splitt in Bodennähe als schmalen, leicht ausgefransten Saum lesen.
				vec3 belag = lack.rgb / max(lack.a, 0.001);
				float gruen = belag.g - belag.r;
				float abstand = length(CAMERA_POSITION_WORLD.xz - welt.xz);
				float nahe = 1.0 - smoothstep(19.0, 46.0, abstand);
				vec2 lokal = welt.xz - vec2(-1669.35,-461.45);
				float bueschel = wert((lokal-vec2(48.0,430.0)) * 9.3);
				float schwelle = 0.030 + (bueschel - 0.5) * 0.020;
				float rasen = smoothstep(schwelle-0.008, schwelle+0.008, gruen);
				float saumnaehe = 1.0 - smoothstep(0.008, 0.033, abs(gruen-schwelle));
				vec3 halme = mix(vec3(0.090,0.158,0.053),vec3(0.185,0.245,0.091),korn*0.48+bueschel*0.52);
				vec3 splitt = mix(vec3(0.237,0.219,0.185),vec3(0.304,0.280,0.233),bueschel);
				vec3 randfarbe = mix(splitt,halme,rasen);
				randfarbe = mix(randfarbe,vec3(0.173,0.151,0.090),saumnaehe*0.43);
				lack.rgb = mix(lack.rgb,randfarbe,nahe*smoothstep(-0.014,0.009,gruen));
				float deckung = smoothstep(0.40, 0.62, lack.a + (bueschel-0.5)*0.18);
				lack.a = mix(lack.a,deckung,nahe*rasen);
				vec2 pixel = lokal / vec2(0.29109,0.29078);
				float grenze = min(friedastreifen(pixel,vec2(191,1443),vec2(224,1551)),
					min(friedastreifen(pixel,vec2(203,1620),vec2(228,1707)),
						friedastreifen(pixel,vec2(53,1637),vec2(79,1720))));
				if (grenze < 0.65) {
					float uneben = (bueschel-0.5)*0.105 + (wert(lokal*1.7)-0.5)*0.09;
					float kant = grenze + uneben;
					float aa = clamp(fwidth(grenze),0.015,0.18);
					float gras = 1.0 - smoothstep(-aa,aa,kant);
					float saum = 1.0 - smoothstep(0.04,0.12,kant);
					float gemessen = nahe * (1.0 - smoothstep(0.30,0.65,grenze));
					vec3 wurzeln = mix(vec3(0.220,0.185,0.126),vec3(0.265,0.240,0.175),bueschel);
					lack.rgb = mix(lack.rgb, mix(wurzeln,halme,gras), gemessen);
					lack.a = mix(lack.a,saum,gemessen);
				}
			}
			if (wohnweg_belag != 0 && welt.x > -1668.0 && welt.x < -1582.0 && welt.z > -52.0 && welt.z < 50.0) {
				vec2 p = welt.xz - vec2(-1609.73,-41.72);
				vec2 meter = vec2(dot(p,vec2(0.311,0.950)),dot(p,vec2(-0.950,0.311)));
				float nah = 1.0 - smoothstep(17.0,43.0,length(CAMERA_POSITION_WORLD.xz-welt.xz));
				if (wohnweg_belag == 1) {
					vec2 platte = meter / vec2(0.50,0.36);
					vec2 aa = max(fwidth(platte),vec2(0.001));
					platte.x += mod(floor(platte.y),2.0)*0.5;
					vec2 rand = min(fract(platte),1.0-fract(platte));
					vec2 kante = 1.0-smoothstep(vec2(0.006)-aa*0.5,vec2(0.006)+aa*0.5,rand);
					float fuge = max(kante.x,kante.y);
					float ton = hash21(mod(floor(platte),vec2(137.0)));
					c *= 1.0 + nah*(0.092*(ton-0.5)-0.40*fuge);
				} else {
					float splitt = wert(meter*19.0);
					float ausgebessert = smoothstep(0.45,0.49,wert(meter*vec2(0.17,0.33))) *
						smoothstep(0.54,0.58,wert(meter*0.12+vec2(14.9,2.0)));
					c *= 1.0 + nah*(0.12*(splitt-0.5)-0.14*ausgebessert);
				}
			}
			c = mix(c, lack.rgb * (0.89 + 0.22 * korn), lack.a);
		}
	}
	if (hat_katharinen_belag) {
		vec2 karte = (welt.xz - vec2(-912.0, 836.0)) / vec2(446.0, 499.0);
		if (all(greaterThan(karte, vec2(0.0))) && all(lessThan(karte, vec2(1.0)))) {
			vec4 lack = texture(katharinen_belag, karte);
			c = mix(c, lack.rgb * (0.88 + 0.24 * wert(welt.xz * 2.11)), lack.a);
		}
	}
	if (hat_breslauer_belag) {
		vec2 karte = (breslauer_raster(welt.xz) - vec2(-47.0, -7.0)) / vec2(103.0, 926.0);
		if (all(greaterThan(karte, vec2(0.0))) && all(lessThan(karte, vec2(1.0)))) {
			vec4 belag = texture(breslauer_belag, karte);
			float struktur = wert(welt.xz * 2.38) * 0.64 + wert(welt.xz * 5.7) * 0.36;
			// Der Streifen ist im Luftbild nur wenige Texel breit. Die Kante
			// aus der grünen Farbmaske gewinnen, Kies und Gras metrisch auflösen.
			float gruen = smoothstep(0.015,0.054,belag.g-belag.r);
			if (gruen > 0.0) {
				float halm = mix(0.5,wert((welt.xz+vec2(1300.0,-400.0))*23.0),1.0-smoothstep(10.0,29.0,length(blickposition)));
				float trocken = wert(welt.xz*0.81);
				vec3 gras = mix(vec3(0.055,0.102,0.031),vec3(0.117,0.155,0.051),trocken);
				belag.rgb = mix(belag.rgb,gras*(0.62+0.75*halm),gruen);
			}
			c = mix(c, belag.rgb * (0.93 + 0.13 * struktur), belag.a);
		}
	}
	if (hat_katharinenachse_belag) {
		vec2 d = welt.xz - vec2(-1014.70, 788.60);
		vec2 ort = vec2(dot(d, vec2(0.55, 0.8351647)), dot(d, vec2(0.8351647, -0.55)));
		vec2 karte = (ort - vec2(-215.0, -95.0)) / vec2(400.0, 1305.0);
		if (all(greaterThan(karte, vec2(0.0))) && all(lessThan(karte, vec2(1.0)))) {
			vec4 belag = texture(katharinenachse_belag, karte);
			float korn = wert(welt.xz * 2.85) * 0.67 + wert(welt.xz * 5.15) * 0.33;
			c = mix(c, belag.rgb * (0.89 + 0.21 * korn), belag.a);
		}
	}

	if (streckenfahrbahn) {
		// Im Knoten ersetzt der lokale Leitungsschnitt die Rasterflicken.
		float lokal = 1.0-smoothstep(8.0,14.0,length(welt.xz-vec2(-992.0,808.0)));
		c = strassenbelag(mix(deckschicht(c,welt.xz),c,lokal),welt.xz);
	}
	// Holzhauser Str. 12. Heller Splitt, Flickstelle und verwaschene Parklinien.
	if (streckenfahrbahn && abs(welt.x+1464.0)<22.0 && abs(welt.z+131.0)<16.0) {
		vec2 d = welt.xz-vec2(-1476.55,-136.97);
		vec2 q = mat2(vec2(0.994597,0.103813),vec2(-0.103813,0.994597))*d;
		if (q.x>-5.06 && q.x<31.46 && q.y>-0.21 && q.y<19.61) {
			float korn = texture(asphaltkorn,q/2.1).r;
			float fleck = texture(asphaltkorn,q.yx/8.6).r;
			float aa = clamp(length(fwidth(q)),0.005,0.18);
			float rand = min(q.y, min(31.45-q.x,q.x+5.05));
			vec3 hof = vec3(0.224,0.20,0.177)*(0.39+0.94*korn+0.40*fleck);
			hof *= 0.78+0.22*smoothstep(0.0,0.72,rand);
			vec2 feld = abs(q-vec2(11.64,13.41));
			float linie = max(min(abs(feld.x-4.87),min(feld.x,abs(feld.x-2.435))),feld.y-4.7);
			linie = min(linie,max(min(feld.y,abs(feld.y-4.70)),feld.x-4.87));
			vec2 ost = abs(q-vec2(28.66,13.94));
			linie = min(linie,max(abs(ost.x-2.32),ost.y-5.2));
			linie = min(linie,max(min(ost.y,min(abs(ost.y-2.6),abs(ost.y-5.2))),ost.x-2.32));
			float lack = 1.0-smoothstep(0.056-aa*0.45,0.056+aa*0.55,linie);
			float riss = abs(q.x-20.92+0.21*q.y+0.32*hof_korn(q*1.6)+0.10*korn);
			hof *= 1.0-0.45*(1.0-smoothstep(0.016,0.041+aa,riss))*(1.0-smoothstep(3.0,5.0,abs(q.y-9.0)));
			c = mix(hof,vec3(0.84,0.81,0.69),lack*clamp(korn*1.73,0.12,0.89));
		}
	}
	if (ist_dach) { c=deckung_im_wohnhof(c,welt.xz); }
	c=rueckwegbelag(c,welt.xz);
	if (abs(wn.y)>0.88) {
		c=viertelbelag(c,welt,stil==1,streckenfahrbahn,length(VERTEX));
	}
	if (streckenfahrbahn && abs(welt.x+1005.0)<36.0 && abs(welt.z-796.0)<45.0 && abs(wn.y)>0.88 && length(blickposition)<66.0) {
		c = danziger_decke(c,welt.xz,length(blickposition));
	}
	if (hat_katharinenachse_belag && abs(welt.x+1000.0)<19.0 && abs(welt.z-805.0)<17.0 && abs(wn.y)>0.70) {
		c = platzmarken(c,welt.xz);
	}
	// Auch die angeschnittenen Gehweg- und Geländedreiecke tragen im Hof
	// denselben Belag. Der Rand folgt den Garagenfluchten und bleibt bodennah.
	float hofanteil = 0.0;
	if (garagenhof && welt.x > -1652.0 && welt.x < -1614.0 && welt.z > -46.0 && welt.z < -26.0 && welt.y < 27.85 && abs(wn.y)>0.60) {
		vec2 hof = hof_meter(welt.xz);
		float innen = min(min(hof.x+3.2,27.2-hof.x),min(hof.y-0.24,7.65+0.017*hof.x-hof.y));
		if (innen > 0.0) {
			float kante = 0.08 + 0.24*hof_korn(hof*3.2);
			hofanteil = smoothstep(0.0,kante,innen)*smoothstep(-3.35,-1.12,hof.x);
			c = mix(c,hof_asphalt(hof),hofanteil);
			rau = mix(rau,0.92,hofanteil);
			glanz = mix(glanz,0.14,hofanteil);
		}
	}
	// Einfassung und versetzte Betonplatten entlang des Wohnwegs.
	if (garagenhof && welt.x > -1736.0 && welt.x < -1615.0 && welt.z > -46.0 && welt.z < -5.0 && welt.y < 27.85 && abs(wn.y)>0.82) {
		vec2 p = welt.xz-vec2(-1707.6,-17.6);
		vec2 meter = vec2(dot(p,vec2(0.968,-0.251)),dot(p,vec2(0.251,0.968)));
		if (wohnweg_belag==1 && welt.x < -1668.0) {
			vec2 platte=meter/vec2(0.48,0.32);
			vec2 aa=max(fwidth(platte),vec2(0.002));
			platte.x+=0.5*mod(floor(platte.y),2.0);
			vec2 spalt=min(fract(platte),1.0-fract(platte));
			vec2 naht=1.0-smoothstep(vec2(0.009)-aa*0.46,vec2(0.009)+aa*0.46,spalt);
			float kontrast=(1.0-smoothstep(0.10,0.4,max(aa.x,aa.y)))*(1.0-smoothstep(12.0,27.0,length(blickposition)));
			c*=1.0+kontrast*(0.12*(wert(floor(platte))-0.5)-0.54*max(naht.x,naht.y));
		}
		// Die gepflasterte Schürze unter dem westlichen Tor läuft bis zum Bord.
		vec2 hof=hof_meter(welt.xz);
		if (hof.x > -2.45 && hof.x < 2.9 && hof.y > -1.6 && hof.y < 1.15 && c.g > c.r*1.035 && c.g > c.b*1.08) {
			c=vec3(0.245,0.231,0.199)*(0.74+0.44*hof_korn(hof*8.0));
		}
	}
	if (klinikplatz && welt.y>27.3 && welt.y<29.1 && abs(wn.y)>0.60) {
		c = vorfahrt(c,welt.xz);
	}
	// Keine aufgedruckten Rastermuster in den begrünten Randstreifen.
	// Nur grüne Bodenpixel, damit Pflaster, Einfahrten und Fahrspuren frei bleiben.
	if (abs(wn.y)>0.84 && c.g>c.r*1.13 && c.g>c.b*1.38 && hat_breslauer_belag) {
		vec2 ort = breslauer_raster(welt.xz);
		if (abs(ort.x)<13.0 && ort.y>0.0 && ort.y<919.0) {
			float fleck = wert(ort*vec2(1.38,0.63));
			float korn = wert((ort+ort.yx*vec2(-0.48,0.48))*11.3);
			korn = mix(korn,0.50,smoothstep(10.0,32.0,length(blickposition)));
			c = mix(vec3(0.061,0.112,0.039),vec3(0.19,0.213,0.073),fleck)*(0.57+0.75*korn);
		}
	}
	if (wohnweg_belag==1 || wohnweg_belag==2) {
		nutzung(c,rau,welt,wn,length(blickposition),wohnweg_belag==2);
	}
	if (stil != 2) {
		nass(c, rau, glanz, welt, wn);
	}
	EMISSION = raumlicht;
	belagrelief(welt, length(VERTEX), mat3(VIEW_MATRIX), naesse, n);
	n = normalize(n+mat3(VIEW_MATRIX)*feinrelief);
	NORMAL = normalize(mix(n,mat3(VIEW_MATRIX)*vec3(0.0,1.0,0.0),hofanteil*0.90));
	ALBEDO = OUTPUT_IS_SRGB ? pow(c, vec3(1.0 / 2.2)) : c;
	ROUGHNESS = rau;
	SPECULAR = glanz;
	METALLIC = metallisch;
}
