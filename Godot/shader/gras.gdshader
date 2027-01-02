// Bewuchs aus scripts/gras.gd: Gras, Blumen, Bodendecker, Unkraut, Falllaub.
//
// Gras nimmt die Farbe des Rasens an seiner Stelle (dieselbe Rechnung wie der Boden,
// rasen.gdshaderinc), damit die Halme ohne Kante aus der Flaeche wachsen: unten dunkler,
// zur Spitze heller und gelblicher. Der Wind wiegt die Spitzen in Boeen, Gegenlicht scheint
// durch; nass wird alles dunkler und glaenzt. In der Ferne wachsen die Pflanzen aus dem
// Boden statt aufzutauchen.
// Vertexfarbe: r Hoehe 0..1 (Wind, Verlauf), g Bluetenblatt, b Bluetenmitte, a Blatt
// (1 gruenes Blatt, 0,5 Falllaub). INSTANCE_CUSTOM: Gras - Rasenfarbe; Blume -
// Bluetenfarbe; Bodendecker - r Zufall fuer den Gruenton.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

global uniform float naesse;
global uniform vec4 sonnenwind;
uniform int sorte = 0;      // 0 Gras, 1 Blume, 2 Bodendecker, 3 Unkraut, 4 Laub

varying flat vec2 bodenort;
varying flat vec3 eigen;
varying float spitze;
varying float zufall;
varying float duerr;        // 0 gruen, 1 strohig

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

#include "res://shader/rasen.gdshaderinc"

void vertex() {
	vec3 ort = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = distance(ort, CAMERA_POSITION_WORLD);
	spitze = COLOR.r;
	eigen = INSTANCE_CUSTOM.rgb;
	zufall = hash21(ort.xz * 3.1);
	duerr = 0.0;
	bodenort = ort.xz;
	// Wind: langsame Boeen ueber die Wiese, darin schnelles Zittern. Laub liegt still.
	if (sorte != 4) {
		float boe = 0.5 + 0.5 * sin(ort.x * 0.19 + ort.z * 0.11 - TIME * 1.15);
		vec2 wind = vec2(sin(TIME * 2.1 + ort.x * 0.9 + ort.z * 0.4), cos(TIME * 1.7 + ort.z * 0.8)) * 0.025
				+ vec2(0.05, 0.02) * boe;
		float staerke = sorte == 2 ? 0.25 : 1.0;          // Efeu bewegt sich kaum
		VERTEX.xz += wind * spitze * spitze * staerke * sonnenwind.w / max(length(MODEL_MATRIX[0].xyz), 0.01);
	}
	// Horste: an manchen Stellen schiessen einzelne Bueschel hoch auf und vergilben,
	// auf ausgetretenem Boden bleibt der Bewuchs niedrig.
	if (sorte == 0) {
		float horst = smoothstep(0.50, 0.78, wert(ort.xz * 0.31) * 0.7 + wert(ort.xz * 1.3) * 0.3);
		VERTEX.y *= mix(0.72, 1.75, horst * (0.4 + 0.6 * zufall));
		VERTEX.xz += (vec2(hash21(ort.zx), hash21(ort.xz + 5.0)) - 0.5) * 0.13 * spitze * spitze * horst;
		duerr = clamp(horst * 0.55 + 0.55 * smoothstep(0.62, 0.95, zufall), 0.0, 1.0);
	}
	// Ferne: aus dem Boden wachsen lassen.
	VERTEX.y *= smoothstep(36.0, 22.0, d);
	// Weiche, eher nach oben zeigende Normale (Gras sieht man als Flaeche, nicht als Bretter);
	// Blaetter behalten mehr von ihrer Neigung.
	// Gras ganz nach oben: sonst werden die Rueckseiten der Halme fast schwarz.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), COLOR.a > 0.0 ? 0.3 : (sorte == 0 ? 0.88 : 0.6)));
}

void fragment() {
	vec3 stiel = vec3(0.075, 0.16, 0.035) * mix(0.7, 1.15, spitze);
	vec3 c;
	float rau = 0.85;
	if (sorte == 0) {
		// Unten etwas dunkler (Halme beschatten sich), zur Spitze heller als der Boden.
		vec3 grund = rasen(eigen, bodenort, 40.0);
		c = grund * mix(0.44, 1.18, spitze) * (0.75 + 0.34 * zufall);
		c = mix(c, c * vec3(1.10, 1.06, 0.72), smoothstep(0.75, 1.0, spitze) * 0.6);
		c = mix(c, vec3(0.40, 0.33, 0.16) * mix(0.45, 1.1, spitze), duerr * smoothstep(0.10, 0.85, spitze) * 0.75);
	} else if (sorte == 1) {
		vec3 blatt = vec3(0.07, 0.15, 0.035) * (0.8 + 0.4 * zufall);
		c = mix(stiel, blatt, step(0.5, COLOR.a));
		c = mix(c, eigen, COLOR.g);
		// Mitte: gelb beim Gaensebluemchen, fast schwarz beim Mohn (rote Bluete).
		vec3 mitte = eigen.r > 0.8 && eigen.g < 0.3 ? vec3(0.03, 0.03, 0.03) : vec3(0.95, 0.72, 0.06);
		c = mix(c, mitte, COLOR.b);
		rau = mix(0.8, 0.55, COLOR.g);
	} else if (sorte == 2) {
		// Efeu dunkel und glaenzend, Giersch heller: je Pflanze ein Ton.
		vec3 efeu = vec3(0.030, 0.075, 0.022);
		vec3 giersch = vec3(0.075, 0.150, 0.040);
		c = mix(efeu, giersch, step(0.6, eigen.r)) * (0.8 + 0.4 * zufall) * mix(0.6, 1.1, spitze);
		rau = eigen.r < 0.6 ? 0.4 : 0.75;
	} else if (sorte == 3) {
		c = mix(vec3(0.09, 0.17, 0.045), vec3(0.14, 0.22, 0.06), zufall) * mix(0.65, 1.1, spitze);
	} else {
		// Falllaub: braun, ocker, gelb.
		c = mix(vec3(0.24, 0.12, 0.05), vec3(0.50, 0.34, 0.07), zufall) * (0.8 + 0.3 * hash21(vec2(zufall, 3.0)));
		rau = 0.9;
	}
	c *= mix(1.0, 0.75, naesse);
	// Beidseitig gezeichnet: auf der Rueckseite dreht Godot die Normale um - bei den fast
	// senkrechten Halmen zeigte sie dann nach unten, die Halme waren schwarz. Umkehr aufheben
	// und zum Himmel neigen (Gras wird von oben beleuchtet wie die Wiese darunter).
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 oben_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(n, oben_v, sorte == 0 || sorte == 3 ? 0.85 : 0.55));
	ALBEDO = c;
	ROUGHNESS = mix(rau, 0.3, naesse);
	SPECULAR = 0.3;
	BACKLIGHT = c * (sorte == 4 ? 0.1 : 0.55);
}
