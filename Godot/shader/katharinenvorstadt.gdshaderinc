// Katharinenstraße vom Lechufer bis jenseits der Kapelle, mit weichem
// Übergang zu den rückwärtigen Gärten und den anschließenden Quartieren.
float vorstadt_abstand(vec2 p, vec2 a, vec2 b) {
	vec2 d = b-a;
	return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.0,1.0));
}

float katharinenvorstadt(vec2 p) {
	vec2 knick = vec2(-385.0,353.0);
	float d = min(vorstadt_abstand(p,vec2(-222.0,269.0),knick),
			vorstadt_abstand(p,knick,vec2(-478.0,535.0)));
	float hof = vorstadt_abstand(p,vec2(-303.0,341.0),vec2(-248.0,487.0));
	float museum = vorstadt_abstand(p,vec2(-387.0,364.0),vec2(-365.0,478.0));
	return 1.0-smoothstep(36.0,64.0,min(d,min(hof,museum)));
}

// Foto von kurzen Grashalmen in zwei Maßstäben. Der große Verlauf
// bleibt ortsfest, während die hohen Frequenzen per Mipmaps ausblenden.
uniform sampler2D wiesendetail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
vec3 gartenrasen(vec2 p, float abstand) {
	float feuchte = wert(p*0.196+4.1);
	float fleck = wert(p*0.63)*0.61+wert(p*1.99)*0.39;
	vec3 boden = mix(vec3(0.046,0.104,0.026),vec3(0.132,0.204,0.052),feuchte);
	boden = mix(boden,vec3(0.242,0.202,0.071),0.64*smoothstep(0.55,0.84,fleck-feuchte*0.19));
	float nah = 1.0-smoothstep(27.0,73.0,abstand);
	if (nah>0.0) {
		vec2 quer = mat2(vec2(0.80,0.60),vec2(-0.60,0.80))*p;
		vec3 halm = texture(wiesendetail,p*0.59).rgb;
		vec3 klee = texture(wiesendetail,quer*0.346).rgb;
		vec3 detail = mix(halm,klee,0.21+0.44*fleck);
		float schnitt = dot(detail,vec3(1.67,3.41,0.82));
		boden *= mix(1.0,clamp(0.24+schnitt*0.97,0.36,1.92),nah);
		boden += vec3(0.077,0.043,0.012)*nah*smoothstep(0.11,0.37,detail.r);
	}
	return boden;
}

// Decklänge auf der Dachschräge. Die Rundung überlappt die vorangehende
// Reihe auch dort, wo die Fuge im Halbverband um einen halben Stein springt.
vec3 vorstadt_ton(vec3 alt, vec3 ort, float u, float ny) {
	vec2 feld = vec2(u/0.19,ort.y/(0.157*max(0.36,sqrt(max(0.0,1.0-ny*ny)))));
	vec2 pixel = max(fwidth(feld),vec2(0.005));
	float schicht = floor(feld.y);
	float spalte = feld.x+0.5*mod(schicht,2.0);
	float x = fract(spalte)-0.5;
	float bogen = 0.88*x*x;
	float lage = fract(feld.y)-bogen;
	float vor = step(lage,0.0);
	float reihe = schicht-vor;
	float fuge = abs(fract(spalte+0.5*vor)-0.5);
	float brand = hash21(vec2(floor(spalte+0.5*vor),reihe));
	float licht = smoothstep(0.00,0.045+pixel.y,abs(lage));
	float saum = 1.0-smoothstep(0.45-pixel.x*0.25,0.50,fuge);
	float nah = 1.0-smoothstep(0.28,0.95,max(pixel.x,pixel.y));
	vec3 ton = mix(vec3(0.245,0.072,0.041),vec3(0.434,0.127,0.055),wert(ort.xz*0.057));
	ton = mix(ton,clamp(alt,vec3(0.12,0.033,0.019),vec3(0.48,0.18,0.092)),0.22);
	float patina = wert(ort.xz*0.53)*0.6+wert(ort.xz*2.44)*0.4;
	ton *= 1.02-0.28*smoothstep(0.48,0.83,patina);
	return ton*mix(0.87,(0.84+0.31*brand)*(0.50+0.50*licht)*(0.71+0.29*saum),nah);
}

// Hausweg von Museumstraße 6 und Kiesflächen im Hof. Im Gelände selbst
// schattieren, damit auch am Hang keine zweite Bodenfläche flimmert.
// Einzelne Trittplatten zu den Holzdecks. Der örtliche Ursprung
// ist jeweils die rechte Ecke der zugehörigen Gartenfront.
vec3 trittplatten(vec3 c, vec2 p) {
	vec2 ecke = vec2(-264.10,405.18);
	vec2 d = vec2(0.9625,-0.2713);
	if (p.y>466.0) {
		ecke = vec2(-239.46,480.25);
		d = vec2(0.9953,-0.0966);
	} else if (p.y>444.0) {
		ecke = vec2(-241.05,453.97);
		d = vec2(0.9919,-0.1271);
	} else if (p.y>420.0) {
		ecke = vec2(-247.26,428.93);
		d = vec2(0.9785,-0.2062);
	}
	vec2 q = vec2(dot(p-ecke,d),dot(p-ecke,vec2(-d.y,d.x)));
	if (q.x < -10.0 || q.x > 0.0 || q.y < 0.0 || q.y > 7.0) { return c; }
	float beet = vorstadt_abstand(q,vec2(-8.31,3.43),vec2(-6.01,3.43));
	float kraut = wert(p*5.6);
	c = mix(c,vec3(0.082,0.055,0.029)*(0.7+kraut),1.0-smoothstep(0.54,0.73,beet+0.143*kraut));
	float i = floor((q.y-3.45)/0.604);
	if (i>=0.0 && i<5.0) {
		float versatz = (p.y>420.0 && p.y<444.0) ? 0.42 : 0.0;
		vec2 ab = abs(q-vec2(-3.31+versatz+0.084*sin(i*1.15),3.74+i*0.604));
		float rand = max(ab.x-0.374,ab.y-0.232);
		float korn = hash21(floor(p*120.0));
		c *= 0.65+0.35*smoothstep(-0.01,0.064,rand);
		c = mix(c,vec3(0.39,0.349,0.284)*(0.79+0.17*kraut+0.12*korn),1.0-smoothstep(-0.016,0.006,rand));
	}
	return c;
}

// Die Fahrbahnen enden im Import teilweise schon vor dem Bord.
// In den schmalen Restflächen Granit auf den Untergrund legen.
// Die Eckpunkte entsprechen ANSCHLUESSE in katharinenweg.gd.
vec3 gerinne(vec3 c, vec2 p) {
	vec2 q;
	if (p.x>-303.0 && p.x<-273.0 && abs(p.y-300.5)<16.0) {
		q = p-vec2(-290.6,300.5);
		q = vec2(dot(q,vec2(0.903,-0.43)),dot(q,vec2(0.43,0.903)));
		if (abs(q.y)>4.35 && (q.y>0.0 ? abs(q.x+1.1)>4.0 : abs(q.x+4.0)>2.35)) { return c; }
	} else if (abs(p.x+319.3)<13.0 && abs(p.y-314.2)<14.0) {
		q = p-vec2(-319.3,314.2);
		q = vec2(dot(q,vec2(0.903,-0.43)),dot(q,vec2(0.43,0.903)));
		if (q.y>3.25 || (q.y< -4.62 && abs(q.x+0.35)>3.44)) { return c; }
	} else if (abs(p.x+388.7)<14.0 && abs(p.y-352.9)<13.0) {
		q = p-vec2(-388.7,352.9);
		q = vec2(dot(q,vec2(0.706,-0.708)),dot(q,vec2(0.708,0.706)));
		if (q.y>3.2 || (q.y< -3.74 && abs(q.x)>3.46)) { return c; }
	} else if (abs(p.x+405.8)<13.0 && abs(p.y-377.4)<13.0) {
		q = p-vec2(-405.8,377.4);
		q = vec2(dot(q,vec2(0.431,-0.903)),dot(q,vec2(0.903,0.431)));
		if (q.y< -3.0 || (q.y>3.78 && abs(q.x+1.0)>3.6)) { return c; }
	} else { return c; }
	vec2 feld = q*5.5;
	float nah = 1.0-smoothstep(0.24,0.67,max(fwidth(feld.x),fwidth(feld.y)));
	vec2 f = abs(fract(feld)-0.5);
	float stein = 1.0-smoothstep(0.415,0.5,max(f.x,f.y));
	float ton = mix(0.185,0.096+0.066*stein+0.048*hash21(floor(feld)),nah);
	return vec3(ton,ton*0.97,ton*0.932);
}

vec3 hofpflaster(vec3 c, vec2 p) {
	if (p.y<393.0) {
		c = gerinne(c,p);
		if (p.x< -301.0 && p.x> -332.0 && p.y>281.0 && p.y<303.0) {
			vec2 d = p-vec2(-305.34,293.2);
			vec2 g = vec2(dot(d,vec2(-0.895,0.446)),dot(d,vec2(-0.446,-0.895)));
			float bogen = 3.78*smoothstep(3.5,17.5,g.x);
			float rand = abs(g.y-(0.42*g.x-3.55+0.73*sin(g.x*0.29)+bogen*0.42));
			float kies = wert(p*4.1);
			float pfad = max(rand-0.58,max(-0.8-g.x,g.x-18.6))+(kies-0.5)*0.18;
			float fein = 1.0-smoothstep(0.035,0.15,length(fwidth(p)));
			vec3 sand = vec3(0.35,0.274,0.171)*(0.84+0.31*kies+fein*(wert(p*23.0)-0.5)*0.53);
			c = mix(c,sand,1.0-smoothstep(-0.09,0.16,pfad));
		}
		return c;
	}
	if (p.x>-277.0 && p.y>401.0) { return trittplatten(c,p); }
	vec2 d = p-vec2(-368.76,472.47);
	vec2 haus = vec2(dot(d,vec2(-0.9037,-0.4282)),dot(d,vec2(0.4282,-0.9037)));
	float weg = abs(haus.x-mix(1.78,-0.43,smoothstep(1.87,6.51,haus.y)))-0.63;
	weg = max(weg, max(-haus.y,haus.y-8.88));
	float hof = vorstadt_abstand(p,vec2(-309.31,338.17),vec2(-294.3,331.1))-0.72;
	hof = min(hof, vorstadt_abstand(p,vec2(-309.31,338.17),vec2(-305.5,345.9))-0.66);
	hof = min(hof,vorstadt_abstand(p,vec2(-306.97,330.82),vec2(-305.13,336.25))-0.57);
	hof = min(hof,vorstadt_abstand(p,vec2(-297.25,326.15),vec2(-295.47,331.8))-0.55);
	float kante = min(weg,hof);
	if(kante<0.09) {
		vec2 feld = (weg<hof?haus:vec2(dot(p,vec2(0.903,-0.43)),dot(p,vec2(0.43,0.903))))*vec2(7.0,9.5);
		feld.x += mod(floor(feld.y),2.0)*0.5;
		vec2 f = abs(fract(feld)-0.5);
		float stein = 1.0-smoothstep(0.41,0.5,max(f.x,f.y));
		float ton = 0.58+0.28*stein+0.27*hash21(floor(feld));
		c = mix(c,vec3(0.41,0.349,0.277)*ton,1.0-smoothstep(-0.038,0.025,kante));
	}
	return c;
}
