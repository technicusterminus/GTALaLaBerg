// Autolack, Raeder, Innenraum mit glatten Vertex-Normalen. Der Lack kommt aus vier
// Ansichten (Fototexturen von OpenRouter) mit Masken fuer Lack, Glas und Lampen, Relief aus
// einer Hoehenkarte und Spiegelungen einer Strassenumgebung. Scheiben: auto_glas.gdshader.
shader_type spatial;

#include "res://shader/auto_gemein.gdshaderinc"

void fragment() {
	vec3 grund = (lackiert && instanziert) ? instanzfarbe : farbe;
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 r_welt = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	vec3 bild = umwelt(r_welt);
	if (rad_teile) {
		// Rad, Bremse und Innenraum: das Teil steht in UV2.x.
		int teil = int(UV2.x + 0.5);
		vec3 c = vec3(0.03);
		float met = 0.3;
		float rau = 0.6;
		if (teil == 0) {
			c = vec3(0.028, 0.028, 0.03); met = 0.0; rau = 0.85;
			// Profil nur, solange die Rillen groesser als ein Bildpunkt sind.
			if (UV.y > 2.5) {
				float v = UV.y - 3.0;
				float fein = 1.0 - smoothstep(0.01, 0.05, fwidth(v));
				float rippe = 1.0 - smoothstep(0.012, 0.03, min(abs(v - 0.12), abs(v - 0.78)));
				// Erhabene Schrift in zwei Boegen, als Bloecke verschiedener Breite.
				float bogen = step(0.12, abs(fract(UV.x * 2.0) - 0.5));
				float zelle = UV.x * 92.0;
				float zeichen = step(0.22, fract(zelle)) * step(0.24, fract(sin(floor(zelle) * 12.99) * 437.5));
				float schrift = (1.0 - bogen) * zeichen * step(0.36, v) * step(v, 0.58);
				c *= 1.0 + fein * (0.55 * rippe + 0.9 * schrift);
				c += vec3(0.012, 0.010, 0.008) * smoothstep(0.6, 1.0, v);
			} else if (UV.y > 0.5) {
				float v = UV.y - 1.0;
				float fein = 1.0 - smoothstep(0.02, 0.06, fwidth(v));
				float nut = 1.0 - smoothstep(0.018, 0.034, abs(fract(v * 5.0) - 0.5) / 5.0);
				float quer_b = fwidth(UV.x * 64.0);
				float lamelle = (1.0 - smoothstep(0.05, 0.12, abs(fract(UV.x * 64.0 + abs(v - 0.5) * 5.0) - 0.5)))
						* (1.0 - smoothstep(0.2, 0.6, quer_b));
				c = mix(vec3(0.040, 0.038, 0.036), vec3(0.006), fein * max(nut, 0.8 * lamelle));
			}
		}
		else if (teil == 1) { c = felge_farbe * 0.72; met = 0.65; rau = 0.34; }
		else if (teil == 2) { c = vec3(0.076, 0.073, 0.068); met = 0.48; rau = 0.61; }
		else if (teil == 3) { c = sattel_farbe; met = 0.1; rau = 0.3; }
		else if (teil == 5) { c = innen_farbe; met = 0.0; rau = 0.8; }          // Sitze
		else if (teil == 6) { c = vec3(0.30, 0.29, 0.28); met = 0.0; rau = 0.95; } // Himmel
		else if (teil == 7) { c = vec3(0.035, 0.035, 0.04); met = 0.1; rau = 0.6; } // Armaturen
		else if (teil == 8) { c = innen_farbe * 0.8 + 0.03; met = 0.0; rau = 0.85; } // Verkleidung
		else if (teil == 9) { c = vec3(0.085, 0.12, 0.15); met = 0.94; rau = 0.095; }
		else if (teil == 10) { c = vec3(0.009,0.024,0.042); met = 0.0; rau = 0.27; }
		else if (teil == 14) {
			float naht = smoothstep(0.42,0.49,abs(fract((lok.x+lok.y)*12.0)-0.5));
			c = mix(innen_farbe,vec3(0.21,0.19,0.17),0.32)*(0.86-0.26*naht);
			met = 0.0;
			rau = 0.91;
		}
		else if (teil == 13) { c = vec3(0.22,0.23,0.24); met = 0.46; rau = 0.41; }
		if (teil == 17) { c = felge_farbe * 0.16; met = 0.4; rau = 0.42; }
		if (teil == 15) { c = vec3(0.024,0.022,0.021); met = 0.0; rau = 0.49; }
		if (teil == 5 || teil == 7 || teil == 14 || teil == 15) {
			vec2 uv = vec2(lok.x+lok.y,lok.z+lok.y*0.27);
			float korn = sin(uv.x*1530.0)*sin(uv.y*1630.0);
			float fein = 1.0-smoothstep(0.0007,0.0024,length(fwidth(uv)));
			c *= 1.0+0.058*korn*fein;
			rau += 0.018*korn*fein;
		}
		float f = mix(0.04 + 0.5 * pow(1.0 - nv, 5.0), 0.8, met);
		// Die Bremsscheibe liegt tief im Felgenbett, abgeschattet von den Speichen.
		if (teil == 2) {
			f *= 0.22;
		}
		ALBEDO = c * (1.0 - met * 0.6);
		METALLIC = met * 0.6;
		ROUGHNESS = rau;
		SPECULAR = 0.6;
		EMISSION = bild * f * spiegelung * mix(vec3(1.0), c, 0.5) * (1.0 - rau * 0.8);
		if (teil == 16) {
			EMISSION = vec3(0.045,0.35,0.57);
		} else if (teil == 11) {
			vec2 p = UV*2.0-1.0;
			float r = length(p);
			float winkel = atan(p.x,-p.y);
			float strich = smoothstep(0.63,0.91,cos(winkel*14.0))*step(0.69,r)*step(r,0.93)*step(abs(winkel),2.62);
			float nadel = (1.0-smoothstep(0.026,0.062,abs(p.x-0.69*p.y)))*step(p.y,0.05)*step(r,0.76);
			EMISSION = vec3(0.51,0.64,0.78)*(strich+0.36*step(abs(r-0.92),0.035))+vec3(1.0,0.12,0.018)*nadel;
		} else if (teil == 12) {
			vec2 p = UV-0.5;
			vec2 linie = abs(fract(vec2(p.x*5.0+p.y,p.y*3.5-p.x))-0.5);
			float gasse = 1.0-smoothstep(0.022,0.058,min(linie.x,linie.y));
			float route = 1.0-smoothstep(0.012,0.028,abs(p.x-0.18*sin(p.y*6.0)-0.09*p.y));
			EMISSION = vec3(0.013,0.037,0.065)+vec3(0.072,0.11,0.15)*gasse+vec3(0.035,0.42,0.69)*route;
			EMISSION += vec3(1.0,0.39,0.06)*(1.0-smoothstep(0.025,0.044,length(p*vec2(1.6,1.0))));
		}
	} else if (glas) {
		float f = 0.06 + 0.94 * pow(1.0 - nv, 4.0);
		ALBEDO = vec3(0.012, 0.018, 0.024) * (1.0 - f);
		ROUGHNESS = 0.16;
		SPECULAR = 0.46;
		EMISSION = bild * mix(0.10, 0.68, f) * spiegelung;
	} else {
		vec3 farbe_z = grund;
		float glas_m = 0.0;
		float chrom = metall;
		vec3 leucht = vec3(0.0);
		float matt = 0.0;
		if (lackiert && detail_an) {
			vec3 stoerung;
			farbe_z = zeichnung(grund, glas_m, chrom, leucht, stoerung, matt);
			if (ausschneiden && chrom > 0.5 && dot(farbe_z, vec3(0.333)) > 0.9) {
				discard;
			}
			// Zweiraeder: helles Grau ist dort meist Motor und Alu, kein Spiegelchrom.
			if (ausschneiden) {
				chrom *= 0.35;
			}
			NORMAL = normalize(NORMAL + (achse_x * stoerung.x + achse_y * stoerung.y
					+ achse_z * stoerung.z) * 0.74);
			nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			r_welt = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
			bild = umwelt(r_welt);
		}
		// Klarlack: etwas kraeftiger als physikalisch, damit die Spiegelung auch von schraeg
		// oben (Spielkamera) sichtbar ist. Gezeichnetes Glas ausserhalb der Scheiben: dunkel.
		float fresnel_lack = 0.045 + 0.955 * pow(1.0 - nv, 5.0);
		float f_glas = 0.06 + 0.94 * pow(1.0 - nv, 4.0);
		float f = mix(lackiert ? fresnel_lack : 0.04, f_glas, glas_m);
		f = mix(f, 0.85, chrom);
		ALBEDO = mix(farbe_z, farbe_z * 0.35, glas_m);
		ALBEDO = mix(ALBEDO, vec3(0.04), chrom) * (1.0 - f * 0.6);
		float dreck = lackiert && !ausschneiden ? strassenschmutz(grund) : 0.0;
		ROUGHNESS = mix(mix(lackiert ? rauheit * 0.62 : rauheit, 0.19, glas_m), 0.21, chrom);
		ROUGHNESS = mix(mix(ROUGHNESS, 0.66, matt), 0.9, dreck);
		f *= 1.0 - 0.75 * matt;
		ALBEDO = mix(ALBEDO, vec3(0.135, 0.108, 0.080), dreck * 0.65);
		f *= 1.0 - 0.8 * dreck;
		SPECULAR = lackiert ? 0.21 : 0.4;
		METALLIC = chrom * 0.6;
		EMISSION = leuchten + bild * f * spiegelung * (lackiert ? 0.65 : 0.4) + leucht;
	}
}
