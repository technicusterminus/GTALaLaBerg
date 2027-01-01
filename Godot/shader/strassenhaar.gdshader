shader_type spatial;
render_mode cull_disabled;
#include "res://shader/kopf.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 ton : source_color;
uniform float schnitt;
instance uniform float grau = 0.0;
uniform bool locken;
uniform bool pony;
uniform bool bob;
uniform bool schraeg;
uniform bool hut;
uniform bool lang;

void vertex() {
	// Bei abgeschalteter Kopfkorrektur sind alle drei Achsen null.
	// Die alte Rechnung ergab dann ort = 0 und keinen Versatz.
	if (dot(kopf_x.xyz, kopf_x.xyz) == 0.0) {
		ort = vec3(0.0);
	} else {
		mat3 basis = ausrichtung();
		ort = lokal(VERTEX,basis);
		float x = abs(ort.x);
		float krone = smoothstep(0.035,0.117,ort.y);
		float seite = smoothstep(0.038,0.079,x);
		float vorne = smoothstep(-0.027,0.025,ort.z);
		vec3 delta = vec3(0.0);
		if (!hut) {
			delta.x = krone*(profil.x*0.5+ort.x*profil.y*6.0);
			delta.y = krone*(profil.y+profil.x*ort.x*6.0);
			delta.z = krone*(ort.z+0.08)*0.02;
			if (pony) {
				// Die Stirnpartie in Richtung SchlÃƒÆ’Ã‚Â¤fe kÃƒÆ’Ã‚Â¤mmen.
				float straehne = vorne*(1.0-smoothstep(-0.026,0.074,ort.y));
				delta.z -= straehne*(schraeg ? 0.016 : 0.003);
				delta.y += straehne*(bob ? 0.032 : 0.024)*(1.0-seite*0.84);
				delta.x -= straehne*(bob ? 0.014 : 0.004)*(1.0-seite);
			}
			if (lang) {
				float spitzen = smoothstep(0.007,0.136,-ort.y);
				delta.y += spitzen*profil.z;
				delta.x += spitzen*(profil.x+sign(ort.x)*profil.y);
			}
		}
		VERTEX += basis*delta*(1.0-smoothstep(9.0,11.9,length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz)));
	}
}
void fragment() {
	vec4 haar = texture(atlas,UV);
	ALPHA = haar.a;
	ALPHA_SCISSOR_THRESHOLD = schnitt;
	float w = UV.x*850.0+sin(UV.y*7.0)*4.0;
	float locke = sin(w*0.123+1.5*sin(UV.y*18.0))+0.48*sin(w*0.31+UV.y*11.0);
	w += 3.2*locke;
	float strich = (0.088*sin(w)+0.065*sin(w*1.82+UV.y*9.0))*(1.0-smoothstep(0.4,2.8,fwidth(w)));
	float hell = dot(haar.rgb,vec3(0.25,0.65,0.1));
	vec3 pigment = mix(haar.rgb,vec3(hell),0.48)*ton;
	ALBEDO = (pigment+ton*0.009)*(1.0+strich);
	float nah = 1.0-smoothstep(5.0,11.0,length(VERTEX));
	if (nah>0.0 && !hut) {
		if (schraeg) {
			// Vereinzelte lÃƒÆ’Ã‚Â¤ngere Spitzen an der Kontur stehen lassen.
			float spitze = 0.00049*sin(ort.x*1093.0+ort.y*63.0)
				+0.00063*sin(ort.x*427.0-ort.y*91.0);
			float kamm = 0.025+profil.x+ort.x*(0.46+profil.w*0.24)+spitze;
			float schnittkante = smoothstep(-0.009,0.004,ort.z)*(1.0-smoothstep(kamm-0.012,kamm,ort.y));
			ALPHA *= 1.0-schnittkante*nah;
		}
		if (saum.x>0.0 && !pony) {
			vec2 rand = haaransatz(ort);
			float stirn = smoothstep(-0.054,-0.013,ort.z)*smoothstep(0.007,0.035,ort.y);
			float deckung = smoothstep(-0.006,0.007,rand.x+(lang ? 0.009 : 0.0));
			// Lange Seitenpartien vor den Schläfen durchgehend lassen.
			float kante = nah*stirn*(1.0-smoothstep(0.042,0.061,abs(ort.x)));
			float auslauf = mix(1.0,deckung,kante);
			ALPHA *= auslauf;
			// Bei seitlichem Blick auch die Spitzen der vorderen Haarlage aufhellen.
			ALBEDO += ton*0.022*kante*(1.0-deckung);
			ALBEDO *= 1.0+kante*(1.0-deckung)*(0.9+rand.y);
		}
	}
	if (locken) {
		float struktur = korn(floor(UV*360.0));
		ALBEDO = mix(ALBEDO,ton*0.024,0.91)*(1.0+nah*(struktur-0.5)*0.75);
		EMISSION = ton*0.006;
	}
	if (grau>0.0) {
		float schlaefe = smoothstep(0.038,0.069,abs(ort.x))*(1.0-smoothstep(0.016,0.09,ort.y));
		float faeden = smoothstep(-0.06,0.105,strich);
		ALBEDO = mix(ALBEDO,vec3(0.25+hell*0.6),grau*(0.29+0.39*schlaefe+0.32*faeden));
	}
	ALBEDO *= 1.0+nah*(0.12*locke+strich*0.45);
	ROUGHNESS = locken ? 0.88 : 0.63+strich*0.44+0.04*locke;
	SPECULAR = locken ? 0.035 : 0.205;
	RIM = 0.12;
	RIM_TINT = 0.8;
}
