shader_type spatial;
render_mode cull_disabled;
// Turmkopf des Schmalzturms. UV: Lage auf der Seite (quer ab Mitte, Hoehe am Hang) in Metern.
// UV2.x: 0 Mauer, 1 Hauptdach, 2 Spitzhelm, 3 Kupfer, 4 Traufgesims, 5 Gold. UV2.y: Uhrseite.
global uniform float naesse;
global uniform float nacht;
varying vec3 welt;
varying vec3 wn;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float rauschen(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
#include "res://shader/turmziegel.gdshaderinc"

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float oeffnung(vec2 p, vec2 mitte, vec2 halb, bool rund) {
	vec2 d = abs(p - mitte) - halb;
	float r = max(d.x, d.y);
	if (rund && p.y > mitte.y + halb.y - halb.x) {
		r = length(p - mitte - vec2(0.0, halb.y - halb.x)) - halb.x;
	}
	float aa = max(fwidth(p.x), fwidth(p.y));
	return 1.0 - smoothstep(-aa, aa, r);
}

vec3 zifferblatt(vec2 q, vec3 mauer, inout float rau) {
	float r = length(q);
	float aa = fwidth(r);
	float w = atan(q.x, q.y);
	float blatt = 1.0 - smoothstep(1.92 - aa, 1.92 + aa, r);
	float innen = 1.0 - smoothstep(1.28 - aa, 1.28 + aa, r);
	vec3 c = vec3(0.030, 0.042, 0.075);
	// Stundenstriche und zwei goldene Reife.
	float strich = smoothstep(0.90, 0.95, cos(w * 12.0)) * smoothstep(1.38, 1.40, r) * (1.0 - smoothstep(1.76, 1.78, r));
	float reif = (1.0 - smoothstep(0.03, 0.03 + aa, abs(r - 1.86))) + (1.0 - smoothstep(0.025, 0.025 + aa, abs(r - 1.31)));
	vec3 gold = vec3(0.60, 0.39, 0.10);
	c = mix(c, gold, clamp(strich + reif, 0.0, 1.0));
	// Hellgraues Feld mit Strahlensonne.
	float strahl = 0.42 + 0.36 * abs(fract(w * 2.546) - 0.5) * 2.0;
	vec3 mitte = mix(vec3(0.46, 0.48, 0.49), vec3(0.68, 0.43, 0.08), 1.0 - smoothstep(strahl - aa, strahl + aa, r));
	c = mix(c, mitte, innen);
	float a1 = 0.62;
	float a2 = 3.75;
	float z1 = step(0.0, dot(q, vec2(sin(a1), cos(a1)))) * step(r, 1.62) * (1.0 - smoothstep(0.05, 0.05 + aa, abs(dot(q, vec2(cos(a1), -sin(a1))))));
	float z2 = step(0.0, dot(q, vec2(sin(a2), cos(a2)))) * step(r, 1.12) * (1.0 - smoothstep(0.07, 0.07 + aa, abs(dot(q, vec2(cos(a2), -sin(a2))))));
	c = mix(c, vec3(0.030, 0.028, 0.025), clamp(z1 + z2, 0.0, 1.0));
	rau = mix(rau, 0.45, blatt);
	return mix(mauer, c, blatt);
}

// Glasierte Biberschwaenze; jeder Ziegel traegt eine Farbe, die Reihen bilden Winkel.
vec3 deckung(vec2 uv, bool helm, out float rau) {
	vec2 mass = helm ? vec2(0.15, 0.135) : vec2(0.19, 0.17);
	vec2 z = uv / mass;
	float reihe = floor(z.y);
	z.x += 0.5 * mod(reihe, 2.0);
	vec2 f = fract(z);
	float bogen = 0.42 * (1.0 - sqrt(max(0.0, 1.0 - 3.9 * (f.x - 0.5) * (f.x - 0.5))));
	if (f.y < bogen) {
		reihe -= 1.0;
		z.x += 0.5;
		f = vec2(fract(z.x), f.y + 0.8);
	}
	float spalte = floor(z.x);
	float quer = (spalte + 0.5 - 0.5 * mod(reihe, 2.0)) * mass.x;
	float h = hash21(vec2(spalte, reihe));
	float w = floor((reihe + 0.5) * mass.y / (helm ? 0.42 : 0.56) + abs(quer) * (helm ? 3.4 : 1.95));
	float band = mod(w, 3.0);
	vec3 c;
	if (helm) {
		c = band < 0.5 ? vec3(0.060, 0.062, 0.100) : (band < 1.5 ? vec3(0.335, 0.335, 0.300) : vec3(0.088, 0.125, 0.074));
		if (h > 0.95) { c = vec3(0.36, 0.14, 0.05); }
	} else {
		c = band < 0.5 ? vec3(0.250, 0.030, 0.018) : (band < 1.5 ? vec3(0.180, 0.300, 0.090) : vec3(0.440, 0.355, 0.335));
	}
	float fern = smoothstep(0.35, 1.1, max(fwidth(uv.x) / mass.x, fwidth(uv.y) / mass.y));
	c *= mix(0.74 + 0.46 * h, 0.95, fern);
	float kante = smoothstep(0.0, 0.16, f.y - bogen * step(bogen, f.y));
	c *= mix(0.42 + 0.58 * kante, 0.88, fern);
	c *= 0.82 + 0.30 * rauschen(uv * 0.9);
	rau = 0.36 + 0.25 * h;
	return c;
}

void fragment() {
	int teil = int(round(UV2.x));
	vec3 c = vec3(0.03, 0.055, 0.048);
	float rau = 0.6;
	float metall = 0.0;
	if (teil == 0) {
		float winkel = atan(wn.x, -wn.z);
		float u = dot(welt.xz, vec2(cos(winkel), sin(winkel)));
		float tiefe;
		c = turmziegel(u, welt.y, tiefe);
		rau = 0.88;
		vec2 p = vec2(UV.x, welt.y);
		float loch = oeffnung(p, vec2(0.0, 34.6), vec2(0.20, 0.36), false);
		if (UV2.y > 0.5) {
			c = zifferblatt(p - vec2(0.0, 37.6), c, rau);
			loch = max(loch, oeffnung(p, vec2(-1.42, 41.6), vec2(0.23, 0.68), true));
			loch = max(loch, oeffnung(p, vec2(-0.84, 41.6), vec2(0.23, 0.68), true));
			loch = max(loch, oeffnung(p, vec2(1.45, 41.45), vec2(0.78, 0.50), false));
			loch = max(loch, oeffnung(p, vec2(-2.45, 38.2), vec2(0.19, 0.38), false));
			loch = max(loch, oeffnung(p, vec2(2.45, 38.2), vec2(0.19, 0.38), false));
		} else {
			loch = max(loch, oeffnung(p, vec2(-1.2, 41.6), vec2(0.26, 0.68), true));
			loch = max(loch, oeffnung(p, vec2(1.2, 41.6), vec2(0.26, 0.68), true));
		}
		c = mix(c, vec3(0.012, 0.011, 0.010), loch);
	} else if (teil <= 2) {
		c = deckung(UV, teil == 2, rau);
	} else if (teil == 4) {
		// Traufgesims: Balkenkoepfe mit rot gefassten Bogen auf hellem Grund.
		float x = fract(UV.x / 0.46) - 0.5;
		float y = welt.y - 43.0;
		float bogen = smoothstep(0.02, 0.05, abs(length(vec2(x * 0.46, y - 0.16)) - 0.15));
		c = mix(vec3(0.21, 0.035, 0.022), vec3(0.30, 0.255, 0.19), bogen);
		rau = 0.85;
	} else if (teil == 5) {
		c = vec3(0.50, 0.34, 0.10);
		rau = 0.35;
		metall = 0.8;
	} else {
		c *= 0.7 + 0.7 * rauschen(vec2(welt.x + welt.z, welt.y * 0.4) * 5.0);
	}
	ALBEDO = c * (1.0 - 0.25 * naesse);
	ROUGHNESS = rau * (1.0 - 0.4 * naesse);
	METALLIC = metall;
	SPECULAR = teil == 1 || teil == 2 ? 0.55 : 0.3;
}
