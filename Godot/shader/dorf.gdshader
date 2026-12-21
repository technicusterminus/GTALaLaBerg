shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ziegel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D putz : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p;
varying vec3 n;

void vertex() {
	p = VERTEX;
	n = NORMAL;
}

// Fensterränder über die Breite eines Bildpunkts ausblenden. Bei flachem
// Blickwinkel gehen die Rahmen allmählich im mittleren Fassadenton auf.
float rechteck(vec2 ort, vec2 halb, vec2 pixel) {
	vec2 deckung = clamp((halb - ort) / pixel + 0.5, vec2(0.0), vec2(1.0));
	return deckung.x * deckung.y;
}

void fragment() {
	// UV.x ist pro LoD2-Gebäude konstant. Dach und Putz getrennt auswählen.
	float haus = UV.x;
	float ton = fract(haus * 13.17);
	float alter = fract(haus * 5.31);
	vec2 ort = p.xz + vec2(3400.0,5400.0);
	vec2 quer = normalize(n.zx * vec2(1.0,-1.0) + vec2(0.00001));
	vec2 q = vec2(dot(ort,quer), p.y - UV2.x);
	float rau = 0.86;
	vec3 c;
	if (UV.y > 0.5) {
		// Ziegelreihen liegen parallel zur Traufe, ihr Abstand gilt auf
		// der Dachfläche. Auch der gegenüberliegende Hang entwässert nach unten.
		vec2 gefaelle = vec2(-quer.y,quer.x) * sign(n.y);
		vec2 dach = vec2(q.x, dot(ort,gefaelle) / max(abs(n.y),0.38));
		vec3 deckung = texture(ziegel,dach / vec2(1.75,1.56) + haus).rgb;
		float fleck = texture(ziegel,ort * 0.017 + ton).g;
		float patina = smoothstep(0.10,0.28,fleck) * alter;
		if (abs(n.y) > 0.986) {
			c = mix(vec3(0.13,0.14,0.14),vec3(0.37,0.35,0.31),ton);
			c *= 0.85 + 0.42 * fleck;
		} else if (haus < 0.14) {
			// Anthrazitfarbene Stehfalzbleche auf einzelnen Nebengebäuden.
			float falz = dach.x / 0.53;
			float kante = abs(fract(falz) - 0.5);
			float breite = max(fwidth(falz),0.001);
			float steg = (1.0 - smoothstep(0.01,0.025 + breite,kante)) * (1.0 - smoothstep(0.09,0.5,breite));
			c = mix(vec3(0.067,0.076,0.083),vec3(0.18,0.19,0.19),ton) * (1.0 - 0.38 * steg);
			rau = 0.53;
		} else {
			vec3 brand = mix(vec3(0.17,0.039,0.022),vec3(0.48,0.129,0.043),haus);
			if (ton < 0.21) {
				brand = mix(vec3(0.09,0.041,0.03),vec3(0.21,0.093,0.061),haus);
			}
			c = brand * (0.32 + deckung * vec3(1.17,3.54,8.0));
			c *= 0.91 + 0.44 * fleck;
			c = mix(c,vec3(0.105,0.081,0.048),0.37 * patina);
			rau = 0.71 + 0.14 * patina;
		}
	} else {
		float kalk = texture(putz,q * 0.36).r;
		float spur = texture(putz,q * vec2(0.076,0.013) + haus).r;
		vec3 wand = mix(vec3(0.48,0.438,0.37),vec3(0.853,0.816,0.728),haus);
		if (ton < 0.2) {
			wand *= vec3(1.02,0.86,0.69);
		} else if (ton > 0.79) {
			wand *= vec3(0.82,0.88,0.94);
		}
		c = wand * clamp(1.0 + (kalk - 0.925) * 2.4 + (spur - 0.925) * 4.0,0.76,1.09);
		float sockel = 1.0 - smoothstep(0.32,0.43,q.y);
		c *= 1.0 - 0.47 * sockel - 0.18 * alter * (1.0 - smoothstep(0.1,1.22,q.y));

		vec2 raster = (q - vec2(haus,0.11)) / vec2(2.62 + ton * 0.79, 2.84 + 0.17 * alter);
		vec2 pixel = max(fwidth(raster),vec2(0.001));
		vec2 f = abs(fract(raster) - 0.5);
		vec2 halb = vec2(0.163 + 0.036 * haus,0.218);
		float detail = 1.0 - smoothstep(0.17,0.82,max(pixel.x,pixel.y));
		float nah = 1.0 - smoothstep(0.018,0.095,max(pixel.x,pixel.y));
		float glas = rechteck(f,halb,pixel);
		float laibung = rechteck(f,halb + 0.04,pixel);
		float rahmen = rechteck(f,halb + 0.022,pixel);
		float innen = fract(dot(floor(raster),vec2(0.381,0.745)) + ton);
		vec3 scheibe = mix(vec3(0.028,0.054,0.075),vec3(0.114,0.175,0.202),innen);
		scheibe *= 1.0 + (fract(raster.y) - 0.5) * 1.22;
		vec3 holz = ton < 0.29 ? vec3(0.18,0.09,0.049) : vec3(0.74,0.72,0.66);
		vec3 fenster = mix(c,vec3(0.128,0.101,0.077),laibung);
		fenster = mix(fenster,holz,rahmen * nah);
		float kreuz = 1.0 - smoothstep(0.005,0.017,min(f.x,abs(f.y - 0.104)));
		fenster = mix(fenster,scheibe,glas * (1.0 - nah * kreuz));
		float sichtbar = detail * smoothstep(0.54,0.75,q.y);
		c = mix(c,fenster,sichtbar);
		rau = mix(rau,0.29,sichtbar * glas);
	}
	ALBEDO = c;
	ROUGHNESS = rau;
}
