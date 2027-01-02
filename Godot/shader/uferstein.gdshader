shader_type spatial;
// Wasserbausteine und Kiesel am Lech: gebrochener Kalkstein, am Wasser dunkel, oben Flechten.
global uniform float naesse;
uniform bool am_kai = false;
varying vec3 lokal;
varying float wasserabstand;
varying float groesse;
#include "res://shader/lechkante.gdshaderinc"

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float korn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 ort = MODEL_MATRIX[3].xyz;
	groesse = length(MODEL_MATRIX[0].xyz);
	// Jeder Block bricht anders: grobe Beulen und flach abgeschlagene Seiten.
	vec3 kennung = fract(ort * vec3(0.37, 0.71, 0.53)) * 40.0;
	float beule = korn(VERTEX * 1.7 + kennung) - 0.5;
	vec3 bruch = normalize(vec3(hash31(kennung) - 0.5, 0.35, hash31(kennung + 3.0) - 0.5));
	VERTEX *= 1.0 + 0.55 * beule;
	VERTEX -= bruch * max(0.0, dot(VERTEX, bruch) - 0.62) * 0.85;
	lokal = VERTEX * groesse + kennung;
	vec3 welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wasserabstand = welt.y - (am_kai ? INSTANCE_CUSTOM.x : westpegel(welt.z));
}

void fragment() {
	vec3 flaeche = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	float d = length(VERTEX);
	float nah = 1.0 - smoothstep(10.0, 40.0, d);
	float grob = korn(lokal * 3.1);
	float fein = korn(lokal * 17.0);
	float poren = korn(lokal * 58.0);
	float ader = smoothstep(0.44, 0.50, grob) * (1.0 - smoothstep(0.50, 0.56, grob));
	vec3 stein = mix(COLOR.rgb * 1.25, vec3(0.235, 0.222, 0.196), 0.45);
	stein *= 0.62 + 0.42 * grob + nah * (0.38 * (fein - 0.5) + 0.42 * (poren - 0.5)) - 0.22 * ader;
	vec3 oben = normalize(mat3(INV_VIEW_MATRIX) * flaeche);
	float feucht = spritzwasser(wasserabstand, fein);
	float flechte = smoothstep(0.45, 0.85, oben.y) * smoothstep(0.48, 0.66, fein * 0.5 + grob * 0.5) * (1.0-feucht);
	stein = mix(stein, vec3(0.115, 0.125, 0.052), flechte * 0.6);
	stein *= 1.0 - 0.55 * max(feucht, naesse * 0.6);
	ALBEDO = stein;
	ROUGHNESS = mix(0.92, 0.34, max(feucht, naesse));
	SPECULAR = 0.35;
	// Kanten der Bruchflaechen bleiben hart, die Oberflaeche bekommt Koernung.
	vec3 neigung = vec3(korn(lokal * 17.0 + vec3(0.35, 0, 0)), korn(lokal * 17.0 + vec3(0, 0.35, 0)), korn(lokal * 17.0 + vec3(0, 0, 0.35))) - fein;
	NORMAL = normalize(mix(NORMAL, flaeche * sign(dot(flaeche, NORMAL)), 0.55) - mat3(VIEW_MATRIX) * neigung * 0.8 * nah);
}
