// Gemeinsamer Teil von auto.gdshader (Lack, Reifen, Innenraum) und auto_glas.gdshader
// (Scheiben mit Durchsicht): Uniforms, Ansichten mit Masken und Relief, Lampen, Umgebung.


global uniform float nacht;
uniform vec3 farbe = vec3(0.5);
uniform bool lackiert = false;
uniform bool instanziert = false;
// Rad und Bremse (Wagenmesh.rad_netz), Innenraum: das Teil steht in UV2.x.
uniform bool rad_teile = false;
uniform bool glas = false;
uniform bool bus = false;
uniform bool coupe = false;
uniform vec2 linse;
uniform vec3 optik = vec3(0.05,0.0,0.15);
uniform vec4 fenster;
uniform float gurt;
// Glashaus (auto_glas.gdshader): Scheiben, Dichtung und Holme werden gerechnet, nicht aus den
// Fotos gemischt. scheibenweg: Weg ueber das Dach am Anfang und Ende von Front- und Heckscheibe.
uniform bool glashaus = false;
uniform vec4 scheibenweg = vec4(0.0);
// Fernnetze haben keine eigenen Scheiben, dort bleibt das gezeichnete Glas.
uniform bool eigene_scheiben = false;
uniform bool rennwagen = false;
uniform float rauheit : hint_range(0.0, 1.0) = 0.35;
uniform float metall : hint_range(0.0, 1.0) = 0.0;
uniform vec3 leuchten = vec3(0.0);
// Linienzeichnung (Tuerfugen, Fenster, Leisten) als Detail auf dem Lack: Seitenansicht und
// Draufsicht, auf ihre Umrisse beschnitten (u ueber die Laenge, vorn = 0).
uniform bool detail_an = false;
// Zweiraeder: der weisse Grund der Zeichnung wird ausgeschnitten (nur Rohre und Teile bleiben).
uniform bool ausschneiden = false;
uniform sampler2D tex_seite : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_oben : source_color, filter_linear_mipmap, repeat_disable;
uniform float laenge = 4.3;
uniform float seite_hoehe = 1.59;
uniform float oben_breite = 1.94;
uniform sampler2D tex_front : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_heck : source_color, filter_linear_mipmap, repeat_disable;
uniform float front_breite = 2.08;
uniform float heck_breite = 2.08;
// Masken je Ansicht (Tools/baue_auto_modelle.py, vom Bildmodell segmentiert): R Lack,
// G Glas, B Lampen, A Hoehe (1 oben; Fugen, Grill, Einlaesse tief).
uniform sampler2D maske_seite : filter_linear_mipmap, repeat_disable;
uniform sampler2D maske_oben : filter_linear_mipmap, repeat_disable;
uniform sampler2D maske_front : filter_linear_mipmap, repeat_disable;
uniform sampler2D maske_heck : filter_linear_mipmap, repeat_disable;

// Je Wagen (set_instance_shader_parameter): Bremslicht 0..1, Blinker -1 links, +1 rechts,
// 2 Warnblinker, 0 aus; Abblendlicht 0..1. Die Lampen selbst stehen in der Zeichnung: rote
// Flaechen hinten, orange an den Ecken, helle Scheinwerfer vorn.
instance uniform float bremse = 0.0;
instance uniform float blinker = 0.0;
instance uniform float licht = 0.0;

// Relief: Hoehe im Alpha der Masken (Tools/baue_auto_modelle.py). Daraus Parallaxe (Fugen, Grill, Scheiben liegen sichtbar tiefer) und
// gekippte Normalen (Kanten fangen Licht). relief: Tiefe in Metern.
uniform float relief = 0.005;

varying vec3 instanzfarbe;
varying vec3 lok;
varying vec3 lnorm;
varying vec4 haus;         // Glashaus: quer 0..1, Dachstreifen, halbe Breite, Weg uebers Dach
varying vec3 lok_blick;   // vom Punkt zur Kamera, in Wagenkoordinaten
varying vec3 achse_x;     // Wagenachsen im Blickraum (fuer die gekippten Normalen)
varying vec3 achse_y;
varying vec3 achse_z;

void vertex() {
	instanzfarbe = COLOR.rgb;
	lok = VERTEX;
	lnorm = NORMAL;
	haus = vec4(UV, UV2);
	// Nur die Funktion zeichnung() liest die lokale Blickrichtung. Auch die
	// Glasscheiben rufen sie ausschließlich bei eingeschalteten Details auf.
	if (detail_an) {
		vec3 kamera = (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
		lok_blick = kamera - VERTEX;
		achse_x = normalize(MODELVIEW_MATRIX[0].xyz);
		achse_y = normalize(MODELVIEW_MATRIX[1].xyz);
		achse_z = normalize(MODELVIEW_MATRIX[2].xyz);
	}
}

float kasten(vec2 p, vec2 a, vec2 b, float r) {
	vec2 q = abs(p - 0.5 * (a + b)) - 0.5 * (b - a) + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Seitenfenster des Kleinbusses, Masse aus der Seitenansicht: x Meter ab Bug, y ueber Boden.
// Tuerfenster mit schraeger Vorderkante und Steg, dahinter drei Scheiben im schwarzen Band.
// Ergebnis: x Scheibe, y Dichtung und Rahmen.
vec2 busfenster(vec2 p) {
	float tuer = max(kasten(p, vec2(1.0, 1.375), vec2(2.085, 2.055), 0.07),
			dot(p - vec2(1.325, 1.375), vec2(-0.879, 0.477)));
	float steg = abs(p.x - 1.565 - 0.158 * (p.y - 1.35)) - 0.016;
	float band = kasten(p, vec2(2.30, 1.375), vec2(5.52, 2.09), 0.05);
	float spalt = min(abs(p.x - 3.662), abs(p.x - 4.886)) - 0.005;
	float scheibe = min(min(kasten(p, vec2(2.37, 1.445), vec2(3.56, 2.025), 0.06),
			kasten(p, vec2(3.75, 1.445), vec2(4.80, 2.025), 0.06)),
			kasten(p, vec2(4.96, 1.445), vec2(5.45, 2.025), 0.06));
	float klar = max(1.0 - smoothstep(-0.004, 0.0, max(tuer, -steg)), 1.0 - smoothstep(-0.004, 0.0, scheibe));
	float rahmen = max(1.0 - smoothstep(0.028, 0.034, tuer), 1.0 - smoothstep(-0.003, 0.003, max(band, -spalt)));
	return vec2(klar, rahmen);
}

// Eine Ansicht mit Parallaxe: uv die Abbildung, uv_je_m ihre Ableitung nach den beiden
// Ebenenachsen, blick_ebene/blick_senk der Blick in Ebene und senkrecht dazu. Liefert die
// Farbe, in m die Masken (Lack, Glas, Lampe) und in stoer die Neigung der Hoehe (m je m).
vec3 ansicht(sampler2D tex, sampler2D mtex, vec2 uv, vec2 uv_je_m, vec2 blick_ebene,
		float blick_senk, out vec3 m, out vec2 stoer, out float fuge) {
	float h = texture(mtex, uv).a;
	vec2 schub = -blick_ebene / max(abs(blick_senk), 0.25) * (1.0 - h) * relief;
	vec2 uv2 = uv + schub * uv_je_m;
	vec2 e = 1.5 / vec2(textureSize(mtex, 0));
	float ha = texture(mtex, uv2 + vec2(e.x, 0.0)).a - texture(mtex, uv2 - vec2(e.x, 0.0)).a;
	float hb = texture(mtex, uv2 + vec2(0.0, e.y)).a - texture(mtex, uv2 - vec2(0.0, e.y)).a;
	stoer = vec2(ha / (2.0 * e.x) * uv_je_m.x, hb / (2.0 * e.y) * uv_je_m.y) * relief;
	m = texture(mtex, uv2).rgb;
	// Schmale dunkle Linien gegen ihre naechste Umgebung: Spaltmasse von Tuer, Haube, Klappe.
	// Nur innerhalb des Lacks, damit Schatten und schwarze Anbauteile nicht als Fuge gelten.
	vec3 bild = texture(tex, uv2).rgb;
	float nah = dot(textureLod(tex, uv2, 3.0).rgb, vec3(0.333));
	fuge = clamp((1.0 - dot(bild, vec3(0.333)) / max(nah, 0.05)) * 2.0 - 0.12, 0.0, 1.0)
			* smoothstep(0.80, 0.97, textureLod(mtex, uv2, 4.0).r);
	return bild;
}

// Der weisse Fotogrund schlaegt am Umriss durch: dort neutrales Blech statt Fransen.
// rand: auch der graue Uebergang, den die Maske nicht zuordnet (schwarze Leisten bleiben).
void saeume(sampler2D tex, vec2 uv, float gilt, float rand, inout vec3 t, inout vec3 m, inout vec2 stoer) {
	vec3 umfeld = textureLod(tex, uv, 2.5).rgb;
	float hell = max(smoothstep(0.80, 0.90, min(umfeld.r, min(umfeld.g, umfeld.b))),
			smoothstep(0.86, 0.94, min(t.r, min(t.g, t.b))));
	float saett = max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b));
	float grau = smoothstep(0.10, 0.20, dot(t, vec3(0.333))) * (1.0 - smoothstep(0.08, 0.16, saett))
			* (1.0 - smoothstep(0.5, 0.8, m.r));
	float w = max(hell * gilt, grau * rand) * (1.0 - smoothstep(0.3, 0.6, m.b)) * (1.0 - smoothstep(0.3, 0.6, m.g));
	t = mix(t, vec3(0.52), w);
	m = mix(m, vec3(1.0, 0.0, 0.0), w);
	stoer *= 1.0 - w;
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

// Strassenschmutz: Spritzer von unten, Laeufer an den Flanken, Staub auf dem Dach. Wie viel,
// haengt an Farbe und Laenge: nicht jeder Wagen war gleich lang nicht in der Waschanlage.
float strassenschmutz(vec3 lack_farbe) {
	float stufe = mix(0.12, 0.75, fract(dot(lack_farbe, vec3(17.3, 41.7, 29.1)) + laenge * 3.7));
	float grob = rauschen(lok * vec3(2.6, 3.4, 2.6));
	float mittel = rauschen(lok * 13.0);
	float spur = rauschen(vec3(lok.x * 24.0, lok.y * 1.3, lok.z * 24.0));
	float spritz = (1.0 - smoothstep(0.16, 0.42 + 0.42 * grob, lok.y)) * (0.4 + 0.6 * mittel);
	float laeufer = smoothstep(0.64, 0.88, spur) * (1.0 - abs(lnorm.y)) * 0.16;
	float staub = smoothstep(0.7, 0.97, lnorm.y) * 0.22 * grob * mittel;
	return clamp((spritz + laeufer + staub) * stufe, 0.0, 0.8);
}

// Die vier Ansichten, nach der Richtung der Flaeche gemischt. Lack (Maske R) wird mit der
// Wagenfarbe getoent, alles andere bleibt, wie es gezeichnet ist. Aus: glas (Maske G),
// chrom (sehr helle, ungesaettigte Teile ausserhalb von Lack, Glas, Lampen), leucht (die
// Emission der Lampen: Rueck-/Bremslicht, Blinker, Scheinwerfer) und die Normalenstoerung.
vec3 zeichnung(vec3 lack_farbe, out float glas_m, out float chrom, out vec3 leucht,
		out vec3 stoerung, out float matt) {
	float u = 0.5 - lok.x / laenge;
	vec3 v = normalize(lok_blick);
	vec2 sg; vec2 og; vec2 fg; vec2 hg;
	vec3 ms; vec3 mo; vec3 mf; vec3 mh;
	float us; float uo; float uf; float uh;
	vec3 ts = ansicht(tex_seite, maske_seite, vec2(u, 1.0 - lok.y / seite_hoehe),
			vec2(-1.0 / laenge, -1.0 / seite_hoehe), v.xy, v.z, ms, sg, us);
	vec3 to = ansicht(tex_oben, maske_oben, vec2(u, lok.z / oben_breite + 0.5),
			vec2(-1.0 / laenge, 1.0 / oben_breite), v.xz, v.y, mo, og, uo);
	// Von vorn gesehen liegt die rechte Wagenseite (+Z) links im Bild, von hinten rechts.
	vec3 tf = ansicht(tex_front, maske_front, vec2(0.5 - lok.z / (bus ? 2.14 : front_breite), 1.0 - lok.y / seite_hoehe),
			vec2(-1.0 / front_breite, -1.0 / seite_hoehe), v.zy, v.x, mf, fg, uf);
	vec3 th = ansicht(tex_heck, maske_heck, vec2(0.5 + lok.z / heck_breite, 1.0 - lok.y / seite_hoehe),
			vec2(1.0 / heck_breite, -1.0 / seite_hoehe), v.zy, v.x, mh, hg, uh);
	float ws = pow(abs(lnorm.z), 2.0);
	float wo = pow(max(lnorm.y, 0.0), 2.0);
	float wf = pow(max(lnorm.x, 0.0), 2.0);
	float wh = pow(max(-lnorm.x, 0.0), 2.0);
	// Schmales Mischband: keine zweite Haube oder Seitenleuchte auf dem Grill.
	if (!ausschneiden) {
		ws *= ws;
		wo *= wo;
		wf *= wf;
		wh *= wh;
		// Ueber der Guertellinie noch schaerfer trennen: an den Holmen zeigten sonst zwei
		// Ansichten zugleich ihre Scheibenkante.
		float holm = smoothstep(gurt - 0.06, gurt + 0.06, lok.y);
		ws = mix(ws, ws * ws, holm);
		wo = mix(wo, wo * wo, holm);
		wf = mix(wf, wf * wf, holm);
		wh = mix(wh, wh * wh, holm);
		float rand = smoothstep(0.30, 0.36, abs(lok.z));   // nicht die weissen Kennzeichen
		float aussen_w = max(smoothstep(0.70, 0.78, abs(lok.z)), holm);
		vec3 fs = ts.rgb; vec3 fo = to.rgb; vec3 ff = tf.rgb; vec3 fh = th.rgb;
		saeume(tex_seite, vec2(u, 1.0 - lok.y / seite_hoehe), 1.0, 1.0, fs, ms, sg);
		saeume(tex_oben, vec2(u, lok.z / oben_breite + 0.5), 1.0, 1.0, fo, mo, og);
		saeume(tex_front, vec2(0.5 - lok.z / (bus ? 2.14 : front_breite), 1.0 - lok.y / seite_hoehe), rand, aussen_w, ff, mf, fg);
		saeume(tex_heck, vec2(0.5 + lok.z / heck_breite, 1.0 - lok.y / seite_hoehe), rand, aussen_w, fh, mh, hg);
		ts = fs; to = fo; tf = ff; th = fh;
		// An der Haubenkante nicht ein zweites Mal die in der Draufsicht
		// enthaltenen Lampen und Grillteile auf das Blech projizieren.
		float nase = (1.0-smoothstep(0.08,0.19,u))*smoothstep(0.34,0.67,lnorm.y);
		to = mix(to,vec3(0.52),nase);
		mo = mix(mo,vec3(1.0,0.0,0.0),nase);
		og *= 1.0-nase;
		// Dasselbe an der Heckkante: die Rueckleuchten zeigt schon die Heckansicht.
		float heckl = max(smoothstep(0.74,0.82,u),1.0-smoothstep(0.24,0.31,u))
				* smoothstep(0.02,0.10,textureLod(maske_oben, vec2(u, lok.z / oben_breite + 0.5), 5.0).b);
		to = mix(to,vec3(0.52),heckl);
		mo = mix(mo,vec3(1.0,0.0,0.0),heckl);
		og *= 1.0-heckl;
		uo *= 1.0-heckl;
		uo *= 1.0-nase;
		if (bus && u<0.14 && lok.y<gurt) {
			float bug = 1.0-smoothstep(0.04,0.135,u);
			wf = mix(wf,1.0,bug);
			wo *= 1.0-bug;
			ws *= 1.0-bug;
		}
	}
	float wsum = max(ws + wo + wf + wh, 0.001);
	vec3 tc = (ts * ws + to * wo + tf * wf + th * wh) / wsum;
	vec3 mk = (ms * ws + mo * wo + mf * wf + mh * wh) / wsum;
	stoerung = (vec3(-sg.x, -sg.y, 0.0) * ws + vec3(-og.x, 0.0, -og.y) * wo
			+ vec3(0.0, -fg.y, -fg.x) * wf + vec3(0.0, -hg.y, -hg.x) * wh) / wsum;
	float lum = dot(tc, vec3(0.333));
	if (!ausschneiden) {
		// Blech und Anbauteile getrennt mischen: sonst hellt das neutrale Blechgrau der einen
		// Ansicht Grill, Einlaesse und Lampenraender der anderen zu grauen Schlieren auf.
		vec4 w4 = vec4(ws, wo, wf, wh);
		vec4 blech4 = w4 * (vec4(ms.r, mo.r, mf.r, mh.r) + 0.001);
		vec4 rest4 = w4 * (vec4(1.001) - vec4(ms.r, mo.r, mf.r, mh.r));
		vec4 hell4 = vec4(dot(ts, vec3(0.333)), dot(to, vec3(0.333)), dot(tf, vec3(0.333)), dot(th, vec3(0.333)));
		lum = dot(hell4, blech4) / max(dot(blech4, vec4(1.0)), 0.0001);
		tc = (ts * rest4.x + to * rest4.y + tf * rest4.z + th * rest4.w) / max(dot(rest4, vec4(1.0)), 0.0001);
	}
	// Fugen nur aus der klar fuehrenden Ansicht, gestreckte Nebenansichten schmieren.
	vec4 fuehrung = smoothstep(vec4(0.6), vec4(0.85), vec4(ws, wo, wf, wh) / wsum);
	float fuge = dot(fuehrung, vec4(us, uo, uf, uh));
	float saett = max(max(tc.r, tc.g), tc.b) - min(min(tc.r, tc.g), tc.b);
	float lack = smoothstep(0.3, 0.7, mk.r);
	if (!ausschneiden && !coupe && lok.y<gurt) {
		float falz = smoothstep(0.06,0.25,mk.r)*(1.0-mk.b)*ws/wsum;
		lack = max(lack,falz);
	}
	// Helle Maskenreste direkt oberhalb der gezeichneten Griffmulden
	// sollen keinen zweiten Metallgriff auf der Tuer vortaeuschen.
	if (!ausschneiden && u>0.23 && u<0.78 && lok.y<gurt && !coupe) {
		float tuere = smoothstep(0.23,0.30,u)*(1.0-smoothstep(0.72,0.78,u));
		lack = max(lack,tuere*ws/wsum*(1.0-mk.b));
	}
	glas_m = smoothstep(0.3, 0.7, mk.g);
	if (bus && !glashaus) {
		// Schuerze aus schwarzem Kunststoff; der helle Fotogrund darunter ist kein Blech.
		float schuerze = (1.0 - smoothstep(0.17, 0.18, u)) * (1.0 - smoothstep(0.60, 0.64, lok.y))
				* smoothstep(0.1, 0.4, mk.r) * (1.0 - smoothstep(0.1, 0.3, mk.b));
		lack *= 1.0 - schuerze;
		tc = mix(tc, vec3(0.06), schuerze);
		// Dachhaube: die Draufsicht zeigt dort noch den Scheibenrahmen.
		float haube = wo / wsum * smoothstep(0.20, 0.22, u) * (1.0 - smoothstep(0.42, 0.48, u));
		lack = max(lack, haube);
		lum = mix(lum, 0.52, haube);
		fuge *= 1.0 - haube;
		stoerung *= 1.0 - haube;
	}
	// Unterhalb der Heckscheibe zeigen die Fotos noch Glasreste: dort ist Blech.
	// Vorn dasselbe am Windlauf, dazu die fotografierten Spiegel (die echten sind aus Blech).
	if (eigene_scheiben && !glashaus && !ausschneiden) {
		float rest = smoothstep(gurt - 0.10, gurt - 0.04, lok.y) * smoothstep(0.62, 0.68, u);
		rest = max(rest, smoothstep(0.02, 0.12, textureLod(maske_oben, vec2(u, lok.z / oben_breite + 0.5), 4.5).g)
				* wo / wsum * smoothstep(0.14, 0.18, u));
		// Windlauf: was zwischen Haube und Scheibe noch dunkel gezeichnet ist.
		rest = max(rest, wo / wsum * smoothstep(fenster.x - 0.15, fenster.x - 0.12, u) * (1.0 - smoothstep(0.5, 0.55, u))
				* (rennwagen ? 0.0 : 1.0) * (bus ? 0.0 : 1.0));
		rest = max(rest, smoothstep(0.3, 0.6, ws / wsum) * smoothstep(bus ? 0.17 : 0.22, bus ? 0.18 : 0.25, u) * (1.0 - smoothstep(0.42, 0.46, u))
				* smoothstep(gurt - (bus ? 0.12 : 0.20), gurt - (bus ? 0.08 : 0.15), lok.y));
		rest = max(rest * (1.0 - smoothstep(0.1, 0.4, mk.b)), glas_m);
		lack = max(lack, rest);
		tc = mix(tc, vec3(0.52), rest);
		lum = mix(lum, 0.52, rest);
		saett *= 1.0 - rest;
		fuge *= 1.0 - rest;
		glas_m *= 1.0 - rest;
		stoerung *= 1.0 - rest;
	}
	float lampe = smoothstep(0.3, 0.7, mk.b);
	if (rennwagen && u < 0.3) {
		lampe *= smoothstep(linse.y - 0.13, linse.y - 0.10, lok.y);   // Zierblenden, keine Nebellampen
	}
	chrom = (1.0 - lack) * (1.0 - glas_m) * (1.0 - lampe)
			* smoothstep(0.78, 0.9, ausschneiden ? lum : dot(tc, vec3(0.333))) * (1.0 - smoothstep(0.03, 0.08, saett));
	// Lampen: rot (Rueck- und Bremslicht), orange (Blinker), sonst weiss (Scheinwerfer und
	// Tagfahrlicht, nur vorn).
	float rot = lampe * smoothstep(0.08, 0.25, tc.r - max(tc.g, tc.b));
	// Vorn gibt es keine roten Lampen: das sind Blinker und Tagfahrlicht.
	float bug_rot = rot * (1.0 - smoothstep(0.30, 0.40, u));
	rot -= bug_rot;
	tc = mix(tc, vec3(tc.r, tc.r * 0.52, tc.r * 0.12), bug_rot);
	float orange = lampe * (1.0 - rot) * smoothstep(0.15, 0.3, tc.r - tc.b)
			* step(0.35 * tc.r, tc.g) * step(tc.g, 0.85 * tc.r);
	float vorn = (wf + ws * step(u, 0.22)) / wsum;
	float weiss = lampe * (1.0 - rot) * (1.0 - orange) * clamp(vorn * 1.5, 0.0, 1.0);
	// Grill, Einlaesse und Kunststoff: matt, sonst spiegeln die Oeffnungen den Himmel.
	matt = (1.0 - lack) * (1.0 - glas_m) * (1.0 - lampe) * (1.0 - smoothstep(0.35, 0.6, dot(tc, vec3(0.333))));
	// Linse, Reflektorringe und Lichtleiter innerhalb der Lampenmaske.
	// Der Blick faellt 5 cm hinter das Deckglas: beim Vorbeigehen wandert das Innere mit.
	vec2 hinein = vec2(v.z * sign(lok.z), v.y) / max(abs(v.x), 0.35) * 0.05;
	vec2 d = vec2(abs(lok.z),lok.y)-linse - hinein;
	float versatz = sign(d.x)*optik.y*0.5;
	float radius = length(d-vec2(versatz,versatz*optik.z))/optik.x;
	float kern = 1.0-smoothstep(0.33,0.76,radius);
	float ring = 1.0-smoothstep(0.05,0.21,abs(radius-1.0));
	float stab = 1.0-smoothstep(0.003,0.011,abs(d.y-optik.x*0.78-optik.z*d.x));
	float lichtband = max(0.67*ring,stab);
	float takt = step(0.5, fract(TIME * 1.5));
	float seite_an = blinker > 1.5 ? 1.0 : step(0.5, blinker * sign(lok.z));
	leucht = vec3(1.0, 0.04, 0.02) * rot * (0.35 + 3.0 * bremse)
			+ vec3(1.0, 0.45, 0.05) * orange * seite_an * takt * 3.0 * step(0.5, abs(blinker))
			+ vec3(0.91,0.96,1.0)*weiss*(0.009+0.085*lichtband+licht*(0.08+3.3*kern+1.05*lichtband));
	// Verchromte Schale um die Linse: oben spiegelt sie den Boden, unten den Himmel.
	vec2 rd = (d-vec2(versatz,versatz*optik.z))/optik.x;
	float schale = 1.0-smoothstep(0.95,1.08,radius);
	float spiegel = mix(0.07,0.80,smoothstep(0.35,-0.75,rd.y)) * (0.8+0.2*cos(atan(rd.y,rd.x)*24.0));
	float auge = 1.0-smoothstep(0.50,0.58,radius);
	vec3 linsenbild = vec3(0.035,0.05,0.07) + vec3(0.75)*(1.0-smoothstep(0.05,0.16,length(rd-vec2(-0.16,0.2))));
	vec3 lampenbild = mix(tc*0.72,vec3(spiegel)*vec3(0.94,0.97,1.0),schale*0.85);
	lampenbild = mix(lampenbild,linsenbild,auge);
	lampenbild += vec3(0.30)*stab*(1.0-schale) + vec3(0.22)*ring;
	tc = mix(tc,lampenbild,weiss);
	stoerung *= 1.0-0.83*weiss;
	// Die Vorlagen enthalten bereits Studiolicht. Helle Stellen komprimieren,
	// dabei dunkle Fugen und den Farbton der einzelnen Wagen erhalten.
	vec3 lackton = lack_farbe * clamp(lum / 0.62, 0.0, 1.3);
	if (!ausschneiden) {
		vec3 pigment = lack_farbe * (0.46 + 0.39 * lack_farbe);
		float flanke = 1.0 - smoothstep(0.19, 0.63, lok.y);
		lackton = pigment * (1.52 * lum / (0.51 + lum));
		lackton = mix(lackton,vec3(0.107,0.091,0.078),0.13*flanke);
		lackton *= 1.0 - 0.30 * flanke;
		lackton *= 1.0 - 0.6 * fuge;
	}
	vec3 lackbild = mix(tc,lackton,lack);
	// Modellabhaengiger Fensterausschnitt. Schulter und Dachkante nutzen
	// dieselbe Linie fuer Lack, Dichtung und Durchsicht.
	if (!ausschneiden && (glashaus || !bus) && (glashaus || abs(lok.z)>0.24*oben_breite)) {
		float y = lok.y/seite_hoehe;
		float unten = (gurt+0.008)/seite_hoehe;
		float links = fenster.x+0.011;
		float rechts = fenster.w-0.01;
		float seite = smoothstep(links-0.094,links,u)*(1.0-smoothstep(rechts,rechts+0.06,u));
		if (bus) { seite *= 1.0-smoothstep(0.88,0.955,u); }
		float aussen = seite*smoothstep(0.24,0.36,abs(lok.z)/oben_breite);
		float dach = (bus ? 0.80 : 0.911)-0.52*(u-0.61)*(u-0.61);
		float vorne = (u-links)/max(0.045,fenster.y-links);
		float hinten = (rechts-u)/(coupe ? 0.151 : (bus ? 0.025 : 0.088));
		float oben = min(dach,unten+(dach-unten)*min(vorne,hinten));
		float feld = smoothstep(unten,unten+0.014,y)*(1.0-smoothstep(oben-0.012,oben,y));
		float steg = bus ? 0.338 : (coupe ? 0.62 : 0.55);
		float saeule = 1.0-smoothstep(0.009,0.016,abs(u-steg));
		if (!coupe) {
			saeule = max(saeule,1.0-smoothstep(0.006,0.012,abs(u-0.735+0.086*(y-unten))));
		}
		float rahmen = smoothstep(unten-0.014,unten,y)*(1.0-smoothstep(oben,oben+0.015,y));
		float deckung = glashaus ? 1.0 : aussen*smoothstep(unten-0.095,unten-0.046,y);
		vec3 blech = lack_farbe*(0.46+0.39*lack_farbe)*(0.73+0.15*smoothstep(unten-0.09,unten,y));
		if (glashaus) {
			blech = lack_farbe*(0.46+0.39*lack_farbe)*0.767;
			leucht *= 0.0;
			matt = 0.0;
			if (bus && haus.y < 0.5) {
				vec2 bf = busfenster(vec2(u * laenge, lok.y));
				feld = bf.x;
				rahmen = bf.y;
				saeule = 0.0;
			}
			if (haus.y > 0.5) {
				// Front- oder Heckscheibe: gerundetes Rechteck in Metern, schwarze Dichtung.
				bool bug = haus.w < 0.5*(scheibenweg.y+scheibenweg.z);
				vec2 grenze = bug ? scheibenweg.xy : scheibenweg.zw;
				vec2 p = vec2(haus.x*haus.z, haus.w-0.5*(grenze.x+grenze.y));
				vec2 halb = vec2(haus.z-0.030, 0.5*(grenze.y-grenze.x)-0.012);
				vec2 q = abs(p)-halb+0.085;
				float sd = length(max(q,0.0))+min(max(q.x,q.y),0.0)-0.085;
				rahmen = 1.0-smoothstep(-0.004,0.002,sd);
				feld = 1.0-smoothstep(-0.040,-0.034,sd);
				saeule = 0.0;
				if (bus && !bug) {
					// Zwei Fluegeltueren: Steg in Wagenfarbe dazwischen.
					float steg_b = 1.0-smoothstep(0.045,0.050,abs(lok.z));
					rahmen *= 1.0-steg_b;
					feld *= 1.0-smoothstep(0.075,0.080,-abs(lok.z)+0.155);
				}
			}
		}
		glas_m = mix(glas_m,feld*(1.0-saeule),deckung);
		chrom *= 1.0-deckung;
		stoerung *= 1.0-deckung;
		lackbild = mix(lackbild,mix(blech,vec3(0.014,0.018,0.021),rahmen),deckung);
	}
	return lackbild;
}

// Gespiegelte Umgebung fuer Klarlack, Chrom und Glas (der Compatibility-Renderer hat keine
// Bildschirmspiegelung): Himmel wie in welt.gd, am Horizont eine dunkle Kante aus Haeusern
// und Baeumen, darunter Asphalt. r ist die Spiegelrichtung in Weltkoordinaten.
uniform float spiegelung : hint_range(0.0, 2.0) = 1.0;
uniform vec3 felge_farbe = vec3(0.62);
uniform vec3 sattel_farbe = vec3(0.25);
uniform vec3 innen_farbe = vec3(0.06, 0.06, 0.065);   // Sitze, Verkleidung

vec3 umwelt(vec3 r) {
	float h = r.y;
	vec3 oben = vec3(0.30, 0.50, 0.82);
	vec3 horizont = vec3(0.86, 0.90, 0.95);
	vec3 himmel = mix(horizont, oben, pow(clamp(h, 0.0, 1.0), 0.45));
	// Sonne am Tagesstand (welt.gd: 38 Grad hoch): scharfer Kern, weicher Hof.
	float sonne = max(dot(r, vec3(0.506, 0.616, -0.604)), 0.0);
	himmel += vec3(1.0, 0.95, 0.85) * (pow(sonne, 900.0) * 5.0 + pow(sonne, 14.0) * 0.22);
	float az = atan(r.z, r.x);
	float kante = 0.05 + 0.09 * abs(sin(az * 3.0) * sin(az * 7.3 + 1.0))
			+ 0.05 * step(0.6, fract(sin(floor(az * 14.0) * 43.7) * 917.3));
	vec3 haeuser = mix(vec3(0.07, 0.07, 0.07), vec3(0.24, 0.21, 0.18),
			0.5 + 0.5 * sin(az * 37.0));
	vec3 boden = mix(vec3(0.05, 0.05, 0.055), vec3(0.17, 0.16, 0.15), exp(min(h,0.0) * 9.0));
	// Weiche Uebergaenge: harte Kanten werden auf leicht gewellten Flaechen zu Zickzack.
	vec3 oben_teil = mix(haeuser, himmel, smoothstep(kante - 0.03, kante + 0.05, h));
	// Nachts bleibt vom Himmel nur ein Rest, sonst leuchtete der Lack von selbst.
	return mix(boden, oben_teil, smoothstep(-0.04, 0.03, h)) * mix(1.0, 0.17, nacht);
}

