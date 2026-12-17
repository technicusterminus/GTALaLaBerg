// Himmel mit Wolken. Ein glatter Verlauf sieht nach Computerspiel von 2005 aus;
// auf jedem Foto vom Hauptplatz stehen Schoenwetterwolken ueber den Daechern.
// Kraeftiges Blau im Zenit, heller am Horizont, Sonne mit Hof, Haufenwolken mit
// heller Oberseite und grauerer Unterseite, die langsam ziehen.
shader_type sky;
render_mode use_half_res_pass;

uniform vec3 zenit : source_color = vec3(0.12, 0.33, 0.78);
uniform vec3 horizont : source_color = vec3(0.60, 0.75, 0.93);
uniform vec3 boden : source_color = vec3(0.32, 0.30, 0.27);
uniform float wolken_menge : hint_range(0.0, 1.0) = 0.45;
// Helligkeit der Wolken (scripts/wetter.gd): 1 am Tag, dunkel bei Regen und in der Nacht.
uniform float wolkenzeit = 0.0;
uniform float wolken_licht = 1.0;

// Fünf vorberechnete Rauschebenen. Bewegung, Wolkenhöhe, Lichtkante
// und Schlechtwetterfront werden weiterhin für die aktuelle Blickrichtung bestimmt.
uniform sampler2D wolkenfeld : repeat_enable, filter_linear_mipmap;

float fbm(vec2 p) {
	return texture(wolkenfeld, p / 32.0).r;
}

vec3 wolkenhimmel(vec3 d) {
	float sonnig = smoothstep(0.3, 1.2, LIGHT0_ENERGY);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(horizont, zenit, pow(h, 0.45));
	if (d.y < 0.0) {
		c = mix(horizont * 0.9, boden, clamp(-d.y * 5.0, 0.0, 1.0));
	}
	// Wolken auf einer gedachten Ebene ueber der Stadt; zum Horizont hin
	// gedraengt und blasser, wie in echt.
	if (d.y > 0.0) {
		// Hochliegende Schleier und niedrigere Haufenwolken ziehen verschieden schnell.
		vec2 ebene = d.xz / (0.10 + d.y);
		vec2 uv = ebene*1.42 + wolkenzeit*vec2(0.005,0.0021);
		float schleier = fbm(ebene*vec2(0.61,2.62)+wolkenzeit*vec2(0.0011,0.0018)+17.3);
		float hoch = smoothstep(0.49,0.73,schleier)*smoothstep(0.04,0.35,h);
		c = mix(c,vec3(0.78,0.84,0.96)*wolken_licht,hoch*0.22);
		float relief = fbm(uv);
		float dichte = smoothstep(0.62 - wolken_menge*0.24,0.71,relief);
		float sonnenrand = clamp(0.55+5.6*(relief-fbm(uv+LIGHT0_DIRECTION.xz*0.16)),0.0,1.0);
		float kern = smoothstep(0.52,0.76,relief);
		vec3 schatten = mix(vec3(0.72,0.78,0.86),vec3(0.36,0.43,0.54),kern);
		vec3 wolke = mix(schatten,vec3(1.20,1.16,1.08),sonnenrand)*wolken_licht;
		float abend = (1.0-smoothstep(0.03,0.34,LIGHT0_DIRECTION.y))*sonnig;
		wolke *= mix(vec3(1.0),vec3(1.17,0.78,0.65),abend*0.66);
		dichte = max(dichte,smoothstep(0.80,1.0,wolken_menge)*(0.77+0.23*relief));
		c = mix(c,wolke,dichte*smoothstep(0.01,0.18,h));
	}
	return c;
}

void sky() {
	if (AT_HALF_RES_PASS) {
		COLOR = wolkenhimmel(EYEDIR);
	} else {
		vec3 d = EYEDIR;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// Der Compatibility-Renderer kennt keinen Halbaufloesungs-Durchgang: HALF_RES_COLOR
		// bliebe weiss. Dort die Wolken direkt in voller Aufloesung rechnen.
		vec3 c = wolkenhimmel(d);
#else
		vec3 c = HALF_RES_COLOR.rgb;
#endif
		// Sonne: scharfe Scheibe und ein weicher Hof.
		float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
		vec3 sonne = LIGHT0_COLOR * LIGHT0_ENERGY;
		// Der Hof gehoert zur Sonne; der Mond (schwaches Licht) bleibt eine kleine Scheibe.
		float sonnig = smoothstep(0.3, 1.2, LIGHT0_ENERGY);
		// Die Sonne als grosse, ueberstrahlte Scheibe; der Mond klein (ein halbes Grad) und klar.
		c += sonne * (pow(s, mix(25000.0, 7000.0, sonnig)) * mix(9.0, 40.0, sonnig) + pow(s, 12.0) * 0.18 * sonnig);
		COLOR = c;
	}
}
