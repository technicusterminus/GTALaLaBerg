// Himmel mit Wolken. Ein glatter Verlauf sieht nach Computerspiel von 2005 aus;
// auf jedem Foto vom Hauptplatz stehen Schoenwetterwolken ueber den Daechern.
// Kraeftiges Blau im Zenit, heller am Horizont, Sonne mit Hof, Haufenwolken mit
// heller Oberseite und grauerer Unterseite, die langsam ziehen.
shader_type sky;

uniform vec3 zenit : source_color = vec3(0.12, 0.33, 0.78);
uniform vec3 horizont : source_color = vec3(0.60, 0.75, 0.93);
uniform vec3 boden : source_color = vec3(0.32, 0.30, 0.27);
uniform float wolken_menge : hint_range(0.0, 1.0) = 0.45;
// Tageszeit und Wetter (tageszeit.gd): grauere, dichtere Wolken bei Regen; nachts Sterne und
// der Mond (zweites gerichtetes Licht).
uniform float bedeckt : hint_range(0.0, 1.0) = 0.0;
uniform vec3 wolken_licht : source_color = vec3(1.0, 0.98, 0.95);
global uniform float nacht;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rausch(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * rausch(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(horizont, zenit, pow(h, 0.45));
	if (d.y < 0.0) {
		c = mix(horizont * 0.9, boden, clamp(-d.y * 5.0, 0.0, 1.0));
	}
	// Sonne: scharfe Scheibe und ein weicher Hof.
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	vec3 sonne = LIGHT0_COLOR * LIGHT0_ENERGY;
	c += sonne * (pow(s, 1800.0) * 25.0 + pow(s, 12.0) * 0.18);

	// Wolken auf einer gedachten Ebene ueber der Stadt; zum Horizont hin
	// gedraengt und blasser, wie in echt.
	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.12) * 1.1 + TIME * vec2(0.006, 0.0025);
		float w = fbm(uv * 1.6);
		float dichte = smoothstep(0.62 - wolken_menge * 0.25, 0.82, w);
		// Oberseite hell (Sonne), Unterseite grauer: zweimal versetzt abgetastet.
		float licht = clamp((w - fbm(uv * 1.6 + LIGHT0_DIRECTION.xz * 0.06)) * 6.0 + 0.6, 0.0, 1.0);
		vec3 wolke = mix(vec3(0.62, 0.66, 0.72), wolken_licht, licht) * 1.15;
		wolke = mix(wolke, vec3(0.42, 0.44, 0.47) * (0.6 + 0.4 * licht), bedeckt);
		dichte = mix(dichte, smoothstep(0.3, 0.6, w), bedeckt);
		dichte *= smoothstep(0.0, 0.22, d.y);
		c = mix(c, wolke, dichte * 0.95);
	}
	if (nacht > 0.01 && d.y > 0.0) {
		// Sterne: feste Punkte auf der Himmelskugel, hinter den Wolken verborgen.
		vec2 zelle = floor(d.xz / (d.y + 0.35) * 260.0);
		float stern = step(0.9975, hash(zelle)) * (0.4 + 0.6 * hash(zelle + 3.1));
		float frei = 1.0 - clamp(bedeckt + wolken_menge * 0.3, 0.0, 1.0);
		c += vec3(0.85, 0.9, 1.0) * stern * nacht * smoothstep(0.05, 0.3, d.y) * frei;
		// Mond
		float m = max(dot(d, LIGHT1_DIRECTION), 0.0);
		c += vec3(0.9, 0.92, 1.0) * (smoothstep(0.9996, 0.9998, m) * 2.0 + pow(m, 60.0) * 0.08) * nacht;
	}
	COLOR = c;
}
