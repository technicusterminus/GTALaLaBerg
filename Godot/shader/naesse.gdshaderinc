// Naesse nach Regen und Licht in der Nacht - gemeinsam fuer stadt.gdshader und
// stadtrand.gdshader. Beide Werte setzt scripts/wetter.gd (globale Shader-Parameter,
// angelegt in project.godot).
global uniform float naesse;   // 0 trocken .. 1 klatschnass
global uniform float nacht;    // 0 Tag .. 1 Nacht: Fenster und Schaufenster leuchten

float _n_hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743);
}

float _n_wert(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(_n_hash(i), _n_hash(i + vec2(1.0, 0.0)), f.x),
			mix(_n_hash(i + vec2(0.0, 1.0)), _n_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Nasser Stein, Putz und Asphalt saugen sich voll: dunkler und glatt. Was nach oben schaut
// (Strasse, Platz, Dach), wird ganz nass, Waende nur zum Teil und in Laufspuren. In Mulden
// stehen Pfuetzen - fast schwarz und spiegelglatt, sie zeigen Himmel und Fassaden. Je nasser,
// desto groesser die Pfuetzen; beim Abtrocknen schrumpfen sie zuerst.
void nass(inout vec3 c, inout float rau, inout float spek, vec3 wp, vec3 wn) {
	if (naesse <= 0.002) {
		return;
	}
	// Die Weltnormale aus den Ableitungen zeigt je nach Dreieck auf oder ab: Betrag nehmen.
	float aufwaerts = smoothstep(0.30, 0.60, abs(wn.y));
	float waag = smoothstep(0.92, 0.99, abs(wn.y));
	float lauf = smoothstep(0.45, 0.75, _n_wert(vec2(dot(wp.xz, vec2(0.7071)) * 2.5, wp.y * 0.12)));
	float anteil = mix(0.25 + 0.35 * lauf, 1.0, aufwaerts);
	float w = clamp(naesse * anteil, 0.0, 1.0);
	c *= mix(1.0, 0.58, w);
	// Zwischen den Körnern sammelt sich zuerst ein dünner Wasserfilm.
	// Matte Erhebungen und feuchtere Mulden behalten eigene Glanzbreiten.
	float nah = 1.0-smoothstep(0.04,0.19,length(fwidth(wp)));
	float poren = mix(0.5,_n_wert(wp.xz*9.8 + wp.y*2.1),nah);
	float film = smoothstep(0.22,0.77,poren*0.73+lauf*0.27);
	rau = mix(rau, mix(0.36,0.15,film), w);
	spek = mix(spek, 0.5, w);
	// Pfuetzen: grosse flache Mulden, mit unruhigem Rand.
	// Kleine Mulden (2-4 m), wie zwischen ausgefahrenen Pflastersteinen, nicht ganze Seen.
	float mulde = _n_wert(wp.xz * 0.34) * 0.65 + _n_wert(wp.xz * 1.3) * 0.35;
	float schwelle = 0.83 - 0.115 * smoothstep(0.35, 1.0, naesse);
	mulde += 0.064 * (poren-0.5);
	float pf = smoothstep(schwelle, schwelle + 0.039, mulde) * waag * smoothstep(0.3, 0.6, naesse);
	c = mix(c, c * 0.22, pf);
	rau = mix(rau, 0.02, pf);
	spek = mix(spek, 0.6, pf);
}
