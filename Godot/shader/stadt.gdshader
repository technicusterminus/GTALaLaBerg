// Die Stadt mit Oberflaechen statt Einheitsfarben. Die Daten haben weder
// Normalen noch Texturkoordinaten - alles hier entsteht aus der Weltposition:
// Fenster, Laeden und Putz an den Waenden, Ziegel auf den Daechern, Pflaster
// auf Plaetzen und Gehwegen. Keine einzige Textur, kein zusaetzliches Dreieck;
// das ist Absicht, denn die Stadt laeuft auch auf einer integrierten Grafik.
//
// Die Flaechennormale kommt wie bisher aus den Bildschirmableitungen.
shader_type spatial;
render_mode cull_disabled;

// Grundfarbe der Flaeche, wie sie aus den Stadtdaten kommt.
uniform vec3 farbe = vec3(0.7);
uniform float rauheit : hint_range(0.0, 1.0) = 0.9;
uniform float glanz : hint_range(0.0, 1.0) = 0.0;
// Waagerechte Flaechen: feste Normale nach oben im Vertex-Shader, sonst greift
// der Normal-Bias der Schatten nicht (Shadow-Acne am Boden).
uniform bool oben = false;
// 0 flach, 1 Gelaende, 2 Wasser, 3 Wand, 4 Dach, 5 Pflaster, 6 Asphalt, 7 Sockel,
// 8 Ladenzone (Schaufenster), 9 Tuer (Holz)
uniform int stil = 0;

varying vec3 welt;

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

float rauschen(vec2 p) {
	return wert(p) * 0.5 + wert(p * 2.07) * 0.3 + wert(p * 4.3) * 0.2;
}

// Die Farben der Stadtdaten sind fuer Unreal linear gedacht und wirkten in Godot
// verwaschen, fast pastell. Etwas mehr Saettigung und Tiefe macht aus "blassblau"
// wieder einen Altstadtputz.
vec3 kraeftig(vec3 c, float s) {
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	return max(mix(vec3(g), c, s), vec3(0.0));
}

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (oben) {
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	// Dieselbe Normale in Weltkoordinaten - fuer die Muster, die an der Wand
	// waagerecht und an der Schraege des Dachs entlang laufen muessen.
	vec3 wn = normalize(cross(dFdx(welt), dFdy(welt)));
	// Waagerechte Richtung entlang der Flaeche und die Koordinate darauf.
	vec2 t = normalize(vec2(-wn.z, wn.x) + vec2(1e-5));
	float u = dot(welt.xz, t);
	float abstand = length(VERTEX);

	// Die Farben der Stadtdaten sind sRGB-Werte (Hex aus der Palette in
	// prepare-stadt.cjs, durch 255 geteilt). Godot rechnet linear - ohne die
	// Umrechnung wurde jeder Ton ausgebleicht, aus Ocker und Altrosa ein
	// einheitliches Pastell-Lila.
	vec3 c = pow(max(farbe, vec3(0.0)), vec3(2.2));
	float rau = rauheit;
	float spek = 0.2 + 0.6 * glanz;
	float metall = 0.0;
	vec3 leuchten = vec3(0.0);

	if (stil == 1) {
		float g = wert(welt.xz / 41.0) * 0.55 + wert(welt.xz / 8.0) * 0.3
				+ wert(welt.xz / 1.9) * 0.15;
		c *= 0.80 + 0.40 * g;
		float steil = smoothstep(0.93, 0.72, abs(wn.y));
		c = mix(c, vec3(0.20, 0.13, 0.07) * (0.8 + 0.4 * g), steil);
	} else if (stil == 2) {
		float w1 = wert(welt.xz / 11.0 + vec2(TIME * 0.05, TIME * 0.03));
		float w2 = wert(welt.xz / 2.6 - vec2(TIME * 0.11, TIME * 0.07));
		c *= 0.78 + 0.45 * w1;
		float rand = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
		c = mix(c, vec3(0.30, 0.45, 0.65), rand * 0.65);
		leuchten = vec3(0.9, 0.95, 1.0) * pow(w2, 9.0) * 0.55;
		rau = 0.06;
	} else if (stil == 3 && abs(wn.y) < 0.35) {
		// --- Wand: Putz, Fenster, Laeden ------------------------------------
		// Die Palette ist im Exporter schon um 45 % gesaettigt worden. Nach der
		// Umrechnung ins Lineare war das zu viel, vor allem beim Graublau: aus
		// einem blassen Landsberger Graublau wurde ein Kobaltblau. Blau wird
		// deshalb deutlich, alles andere nur wenig zurueckgenommen.
		float blaustich = smoothstep(0.0, 0.08, c.b - max(c.r, c.g));
		c = kraeftig(c, mix(0.9, 0.45, blaustich));
		// Putz: grosse Flecken und feine Koernung, nach unten etwas schmutziger.
		float putz = rauschen(vec2(u, welt.y) * 1.7);
		c *= 0.88 + 0.16 * putz;
		c *= 0.94 + 0.06 * wert(vec2(u, welt.y) * 23.0);

		// Raster: ein Geschoss 3,1 m, eine Fensterachse 2,7 m. Die Hoehe zaehlt
		// ab einem festen Grund, damit Nachbarhaeuser ihre Fenster nicht alle auf
		// derselben Linie haben, wird die Achse je Haus ein Stueck verschoben.
		vec2 zelle = vec2(u / 2.7, (welt.y - 0.6) / 3.1);
		vec2 nr = floor(zelle);
		vec2 f = fract(zelle);
		float h = hash21(nr + vec2(17.0, 3.0));
		float h2 = hash21(nr.yx + vec2(5.0, 41.0));

		// In der Ferne verschwimmt das Raster - dort lieber gar keine Fenster als
		// flimmernde.
		float nah = 1.0 - smoothstep(180.0, 320.0, abs(abstand));
		// Fensteroeffnung mit Laibung: aussen der Rahmen, innen das Glas.
		float fx0 = 0.33, fx1 = 0.67, fy0 = 0.26, fy1 = 0.80;
		float im_fenster = step(fx0, f.x) * step(f.x, fx1) * step(fy0, f.y) * step(f.y, fy1);
		float rahmen = im_fenster * (1.0 - step(fx0 + 0.035, f.x) * step(f.x, fx1 - 0.035)
				* step(fy0 + 0.035, f.y) * step(f.y, fy1 - 0.03));
		// Kreuzstock in der Mitte: das typische Altstadtfenster.
		float kreuz = im_fenster * (step(abs(f.x - 0.5), 0.012) + step(abs(f.y - 0.60), 0.012));
		float glas = im_fenster * (1.0 - rahmen) * (1.0 - clamp(kreuz, 0.0, 1.0));
		// Fensterbank unter dem Fenster, einen Hauch breiter.
		float bank = step(fx0 - 0.03, f.x) * step(f.x, fx1 + 0.03) * step(fy0 - 0.045, f.y) * step(f.y, fy0);
		// Faschen: der hellere Putzrahmen ums Fenster, ganz Bayern hat ihn.
		float fasche = step(fx0 - 0.07, f.x) * step(f.x, fx1 + 0.07) * step(fy0 - 0.06, f.y)
				* step(f.y, fy1 + 0.06) * (1.0 - im_fenster);
		// Fensterlaeden an gut der Haelfte der Haeuser, je Fenster gleich.
		float laeden = step(0.45, h2) * (step(fx0 - 0.15, f.x) * step(f.x, fx0 - 0.01)
				+ step(fx1 + 0.01, f.x) * step(f.x, fx1 + 0.15)) * step(fy0, f.y) * step(f.y, fy1);
		vec3 ladenfarbe = mix(vec3(0.10, 0.22, 0.12), vec3(0.30, 0.16, 0.08), step(0.75, h2));
		// Lamellen der Laeden.
		float lamelle = 0.85 + 0.15 * step(0.5, fract(f.y * 38.0));

		vec3 wand = c;
		wand = mix(wand, wand * 1.12 + vec3(0.04), fasche * 0.9);
		wand = mix(wand, ladenfarbe * lamelle, clamp(laeden, 0.0, 1.0));
		wand = mix(wand, vec3(0.78, 0.76, 0.72), bank);
		wand = mix(wand, vec3(0.86, 0.84, 0.80), clamp(rahmen + kreuz, 0.0, 1.0));
		// Glas: dunkel, spiegelnd; hinter manchen Scheiben ein Vorhang.
		vec3 scheibe = mix(vec3(0.04, 0.05, 0.06), vec3(0.42, 0.38, 0.30), step(0.82, h) * 0.6);
		wand = mix(wand, scheibe, glas);
		c = mix(c, wand, nah);
		rau = mix(rau, 0.08, glas * nah);
		spek = mix(spek, 0.9, glas * nah);
		// Unten an der Wand: Spritzwasser und Strassenschmutz.
		c *= 0.86 + 0.14 * smoothstep(0.0, 1.4, fract((welt.y - 0.6) / 3.1 + 0.0) + step(1.0, nr.y));
	} else if (stil == 3) {
		// Waagerechte Teile der Waende (Gesimse, Simse): einfach etwas heller.
		c = kraeftig(c, 1.0) * 1.05;
	} else if (stil == 4) {
		// --- Dach: Biberschwanz-Ziegel ---------------------------------------
		// Gebrannter Ton altert ins Braune: die Palette ist nach der Umrechnung
		// zu leuchtend rot, deshalb etwas Saettigung raus und eine Spur Braun.
		vec3 ziegel = kraeftig(c, 0.78) * vec3(1.0, 0.92, 0.85) * 1.1;
		if (abs(wn.y) > 0.97) {
			// Flachdach: Kies statt Ziegel.
			c = kraeftig(c, 0.4) * (0.8 + 0.25 * rauschen(welt.xz * 3.0));
		} else {
			// Reihen laufen waagerecht, die Ziegel versetzt wie im Mauerverband.
			float reihe = welt.y / 0.17;
			float rn = floor(reihe);
			float spalte = u / 0.19 + 0.5 * mod(rn, 2.0);
			float sn = floor(spalte);
			float fr = fract(reihe);
			float fs = fract(spalte);
			float stein = hash21(vec2(rn, sn));
			// Biberschwanz: unten gerundet, der Schatten der Reihe darueber.
			float rund = length(vec2((fs - 0.5) * 1.6, max(0.0, 0.45 - fr) * 2.0));
			float fuge = smoothstep(0.02, 0.10, fr) * smoothstep(0.0, 0.08, fs) * smoothstep(1.0, 0.92, fs);
			float schatten = 0.72 + 0.28 * smoothstep(0.0, 0.35, fr) * step(rund, 1.0);
			vec3 z = ziegel * (0.80 + 0.30 * stein) * schatten * (0.65 + 0.35 * fuge);
			// Alte Daecher: Moos und Russ in grossen Flecken.
			float alt = rauschen(vec2(u, welt.y) * 0.35);
			z = mix(z, vec3(0.20, 0.22, 0.12), smoothstep(0.62, 0.85, alt) * 0.45);
			float nah = 1.0 - smoothstep(150.0, 400.0, abs(abstand));
			c = mix(ziegel * (0.85 + 0.2 * alt), z, nah);
		}
		rau = 0.75;
	} else if (stil == 5) {
		// --- Pflaster: Kopfsteine im Reihenverband ---------------------------
		vec2 p = welt.xz / vec2(0.22, 0.16);
		float rn = floor(p.y);
		p.x += 0.5 * mod(rn, 2.0) + (hash21(vec2(rn, 1.0)) - 0.5) * 0.3;
		vec2 sn = floor(p);
		vec2 fs = fract(p);
		float stein = hash21(sn);
		float kante = smoothstep(0.0, 0.14, fs.x) * smoothstep(1.0, 0.86, fs.x)
				* smoothstep(0.0, 0.18, fs.y) * smoothstep(1.0, 0.82, fs.y);
		// Heller Granit wie auf dem Hauptplatz, nicht das dunkle Grau der Daten.
		vec3 grau = mix(vec3(0.40, 0.38, 0.34), kraeftig(c, 0.5), 0.3);
		vec3 s = grau * (0.70 + 0.40 * stein) * (0.55 + 0.45 * kante);
		s *= 0.85 + 0.25 * rauschen(welt.xz * 0.4);
		float nah = 1.0 - smoothstep(60.0, 160.0, abs(abstand));
		c = mix(grau * (0.75 + 0.25 * rauschen(welt.xz * 0.4)), s, nah);
		rau = mix(0.95, 0.55, kante * stein * nah);
	} else if (stil == 6) {
		// --- Asphalt: Koernung, ausgebesserte Flecken, Fahrspuren --------------
		float k = rauschen(welt.xz * 0.9);
		float flicken = smoothstep(0.66, 0.72, rauschen(welt.xz * 0.12));
		c = vec3(0.16, 0.16, 0.17) * (0.85 + 0.3 * k);
		c = mix(c, vec3(0.11, 0.11, 0.12), flicken * 0.7);
		c *= 0.92 + 0.12 * wert(welt.xz * 18.0);
		rau = 0.8;
	} else if (stil == 7) {
		// --- Sockel: Naturstein, dunkler als der Putz darueber ----------------
		float quader = step(0.04, fract(welt.y / 0.45)) * step(0.03, fract(u / 0.9 + 0.5 * floor(welt.y / 0.45)));
		c = kraeftig(c, 0.7) * (0.70 + 0.20 * rauschen(vec2(u, welt.y) * 2.0)) * (0.75 + 0.25 * quader);
		rau = 0.9;
	}
	if (stil == 8) {
		// --- Ladenzone: Schaufenster im Erdgeschoss der Altstadthaeuser -------
		// Je Joch 3,4 m: ein Steinpfeiler, dann das Fenster mit schmalem Rahmen
		// und einer Sprosse; jedes zweite oder dritte Joch ist eine Ladentuer.
		float joch = u / 3.4;
		float jn = floor(joch);
		float fj = fract(joch);
		float hj = hash21(vec2(jn, 7.0));
		float pfeiler = step(fj, 0.13);
		float rahmen = step(0.13, fj) * (step(fj, 0.16) + step(0.96, fj));
		float sprosse = step(abs(fj - 0.56), 0.008) * step(hj, 0.6);
		vec3 stein = vec3(0.62, 0.58, 0.52) * (0.85 + 0.2 * rauschen(vec2(u, welt.y) * 3.0));
		// Glas: dunkel, im Innern ein warmer Schimmer von der Auslage.
		// Glas: fast schwarz und spiegelnd; dahinter nur ein Hauch warmer Auslage,
		// sonst liest es sich als Bretterwand.
		vec3 innen = mix(vec3(0.020, 0.024, 0.030), vec3(0.16, 0.11, 0.06), hj * 0.35);
		vec3 rahmenfarbe = mix(vec3(0.12, 0.10, 0.08), vec3(0.75, 0.72, 0.66), step(0.5, hj));
		c = innen;
		c = mix(c, rahmenfarbe, clamp(rahmen + sprosse, 0.0, 1.0));
		c = mix(c, stein, pfeiler);
		float glas = (1.0 - pfeiler) * (1.0 - clamp(rahmen + sprosse, 0.0, 1.0));
		rau = mix(0.85, 0.05, glas);
		spek = mix(0.3, 0.9, glas);
		leuchten += innen * glas * 0.15;
	} else if (stil == 9) {
		// --- Tuer: senkrechte Bretter mit Fugen, dunkles Holz --------------------
		float brett = fract(u / 0.13);
		float fuge = smoothstep(0.0, 0.08, brett) * smoothstep(1.0, 0.92, brett);
		float maser = wert(vec2(u * 30.0, welt.y * 2.0));
		c = c * (0.75 + 0.25 * fuge) * (0.85 + 0.25 * maser);
		rau = 0.7;
	}
	ALBEDO = c;
	ROUGHNESS = rau;
	SPECULAR = spek;
	METALLIC = metall;
	EMISSION = leuchten;
	NORMAL = n;
}
