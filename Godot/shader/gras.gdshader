// Grashalme der Grasbueschel (scripts/gras.gd). Jeder Bueschel nimmt die Farbe des Rasens an
// seiner Stelle (dieselbe Rechnung wie der Boden, rasen.gdshaderinc), damit die Halme ohne
// Kante aus der Flaeche wachsen. Unten im eigenen Schatten dunkel, zur Spitze heller und
// gelblicher; der Wind wiegt die Spitzen in Boeen, Gegenlicht scheint durch. In der Ferne
// wachsen die Bueschel aus dem Boden heraus statt aufzutauchen.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

global uniform float naesse;

varying vec3 grund;
varying float spitze;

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
	// Farbe wie der Boden darunter (ohne die gemalten Bluemchen: abstand > 22 m).
	grund = rasen(INSTANCE_CUSTOM.rgb, ort.xz, 40.0);
	// Wind: langsame Boeen ueber die Wiese, darin schnelles Zittern.
	float boe = 0.5 + 0.5 * sin(TIME * 0.7 + ort.x * 0.08 + ort.z * 0.05);
	vec2 wind = vec2(sin(TIME * 2.1 + ort.x * 0.9 + ort.z * 0.4), cos(TIME * 1.7 + ort.z * 0.8)) * 0.025
			+ vec2(0.05, 0.02) * boe;
	float k = spitze * spitze;
	VERTEX.xz += wind * k / max(length(MODEL_MATRIX[0].xyz), 0.01);
	// Ferne: aus dem Boden wachsen lassen.
	VERTEX.y *= smoothstep(36.0, 22.0, d);
	// Weiche, eher nach oben zeigende Normale: Gras sieht man als Flaeche, nicht als Bretter.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
}

void fragment() {
	// Unten etwas dunkler (Halme beschatten sich), zur Spitze heller als der Boden.
	vec3 c = grund * mix(0.72, 1.22, spitze);
	c = mix(c, c * vec3(1.10, 1.06, 0.72), smoothstep(0.75, 1.0, spitze) * 0.6);
	c *= mix(1.0, 0.75, naesse);
	ALBEDO = c;
	ROUGHNESS = mix(0.85, 0.35, naesse);
	SPECULAR = 0.3;
	BACKLIGHT = c * 0.55;
}
