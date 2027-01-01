shader_type spatial;
render_mode cull_disabled;
uniform sampler2D flurstueck : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wiese : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D korn : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D schlaege : filter_linear, repeat_disable;
uniform sampler2D bodenlicht : filter_linear, repeat_disable;
uniform bool fern = false;
// Lage der Schlagkarte, zwei Meter je Bildpunkt. Vorgabe ist das Fuchstal.
uniform vec2 feld_ab = vec2(-5355.0,1780.0);
uniform vec2 feld_groesse = vec2(4000.0,7200.0);

#include "dorfboden.gdshaderinc"

varying vec3 p;
void vertex() { p = VERTEX; }

// Auf der Flurkarte liegen die Reihen in Längsrichtung der Grundstücke.
// Frequenzen jenseits der Pixelauflösung ausblenden, damit im Flug nichts flimmert.
float rille(float x, float breite) {
	return 1.0-smoothstep(breite,breite+0.12,abs(fract(x)-0.5));
}

vec3 saatfarbe(int art) {
	if (art==1) return vec3(0.135,0.253,0.062); // Weide
	if (art==2) return vec3(0.259,0.320,0.108); // Heumahd
	if (art==3) return vec3(0.071,0.180,0.030); // Mais
	if (art==4) return vec3(0.524,0.339,0.102); // Weizen
	if (art==5) return vec3(0.405,0.333,0.126); // Roggen
	if (art==6) return vec3(0.376,0.246,0.113); // Stoppel
	if (art==7) return vec3(0.178,0.098,0.054); // Winterfurche
	if (art==8) return vec3(0.452,0.322,0.024); // Sonnenblumen
	if (art==9) return vec3(0.146,0.203,0.050); // Beete
	return vec3(0.106,0.225,0.071);
}

void fragment() {
	vec2 v = p.xz;
	vec2 uv = (v-feld_ab)/feld_groesse;
	vec3 karte = texture(flurstueck,fern ? uv : UV).rgb;
	vec4 daten = texelFetch(schlaege,clamp(ivec2(uv*feld_groesse*0.5),ivec2(0),ivec2(feld_groesse*0.5)-1),0);
	float abstand = texture(schlaege,uv).a;
	float kontakt = texture(bodenlicht,uv).r;
	int art = int(round(daten.r*12.75));
	float winkel = daten.g*PI;
	vec2 achse = vec2(cos(winkel),sin(winkel));
	vec2 feld = vec2(dot(v,achse),dot(v,vec2(-achse.y,achse.x)));
	float pixel = max(length(dFdx(v)),length(dFdy(v)));
	float grob = texture(wiese,v*0.0039).g;
	float wolke = texture(korn,v.yx*0.0058).r;
	// Nur grob verschieben: Das volle Bild als Versatz zog die Wiese zu Schlieren.
	float fleck = texture(wiese,v*0.021+textureLod(wiese,v*0.0039,6.0).g*0.22).r;
	float fein = texture(wiese,v*0.37).g;
	float kies = texture(korn,v*0.62).r;
	float spur = feld.y+daten.b*249.0+0.5*sin(feld.x*0.013+24.0*daten.b);
	float breite = 14.0+floor(daten.b*4.0)*3.0;
	float wechsel = smoothstep(-0.25,0.25,sin(spur*6.283185/(breite*0.77)));
	float gesaet = texture(wiese,feld*vec2(0.0075,0.081)).g;
	float boden = clamp(0.70 + grob*0.82 + wolke*0.26 + fleck*0.84,0.65,1.35);
	float zeile = 1.0-smoothstep(0.12,0.82,pixel);
	float maschine = 1.0-smoothstep(0.65,4.7,pixel);
	float bahn = 1.0-smoothstep(3.0,11.0,pixel);
	float neutral = abs(karte.r-karte.g)+abs(karte.g-karte.b);
	vec3 c = karte * (boden*0.86+fein*0.46);
	// Die Graspiste, Asphalt, Wasser, Höfe und Wald sind keine Feldtypen.
	if (art>0 && neutral>0.042 && karte.g>karte.b*1.23 && karte.r>0.086) {
		vec3 frucht=saatfarbe(art);
		float reihe=art==9 ? 1.65 : (art==3 ? 0.79 : (art==7 ? 0.49 : 0.92));
		float rillen=rille(spur/reihe,art==9 ? 0.21 : 0.063);
		float schlag=fract(spur/breite)-0.5;
		float paar=abs(abs(schlag)*breite-0.96);
		float reifen=1.0-smoothstep(0.13,0.46+pixel*0.32,paar);
		float streifen=(wechsel-0.5)*bahn;
		float rand=smoothstep(0.50,0.98,abstand);
		float hell=(0.84+0.19*daten.b+0.28*gesaet)*boden;
		hell += (fein-0.12)*0.46;
		if (art==1 || art==10) {
			hell+=streifen*0.047+fleck*0.50;
		} else if (art==2 || art==6) {
			hell+=streifen*0.22+0.18*maschine*rille(spur/7.6,0.027);
			hell-=reifen*maschine*0.11;
		} else {
			hell+=streifen*0.092;
			hell-=rillen*zeile*(art==9 ? 0.52 : 0.20);
			hell-=(art==7 ? 0.08 : 0.26)*reifen*maschine*rand;
			hell+=0.055*bahn*sin(spur*2.7)*maschine;
		}
		vec3 rain=mix(vec3(0.094,0.141,0.044),frucht,0.37);
		float flur = smoothstep(0.39,0.81,abstand);
		c=mix(c*0.78,mix(rain,frucht*hell,0.58+0.42*rand),flur);
	} else if (distance(karte,vec3(0.366,0.352,0.178))<0.042) {
		c=mix(vec3(0.121,0.208,0.064),vec3(0.23,0.262,0.125),smoothstep(0.12,0.32,grob))*boden;
	} else if (neutral<0.043) {
		c=karte*(0.62+0.53*kies);
	} else if (karte.r<0.08 && karte.g>karte.b) {
		c=karte*clamp(0.48+grob+2.2*fleck,0.48,1.17);
	} else if (karte.b>karte.r && karte.b>karte.g) {
		c=vec3(0.052,0.151,0.136)*(0.78+0.49*kies);
	} else if (karte.g>karte.r*1.1 && karte.g>karte.b*2.0) {
		// Grasrain ohne Schlag, gleicher Ton wie am äußersten Feldrand.
		c*=0.78;
	}
	ALBEDO=c*(1.0-0.60*kontakt);
	ROUGHNESS=0.93-0.18*(1.0-smoothstep(0.02,0.045,neutral));
	if (karte.b>karte.r*1.5 && karte.b>karte.g) ROUGHNESS=0.16;
	if (dorf) {
		float rau;
		vec2 kipp;
		bool wald = karte.r<0.08 && karte.g>karte.b && neutral>0.03;
		vec4 d = dorfboden(v,p,CAMERA_POSITION_WORLD,c,art>0 && neutral>0.042 && karte.g>karte.b*1.23,wald,rau,kipp);
		ALBEDO = mix(ALBEDO,d.rgb*(1.0-0.60*kontakt),d.a);
		ROUGHNESS = mix(ROUGHNESS,rau,d.a);
		NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(kipp.x,0.0,kipp.y,0.0)).xyz);
	}
}
