shader_type spatial;
render_mode cull_disabled;
instance uniform float bremse = 0.0;
instance uniform float blinker = 0.0;
instance uniform float licht = 0.0;
uniform vec3 lack : source_color = vec3(0.8);
// 0 frisch gewaschen, 1 taeglich auf der Baustelle.
uniform float abnutzung : hint_range(0.0, 1.0) = 0.6;

// UV.x bezeichnet die Oberfläche, UV.y die Fahrzeugseite. COLOR.a = 0: Wagenfarbe.
varying vec3 lokal;
varying vec3 lrichtung;
void vertex() {
	lokal = VERTEX;
	lrichtung = NORMAL;
}

float wuerfel(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float rauschen(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(wuerfel(i), wuerfel(i + vec3(1, 0, 0)), f.x),
			mix(wuerfel(i + vec3(0, 1, 0)), wuerfel(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(wuerfel(i + vec3(0, 0, 1)), wuerfel(i + vec3(1, 0, 1)), f.x),
			mix(wuerfel(i + vec3(0, 1, 1)), wuerfel(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	ALBEDO = mix(lack, COLOR.rgb, COLOR.a);
	ROUGHNESS = 0.25;
	METALLIC = 0.05;
	int art = int(round(UV.x));
	// Feines nur, solange es groesser als ein Bildpunkt ist.
	float punkt = length(fwidth(lokal));
	if (art == 1) {
		vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
		float himmel = smoothstep(-0.45,0.5,r.y);
		float streif = sin(lokal.x*2.9+lokal.z*3.1+lokal.y*4.0+r.x*3.0);
		himmel += 0.08*smoothstep(0.82,0.97,streif);
		himmel += 0.13*clamp(lokal.y-0.7,0.0,2.0);
		ALBEDO *= 0.55;
		EMISSION = vec3(0.079,0.134,0.187)*himmel*(1.0-licht*0.9);
		ROUGHNESS = 0.116;
		METALLIC = 0.46;
	} else if (art == 2) {
		// Waben des Rueckstrahlers.
		vec2 w = abs(fract(lokal.zy * 70.0) - 0.5);
		ALBEDO *= mix(1.0, 0.65 + 0.8 * max(w.x, w.y), 1.0 - smoothstep(0.003, 0.009, punkt));
		ROUGHNESS = 0.14;
		EMISSION = vec3(1.0,0.015,0.004)*(licht*0.28+1.8*bremse);
	} else if (art == 3) {
		float an = blinker>1.5 ? 1.0 : step(0.5,blinker*UV.y);
		ROUGHNESS = 0.16;
		EMISSION = vec3(3.0,1.05,0.03)*an*step(0.5,fract(TIME*1.45));
	} else if (art == 4) {
		// Vorn Scheinwerfer, hinten Rueckfahrlicht (aus).
		ROUGHNESS = 0.12;
		EMISSION = vec3(0.79,0.92,1.0)*(0.06+licht*2.7*step(0.0,lokal.x));
	} else if (art == 5) {
		ROUGHNESS = 0.62;
		METALLIC = 0.0;
	} else if (art == 6) {
		ROUGHNESS = 0.24;
		METALLIC = 0.85;
	} else if (art == 7) {
		ROUGHNESS = 0.9;
		SPECULAR = 0.15;
	} else if (art == 8) {
		ROUGHNESS = 0.04;
		METALLIC = 1.0;
	}
	if (art == 0 || art >= 5) {
		float flach = abs(lrichtung.y);
		float grob = rauschen(lokal * vec3(2.6, 3.4, 2.6));
		float mittel = rauschen(lokal * 13.0);
		// Spritzschmutz steigt von unten auf, unregelmaessig und zum Heck hin staerker.
		float hoch = 0.50 + 0.45 * grob + 0.10 * smoothstep(1.0, -3.0, lokal.x);
		float spritz = (1.0 - smoothstep(0.18, hoch, lokal.y)) * (0.45 + 0.55 * mittel);
		// Regenlaeufer an senkrechten Flaechen, Staub auf waagrechten.
		float spur = rauschen(vec3(lokal.x * 24.0, lokal.y * 1.3, lokal.z * 24.0));
		float laeufer = smoothstep(0.60, 0.86, spur) * (1.0 - flach) * 0.30;
		float staub = smoothstep(0.6, 0.95, lrichtung.y) * (0.16 + 0.34 * grob * mittel);
		float dreck = clamp((spritz * 1.15 + laeufer + staub) * abnutzung, 0.0, 0.85);
		if (art == 8) { dreck *= 0.15; }
		ALBEDO = mix(ALBEDO, vec3(0.135, 0.108, 0.080), dreck * 0.72);
		ROUGHNESS = mix(ROUGHNESS, 0.92, dreck);
		METALLIC *= 1.0 - dreck;
		// Steinschlag an der Stirn, Kratzer und Rostpunkte am Schweller.
		if (art == 0 && punkt < 0.012) {
			float nah = 1.0 - smoothstep(0.004, 0.012, punkt);
			float ort = max(smoothstep(0.7, 1.0, lrichtung.x) * (1.0 - smoothstep(0.5, 1.3, lokal.y)),
					1.0 - smoothstep(0.3, 0.55, lokal.y));
			float korn = smoothstep(0.83, 0.90, rauschen(lokal * 62.0)) * smoothstep(0.35, 0.6, mittel);
			ALBEDO = mix(ALBEDO, vec3(0.16, 0.062, 0.028), korn * ort * nah * abnutzung);
			ROUGHNESS = mix(ROUGHNESS, 0.95, korn * ort * nah);
		}
	}
	if (!FRONT_FACING) { ALBEDO *= 0.11; EMISSION = vec3(0.0); }
}
