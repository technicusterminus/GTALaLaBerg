// Boden von Unterdießen nach der Abstandskarte aus Tools/unterdiessen_boden.py.
// R Fahrbahnrand, G Wegrand, B Bachrand (je 2,5 cm Stufe, innen positiv), A Belag.
uniform bool dorf = false;
uniform sampler2D dorfkarte : filter_linear_mipmap, repeat_disable, hint_default_black;
const vec2 DORF_AB = vec2(-4000.0,7200.0);
const vec2 DORF_GROESSE = vec2(1080.0,1040.0);

float db_h(vec2 p) { vec3 q = fract(vec3(p.xyx)*0.1031); q += dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float db_w(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(db_h(i),db_h(i+vec2(1,0)),f.x),mix(db_h(i+vec2(0,1)),db_h(i+vec2(1,1)),f.x),f.y);
}
float db_an(float d, float px) { return clamp(d/max(px,0.004)+0.5,0.0,1.0); }
vec3 db_abstand(vec2 v) { return (texture(dorfkarte,(v-DORF_AB)/DORF_GROESSE).rgb*255.0-128.0)*(3.2/127.0); }

// Unregelmäßiges Kleinpflaster: x Helligkeit des Steins, y Fuge
vec2 db_steine(vec2 v, float px) {
	vec2 i = floor(v), f = fract(v);
	float a = 9.0, b = 9.0, ton = 0.0;
	for (int y=-1;y<=1;y++) for (int x=-1;x<=1;x++) {
		vec2 g = vec2(float(x),float(y));
		vec2 o = vec2(db_h(i+g),db_h(i+g+71.3))*0.46+0.27;
		vec2 r = abs(g+o-f);
		float d = max(r.x,r.y)*0.75+length(r)*0.25;
		if (d<a) { b = a; a = d; ton = db_h(i+g+13.7); } else if (d<b) { b = d; }
	}
	return vec2(mix(ton,0.5,smoothstep(0.3,1.0,px)),(1.0-smoothstep(0.04,0.13,b-a))*(1.0-smoothstep(0.25,0.9,px)));
}

vec3 db_asphalt(vec2 v, float rand, float px, out float rau) {
	float nah = 1.0-smoothstep(0.006,0.035,px);
	float krn = db_w(v*130.0)*0.55+db_w(v*61.0)*0.45;
	float alt = db_w(v*0.085)*0.6+db_w(v*0.31+5.0)*0.4;
	vec3 c = mix(vec3(0.118,0.117,0.116),vec3(0.205,0.201,0.194),alt);
	c *= 1.0+(krn-0.5)*0.62*nah;
	// Flickstellen mit Bitumenrand
	vec2 zelle = floor(v/vec2(23.0,17.0));
	vec2 ort = v-(zelle+0.25+0.5*vec2(db_h(zelle),db_h(zelle+9.1)))*vec2(23.0,17.0);
	float w = db_h(zelle+4.4)*3.1;
	ort = vec2(cos(w)*ort.x+sin(w)*ort.y,cos(w)*ort.y-sin(w)*ort.x);
	vec2 halb = vec2(0.6+1.7*db_h(zelle+2.2),0.45+0.7*db_h(zelle+3.3));
	float flick = min(halb.x-abs(ort.x),halb.y-abs(ort.y));
	if (db_h(zelle+8.8)>0.45) { flick = -9.0; }
	c = mix(c,vec3(0.083,0.083,0.085)*(0.9+0.3*krn),db_an(flick,px)*0.8);
	// Vergossene Risse: lange Nähte, leicht gezackt. Zwei Scharen fast gerader Linien im Raster,
	// jede Zelle entscheidet, ob ihre Linie offen ist. So entstehen keine Kringel.
	float riss = 0.0;
	float breit = 0.011+0.006*db_w(v*2.1);
	for (int k=0;k<2;k++) {
		float winkel = k==0 ? 0.37 : 1.86;
		vec2 q = vec2(cos(winkel)*v.x+sin(winkel)*v.y,cos(winkel)*v.y-sin(winkel)*v.x);
		q.y += (db_w(vec2(q.x*0.16,float(k)*7.0))-0.5)*3.4+(db_w(vec2(q.x*0.9,float(k)*3.0+1.0))-0.5)*0.55+(db_w(vec2(q.x*4.1,2.0))-0.5)*0.10;
		float abstand = k==0 ? 6.3 : 8.9;
		float bahn = floor(q.y/abstand);
		float d = abs(fract(q.y/abstand)-0.5)*abstand;
		float stueck = q.x/11.0+db_h(vec2(bahn,float(k)))*9.0;
		float da = step(0.56,db_h(vec2(bahn*3.1+float(k),floor(stueck))));
		da *= smoothstep(0.0,0.06,fract(stueck))*smoothstep(1.0,0.94,fract(stueck));
		riss = max(riss,(1.0-smoothstep(breit,breit+0.006+px*0.9,d))*da);
	}
	riss *= (1.0-smoothstep(0.03,0.16,px))*smoothstep(0.25,0.45,db_w(v*0.04+31.0));
	c = mix(c,vec3(0.034,0.034,0.036),riss*0.8+max(0.0,1.0-abs(flick)/0.05)*0.55*(1.0-smoothstep(0.02,0.1,px)));
	c *= 0.86+0.14*smoothstep(0.25,1.1,rand);
	rau = mix(0.90,0.62,riss);
	return c;
}

// Rückgabe a: 1, wo das Dorf den Boden selbst bestimmt.
vec4 dorfboden(vec2 v, vec3 ort, vec3 kamera, vec3 flurfarbe, bool feld, bool wald, out float rau, out vec2 kipp) {
	rau = 0.94;
	kipp = vec2(0.0);
	vec2 in_karte = min(v-DORF_AB,DORF_AB+DORF_GROESSE-v);
	float saum = smoothstep(1.0,9.0,min(in_karte.x,in_karte.y));
	if (saum<=0.0) { return vec4(flurfarbe,0.0); }
	vec3 d = db_abstand(v);
	float px = max(length(dFdx(v)),length(dFdy(v)));
	float nah = 1.0-smoothstep(0.02,0.16,px);
	// Rasen und Wiese: kurze und lange Flecken, Halme erst aus der Nähe
	float gross = db_w(v*0.045)*0.55+db_w(v*0.17+9.0)*0.45;
	float mittel = db_w(v*0.9+3.0);
	vec3 halm = texture(wiese,v*0.61).rgb;
	vec3 halm2 = texture(wiese,v.yx*0.23+0.37).rgb;
	vec3 gras = mix(vec3(0.072,0.132,0.030),vec3(0.142,0.196,0.056),gross);
	gras *= 0.62+1.55*mix(0.22,mix(halm.g,halm2.g,0.45),0.85);
	gras = mix(gras,vec3(0.205,0.196,0.088),0.34*smoothstep(0.62,0.9,mittel)*gross);
	// Löwenzahn und Gänseblümchen
	vec2 bl = floor(v*9.0);
	float punkt = step(0.988,db_h(bl))*(1.0-smoothstep(0.16,0.28,length(fract(v*9.0)-0.5)))*nah*smoothstep(0.5,0.75,gross);
	gras = mix(gras,mix(vec3(0.72,0.55,0.03),vec3(0.75,0.74,0.68),step(0.5,db_h(bl+5.0))),punkt);
	vec3 c = (feld || wald) ? flurfarbe : gras;
	float wackel = (db_w(v*5.3)-0.5)*0.13+(db_w(v*17.0)-0.5)*0.05;
	// Ausgetretener Saum neben Fahrbahn und Wegen
	float amrand = max(d.r,d.g);
	float saumerde = smoothstep(-0.55,-0.02,amrand+wackel*1.8)*(0.35+0.5*mittel);
	c = mix(c,vec3(0.165,0.135,0.090)*(0.8+0.5*db_w(v*23.0)),saumerde*0.62);
	// Bach: der Blick wird in ein 0,9 m tiefes Bett verfolgt.
	if (d.b>-1.1 && amrand<0.25) {
		vec3 blick = normalize(ort-kamera);
		float ab = max(-blick.y,0.07);
		vec2 q = v;
		float tief = 0.0;
		float t = 0.0;
		float bett = 0.0;
		for (int i=0;i<12;i++) {
			vec3 e = db_abstand(q);
			bett = clamp((e.b+0.42)*1.5,0.0,0.92)*(1.0-smoothstep(-0.25,0.05,max(e.r,e.g)));
			if (tief>=bett-0.01) { break; }
			t += max((bett-tief)*0.55,0.02)/max(ab,0.22);
			tief = t*ab;
			q = v+blick.xz*t;
		}
		float stein = db_w(q*3.7)*0.6+db_w(q*11.0)*0.4;
		vec3 ufer = mix(gras*mix(vec3(0.95),vec3(0.62,0.70,0.60),tief),vec3(0.070,0.066,0.046)*(0.6+0.9*stein),smoothstep(0.50,0.80,tief+0.34*(stein-0.5)));
		ufer *= 1.0-0.34*smoothstep(0.2,0.9,tief);
		float w = smoothstep(0.78,0.84,tief)*smoothstep(0.08,0.16,db_abstand(q).b);
		vec2 welle = vec2(db_w(q*6.0+vec2(TIME*0.9,-TIME*0.5))-0.5,db_w(q*6.0+vec2(40.0-TIME*0.6,TIME*0.8))-0.5);
		vec3 wasser = mix(vec3(0.020,0.030,0.022),vec3(0.060,0.064,0.042),stein*(1.0-w*0.3));
		float bei = smoothstep(-0.95,-0.75,d.b+wackel);
		c = mix(c,mix(ufer,wasser,w),bei);
		rau = mix(0.94,0.06,w*bei);
		kipp = welle*0.20*w*bei;
	}
	// Befestigte Wege
	float weg = db_an(d.g+wackel*0.5,px);
	if (weg>0.0) {
		float code = texelFetch(dorfkarte,ivec2((v-DORF_AB)/DORF_GROESSE*vec2(textureSize(dorfkarte,0))),0).a;
		int belag = int(round((1.0-code)*12.75));
		vec3 w;
		float wr = 0.9;
		float fleck = 0.86+0.28*(db_w(v*0.7)*0.6+db_w(v*2.9)*0.4);
		if (belag==0) {
			w = db_asphalt(v,d.g,px,wr)*1.12;
			// Betonkante am Gehweg
			w = mix(w,vec3(0.34,0.33,0.31)*fleck,db_an(0.09-d.g,px)*0.8);
		} else if (belag==1 || belag==2) {
			vec2 s = vec2(0.96*v.x+0.28*v.y,0.96*v.y-0.28*v.x)/vec2(0.205,0.105);
			s.x += 0.5*mod(floor(s.y),2.0);
			vec2 f = fract(s);
			vec2 ps = vec2(px)/vec2(0.205,0.105);
			float fuge = max(1.0-smoothstep(0.02,0.05+ps.x,min(f.x,1.0-f.x)),1.0-smoothstep(0.04,0.09+ps.y,min(f.y,1.0-f.y)))*(1.0-smoothstep(0.25,0.8,ps.y));
			float ton = mix(db_h(floor(s)),0.5,smoothstep(0.2,0.8,ps.y));
			w = (belag==1 ? vec3(0.325,0.312,0.288) : vec3(0.295,0.150,0.108))*(0.84+0.30*ton)*fleck;
			w = mix(w,mix(vec3(0.09,0.082,0.066),gras*0.7,smoothstep(0.55,0.8,mittel)),fuge*0.72);
		} else if (belag==3) {
			vec2 s = db_steine(v/0.125,px/0.125);
			w = vec3(0.275,0.268,0.255)*(0.66+0.62*s.x)*fleck*(1.0-0.66*s.y);
		} else if (belag==5) {
			vec2 s = fract(v/vec2(0.40,0.30));
			float loch = smoothstep(0.34,0.22,length((s-0.5)*vec2(1.0,0.9)))*(1.0-smoothstep(0.08,0.3,px));
			w = mix(vec3(0.29,0.28,0.26)*fleck,gras,max(loch,smoothstep(0.08,0.3,px)*0.42));
		} else {
			float krn = db_w(v*48.0)*0.5+db_w(v*23.0)*0.5;
			w = mix(vec3(0.235,0.205,0.160),vec3(0.395,0.365,0.310),krn)*fleck;
			if (belag==6) {
				// Zwei Fahrspuren, dazwischen Gras
				float mitte = smoothstep(0.78,1.02,d.g+wackel*1.6);
				w = mix(w,gras,mitte*0.85);
			}
		}
		c = mix(c,w,weg);
		rau = mix(rau,wr,weg);
	}
	// Fahrbahn mit ein oder zwei Zeilen Granit am Rand
	float bahn = db_an(d.r+wackel*0.14,px);
	if (bahn>0.0) {
		float ar;
		vec3 a = db_asphalt(v,d.r,px,ar);
		vec2 s = db_steine(v/0.15,px/0.15);
		float zeile = (1.0-smoothstep(0.006,0.02+px,abs(d.r-0.16)))*(1.0-smoothstep(0.05,0.2,px));
		vec3 g = mix(vec3(0.240,0.232,0.218),vec3(0.365,0.345,0.310),db_w(v*0.6+40.0))*(0.70+0.52*s.x)*(1.0-0.62*max(s.y,zeile));
		float rinne = 1.0-db_an(d.r-0.32,px);
		a = mix(a,g,rinne);
		c = mix(c,a,bahn);
		rau = mix(rau,mix(ar,0.84,rinne),bahn);
	}
	return vec4(c,saum);
}
