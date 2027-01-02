shader_type spatial;
render_mode cull_back;
// Häuser von Unterdießen in einem Guss: COLOR.rgb Farbe, COLOR.a Oberflächenart.
// UV in Metern auf der Fläche, UV2 je nach Art (Hauszahl, Fenstermaß).
uniform sampler2DArray dachfoto : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray dachrelief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D putz : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float nacht;
global uniform float naesse;
varying flat int art;
varying vec3 ort;
varying vec3 flaeche;

void vertex() {
	art = int(COLOR.a*255.0+0.5)/8;
	ort = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	flaeche = NORMAL;
}

float h1(float i) { return fract(sin(mod(i,917.0)*12.9898+4.1)*4375.59); }
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx)*0.1031); q += dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float wert(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);
}
// Weiche Kante: 1 innerhalb von halb, 0 außerhalb, mit der Breite eines Bildpunkts.
float kante(float d, float halb, float px) { return clamp((halb-d)/px+0.5,0.0,1.0); }

// Bretter: x quer, y längs. Gibt Helligkeit und Fuge.
vec2 bretter(vec2 m, float breit, float zahl) {
	float u = m.x/breit;
	float px = max(fwidth(u),0.004);
	float nr = floor(u)+floor(zahl*97.0);
	float f = fract(u);
	float fuge = kante(min(f,1.0-f),0.055,px)*(1.0-smoothstep(0.35,1.0,px));
	float weg = smoothstep(0.3,1.0,px);
	float ton = mix(h1(nr),0.5,weg);
	float maser = wert(vec2(m.x*64.0+h1(nr)*50.0,m.y*2.6+h1(nr+3.0)*40.0))*0.6+wert(vec2(m.x*170.0,m.y*7.0))*0.4;
	float nah = 1.0-smoothstep(0.004,0.03,fwidth(m.x));
	float ast = smoothstep(0.93,0.99,wert(vec2(m.x*11.0+nr*7.3,m.y*3.1)))*nah;
	return vec2(0.74+0.42*ton+(maser-0.5)*0.42*nah-ast*0.34,fuge);
}

void fragment() {
	vec3 c = pow(COLOR.rgb,vec3(2.2));
	vec2 m = UV;
	float rau = 0.88;
	float metall = 0.0;
	float spiegel = 0.35;
	vec3 glut = vec3(0.0);
	vec3 norm = NORMAL;
	float weit = -VERTEX.z;
	float alter = fract(UV2.x*13.7);
	if (art==0 || art==14 || art==15) {
		// Kalkputz: Korn, Wolken, Regenfahnen unter den Traufen, Spritzwasser am Sockel.
		vec2 w = vec2(m.x,ort.y);
		float korn = texture(putz,w*0.62).r-0.925;
		float fein = wert(w*46.0)-0.5;
		float wolke = wert(w*0.55+UV2.x*31.0)*0.6+wert(w*1.9+7.0)*0.4;
		float fahne = wert(vec2(w.x*3.1+UV2.x*9.0,w.y*0.22));
		float nah = 1.0-smoothstep(6.0,26.0,weit);
		c *= 1.0+korn*2.2+fein*0.07*nah+(wolke-0.5)*0.11;
		c *= 1.0-0.13*smoothstep(0.58,0.9,fahne)*(0.3+0.7*alter);
		float spritz = (1.0-smoothstep(0.1,0.85+0.5*wolke,m.y));
		c *= mix(vec3(1.0),vec3(0.80,0.765,0.70),spritz*(0.35+0.5*alter));
		if (art==0 && UV2.x>0.0) {
			// Abgesetzter Sockel
			float px = max(fwidth(m.y),0.002);
			float sockel = kante(m.y,0.34+0.12*fract(UV2.x*5.3),px);
			vec3 stein = mix(vec3(0.30,0.29,0.27),vec3(0.44,0.41,0.35),fract(UV2.x*7.9));
			c = mix(c,stein*(0.9+0.2*wolke),sockel*0.86);
		}
		if (art==14) {
			// Kleine Fassadenschindeln, versetzt
			vec2 s = m/vec2(0.21,0.17);
			s.x += 0.5*mod(floor(s.y),2.0);
			vec2 px = max(fwidth(s),vec2(0.004));
			vec2 f = fract(s);
			float fuge = max(kante(min(f.x,1.0-f.x),0.03,px.x),kante(f.y,0.09,px.y))*(1.0-smoothstep(0.3,0.9,max(px.x,px.y)));
			c *= (0.93+0.12*h2(floor(s)))*(1.0-0.30*fuge);
		}
		rau = 0.93;
	} else if (art==1 || art==9) {
		vec2 b = bretter(m,art==1 ? 0.155+0.05*fract(UV2.x*3.7) : 0.125,UV2.x);
		float wetter = wert(vec2(m.x*0.9,ort.y*0.5)+UV2.x*17.0);
		// Sonnenseiten dunkeln nach, Regenseiten vergrauen.
		vec3 grau = vec3(dot(c,vec3(0.4,0.4,0.2)))*1.25+0.02;
		c = mix(c,grau,0.42*alter*smoothstep(0.35,0.8,wetter));
		c *= b.x*(1.0-0.52*b.y);
		c *= 0.86+0.22*wetter;
		rau = 0.82;
	} else if (art==2) {
		vec2 uv = vec2(m.x,m.y)/vec2(2.86,2.05)+vec2(UV2.x*3.1,UV2.x*7.7);
		vec3 foto = texture(dachfoto,vec3(uv,0.0)).rgb/0.205;
		vec2 neigung = texture(dachrelief,vec3(uv,0.0)).rg*2.0-1.0;
		float fern = smoothstep(35.0,120.0,weit);
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec2 ux = dFdx(m), uy = dFdy(m);
		float det = ux.x*uy.y-ux.y*uy.x;
		if (abs(det)>1e-12) {
			vec3 tu = normalize((dx*uy.y-dy*ux.y)/det);
			vec3 tv = normalize((dy*ux.x-dx*uy.x)/det);
			norm = normalize(norm+(tu*neigung.x-tv*neigung.y)*0.85*(1.0-fern));
		}
		float zug = wert(vec2(m.x*0.24,m.y*0.19)+UV2.x*40.0)*0.6+wert(vec2(m.x*1.3,m.y*0.5))*0.4;
		c *= mix(vec3(dot(foto,vec3(0.333))),foto,0.5)*mix(1.0,0.70+0.56*zug,0.4+0.6*alter);
		c = mix(c,vec3(0.062,0.064,0.032),smoothstep(0.60,0.88,zug)*alter*0.5);
		rau = 0.80;
	} else if (art==3 || art==16) {
		// Fenster: Rahmen, Flügel, Sprossen, dahinter Vorhang und dunkler Raum mit Tiefe.
		float sprossen = step(99.0,UV2.x);
		float b = UV2.x-100.0*sprossen;
		float zahl = floor(UV2.y/100.0);
		float h = UV2.y-100.0*zahl;
		vec2 px = max(fwidth(m),vec2(0.0008));
		vec2 rand = min(m,vec2(b,h)-m);
		float r = min(rand.x,rand.y);
		float pr = max(px.x,px.y);
		float fluegel = (art==3 || b>1.3) ? kante(abs(m.x-b*0.5),0.052,px.x) : 0.0;
		if (b>2.4) { fluegel = max(fluegel,max(kante(abs(m.x-b*0.25),0.045,px.x),kante(abs(m.x-b*0.75),0.045,px.x))); }
		float steg = 0.0;
		if (sprossen>0.5) {
			steg = max(kante(abs(m.y-h*0.37),0.016,px.y),kante(abs(m.y-h*0.68),0.016,px.y));
		}
		float rahmen = max(max(1.0-kante(-r,-0.105,pr),fluegel),steg);
		float falz = kante(abs(r-0.066),0.007,pr)*(1.0-smoothstep(0.006,0.03,pr));
		vec3 blick = normalize((INV_VIEW_MATRIX*vec4(-VIEW,0.0)).xyz);
		vec3 u3 = normalize(cross(vec3(0,1,0),flaeche));
		float vor = max(-dot(blick,flaeche),0.12);
		vec2 schub = vec2(dot(blick,u3),blick.y)/vor;
		vec2 hinten = m+schub*0.13;
		vec2 raum = m+schub*1.6;
		float stoff = h1(zahl*7.0+floor(UV2.x*31.0)+floor(ort.x*0.3)+floor(ort.z*0.3));
		vec3 tief = mix(vec3(0.018,0.020,0.022),vec3(0.085,0.072,0.056),wert(raum*0.9+stoff*20.0));
		float falten = 0.5+0.5*sin(hinten.x*58.0+sin(hinten.x*13.0)*2.0);
		float seite = min(hinten.x,b-hinten.x);
		float vorhang = stoff<0.62 ? smoothstep(0.02,-0.02,seite-b*(0.17+0.10*fract(stoff*9.0))) : 0.0;
		if (stoff>0.80) { vorhang = smoothstep(0.02,-0.02,hinten.y-h*0.52); }
		vec3 tuch = mix(vec3(0.60,0.58,0.53),vec3(0.72,0.66,0.52),fract(stoff*17.0))*(0.62+0.38*falten);
		vec3 glas = mix(tief,tuch*0.62,vorhang*0.86);
		// Schatten der Laibung oben und an einer Seite
		glas *= 0.45+0.55*smoothstep(0.10,0.30,h-m.y);
		float an = step(0.46,fract(stoff*23.0+zahl*0.37))*nacht;
		glut = (vec3(1.0,0.66,0.32)*(0.28+0.5*vorhang)+tief)*an*1.5*(1.0-rahmen);
		vec3 holz = c*(0.94+0.10*wert(m*vec2(40.0,6.0)))*(1.0-0.45*falz);
		c = mix(glas,holz,rahmen);
		rau = mix(0.07,0.55,rahmen);
		spiegel = mix(0.75,0.4,rahmen);
	} else if (art==4) {
		float maser = wert(vec2(m.x*60.0,m.y*3.0))*0.6+wert(vec2(m.x*150.0,m.y*8.0))*0.4;
		c *= 0.80+0.40*mix(0.5,maser,1.0-smoothstep(8.0,30.0,weit));
		rau = 0.78;
	} else if (art==5) {
		c *= 0.92+0.16*wert(ort.xz*3.0+ort.y*5.0);
		rau = 0.44;
		metall = 0.25;
	} else if (art==6) {
		// Klappladen mit Lamellen
		float hh = max(UV2.y,0.6), bb = max(UV2.x,0.3);
		vec2 q = m+vec2(bb,hh)*0.5;
		vec2 px = max(fwidth(q),vec2(0.0008));
		vec2 rand = min(q,vec2(bb,hh)-q);
		float feld = kante(-min(rand.x,min(rand.y,abs(q.y-hh*0.5))),-0.055,max(px.x,px.y));
		float l = q.y/0.052;
		float pl = fwidth(l);
		float welle = mix(0.66,0.34+0.66*fract(l),1.0-smoothstep(0.3,0.9,pl));
		c *= mix(1.0,welle,feld);
		rau = 0.62;
	} else if (art==7) {
		float glatt = step(99.0,UV2.y);
		float h = UV2.y-100.0*glatt, b = UV2.x;
		vec2 px = max(fwidth(m),vec2(0.0008));
		float pr = max(px.x,px.y);
		vec2 rand = min(m,vec2(b,h)-m);
		if (glatt>0.5) {
			// Haustür: Rahmen, Füllungen, Lichtausschnitt, Drücker
			float f = min(min(rand.x,rand.y)-0.16,abs(m.y-h*0.44)-0.07);
			float feld = clamp(f/pr+0.5,0.0,1.0);
			float leiste = kante(abs(f),0.014,pr);
			c *= (0.86+0.24*wert(vec2(m.x*50.0,m.y*4.0)))*mix(1.0,0.86,feld)*(1.0-0.4*leiste);
			float licht = feld*step(h*0.5,m.y);
			vec3 scheibe = vec3(0.05,0.065,0.07)*(0.7+0.9*wert(m*vec2(18.0,7.0)));
			c = mix(c,scheibe,licht);
			glut = vec3(1.0,0.66,0.34)*licht*nacht*0.7;
			float griff = kante(length((m-vec2(b-0.11,1.02))*vec2(1.0,0.42)),0.03,pr);
			c = mix(c,vec3(0.45),griff);
			rau = mix(0.55,0.14,licht);
			float aussen = kante(min(rand.x,h-m.y),0.07,pr);
			c *= 1.0-0.25*aussen;
		} else {
			// Brettertor, zweiflüglig, mit Querriegeln und Bändern
			vec2 br = bretter(m,0.19,b);
			c *= br.x*(1.0-0.6*br.y);
			float riegel = max(kante(abs(m.y-h*0.16),0.075,px.y),kante(abs(m.y-h*0.84),0.075,px.y));
			c *= 1.0+0.22*riegel;
			c *= 1.0-0.78*max(kante(abs(m.x-b*0.5),0.014,px.x),kante(min(rand.x,rand.y),0.03,pr));
			float band = max(kante(abs(m.y-h*0.16),0.02,px.y),kante(abs(m.y-h*0.84),0.02,px.y))*step(min(rand.x,abs(m.x-b*0.5)),b*0.2);
			c = mix(c,vec3(0.035),band*0.8);
			rau = 0.84;
		}
	} else if (art==8) {
		// Geranien: Blüten über Laub
		float n = wert(ort.xz*26.0+ort.y*31.0)*0.6+wert(vec2(ort.x+ort.z,ort.y)*58.0)*0.4;
		vec3 laub = mix(vec3(0.022,0.050,0.012),vec3(0.085,0.145,0.034),n);
		float bluete = smoothstep(0.50,0.58,wert(vec2(ort.x-ort.z,ort.y)*15.0+3.0));
		c = mix(laub,c*(0.75+0.5*n),bluete);
		rau = 0.8;
	} else if (art==10) {
		vec2 f = fract(m/vec2(0.168,0.168));
		vec2 px = max(fwidth(m/0.168),vec2(0.003));
		float netz = max(kante(min(f.x,1.0-f.x),0.02,px.x),kante(min(f.y,1.0-f.y),0.02,px.y))*(1.0-smoothstep(0.2,0.8,max(px.x,px.y)));
		vec2 rand = min(m,UV2-m);
		float rahmen = kante(min(rand.x,rand.y),0.022,max(fwidth(m.x),fwidth(m.y)));
		c = mix(c*(0.8+0.4*h2(floor(m/0.168))),vec3(0.14,0.17,0.23),netz*0.5);
		c = mix(c,vec3(0.34),rahmen);
		rau = 0.12;
		spiegel = 0.7;
	} else if (art==11) {
		c *= 0.72+0.5*wert(ort.xz*1.1)*0.7+0.28*wert(ort.xz*40.0)*(1.0-smoothstep(10.0,40.0,weit));
		rau = 0.95;
	} else if (art==12) {
		c *= 0.82+0.24*wert(vec2(ort.x+ort.z,ort.y)*7.0)+0.10*wert(vec2(ort.x-ort.z,ort.y)*40.0);
		rau = 0.9;
	} else if (art==13) {
		// Sektionaltor
		float l = m.y/0.44;
		float px = max(fwidth(l),0.004);
		float f = fract(l);
		c *= 1.0-0.34*kante(min(f,1.0-f),0.022,px)*(1.0-smoothstep(0.3,0.9,px));
		c *= 0.95+0.08*wert(vec2(m.x*3.0,m.y*24.0));
		rau = 0.5;
	} else if (art==17) {
		// Abdeckung der Straßenlaterne
		glut = vec3(1.0,0.80,0.52)*nacht*6.0;
		rau = 0.3;
	}
	// Nässe dunkelt alles Saugende und glättet es.
	float saug = naesse*smoothstep(0.3,0.9,rau);
	ALBEDO = clamp(c,vec3(0.0),vec3(0.92))*(1.0-0.24*saug);
	ROUGHNESS = mix(rau,rau*0.62,saug);
	METALLIC = metall;
	SPECULAR = spiegel;
	NORMAL = norm;
	EMISSION = glut;
}
