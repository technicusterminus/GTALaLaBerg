uniform sampler2D streckenmaske : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D asphaltkorn : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool streckenfahrbahn = false;
uniform bool bad_altweg = false;

bool alter_badweg(vec2 p) {
	vec2 d=p-vec2(-265.0,-134.0);
	float s=dot(d,normalize(vec2(0.77,0.638)));
	float q=dot(d,normalize(vec2(0.638,-0.77)));
	return s>=-21.5 && s<=16.5 && q>=-10.4 && q<=6.7;
}

float streckenkorn(vec2 p) {
	vec3 h = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

// Die reparierte Fahrbahndecke behält ihre Markierungen und ihre örtliche Grundfarbe.
vec3 deckschicht(vec3 grund,vec2 p) {
	vec2 gedreht = mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*p;
	float fein = texture(asphaltkorn,p/2.8).r - 0.43;
	float alt = texture(asphaltkorn,gedreht/11.7).r - 0.43;
	// Kleinflächige Reparaturen entlang der Straßenachsen. Die Naht ist
	// vier Zentimeter breit und wird mit dem Pixelabdruck ausgeblendet.
	vec2 achse = p.x < -1010.0 ? normalize(vec2(0.48,0.88)) : normalize(vec2(0.82,-0.57));
	if (p.y < -90.0 && p.x < -1049.0) { achse = normalize(vec2(1.0,-0.1)); }
	vec2 m = vec2(dot(p,achse),dot(p,vec2(-achse.y,achse.x)));
	vec2 raster = vec2(8.6,3.7);
	vec2 id = floor(m/raster);
	vec2 zufall = vec2(streckenkorn(id),streckenkorn(id+19.17));
	vec2 ort = mod(m,raster)-raster*0.5+(zufall-0.5)*vec2(2.5,1.1);
	// Schmale Leitungsnaht, ausgeschnittenes Feld oder rund ausgefahrene Stelle.
	// Mit Abstand zum Zellenrand, damit die Reparatur nicht abgeschnitten wird.
	float form = fract(zufall.x*5.37);
	vec2 halb = mix(vec2(0.58,0.34),vec2(2.38,0.97),zufall.yx);
	if (form<0.29) { halb = vec2(2.56,0.15+0.14*zufall.y); }
	float radius = form>0.72 ? 0.78*halb.y : 0.04;
	vec2 kante = abs(ort)-halb+radius;
	float rand = length(max(kante,vec2(0.0)))+min(max(kante.x,kante.y),0.0)-radius;
	rand += clamp(0.34*fein+0.26*alt,-0.16,0.16);
	float aa = max(0.012,length(fwidth(p))*0.48);
	float flicken = 1.0-smoothstep(-aa,aa,rand);
	float naht = 1.0-smoothstep(0.0,0.04+aa,abs(rand));
	float anteil = step(0.61,streckenkorn(id+3.7))*(1.0-smoothstep(0.14,0.55,aa));
	float reparatur = anteil*((0.09+0.17*zufall.x)*flicken+0.31*naht*min(1.0,0.04/aa));
	// Heller, sandiger Altbelag und kuehler, dichter Splitt. Der grosse
	// Massstab laesst die Mischung ohne harte Sektorgrenzen wechseln.
	float kies = smoothstep(0.32,0.54,texture(asphaltkorn,gedreht.yx/83.0).r);
	vec3 bindung = mix(vec3(0.92,0.95,0.98),vec3(1.09,1.065,1.025),kies);
	float splitt = fein*mix(1.68,2.49,kies)+alt*1.38;
	// Feine Einschlüsse aus derselben Gesteinsprobe in gedrehter Lage.
	float nah = 1.0-smoothstep(0.015,0.071,aa);
	if (nah > 0.0) {
		splitt += (texture(asphaltkorn,gedreht/1.15).r-0.43)*1.60*nah;
	}
	return grund * mix(bindung,vec3(0.95,0.97,1.0),anteil*flicken)
			* clamp(1.0+splitt,0.67,1.29)*(1.0-reparatur);
}

// Ablagerungen in der Rinne und einzelne trockene Blätter in Weltmetern.
vec3 rinnensaum(vec3 grund, vec2 sq, float randabstand, float dist) {
	if (dist>27.0 || randabstand>0.52) { return grund; }
	float nah=1.0-smoothstep(12.0,27.0,dist);
	vec2 z=sq*vec2(4.8,6.2);
	vec2 id=floor(z);
	float k=streckenkorn(id);
	float fleck=0.5+0.5*sin(sq.x*1.7+sin(sq.x*0.43)*2.0);
	float saum=1.0-smoothstep(0.02,0.19+fleck*0.27,randabstand);
	grund*=1.0-nah*saum*(0.08+0.15*fleck+0.07*k);
	vec2 blatt=fract(z)-0.5+vec2(0.14*sin(k*33.0),0.16*cos(k*52.0));
	blatt.x+=blatt.y*(k-0.65)*2.3;
	float kontur=length(blatt*vec2(4.1,7.9));
	float deckung=(1.0-smoothstep(0.56,1.0,kontur))*step(0.92-fleck*0.4,k);
	return mix(grund,mix(vec3(0.13,0.105,0.039),vec3(0.42,0.22,0.043),k),deckung*saum*nah);
}

// Zwei aufeinanderfolgende Geraden der Holzhauser Straße. Die Markierung
// endet vor den Knoten. Breite und Abrieb bleiben in Weltmetern stabil.
vec3 westfahrbahn(vec3 alt,vec2 p) {
	bool ost = p.x > -1158.8;
	vec2 richtung = normalize(ost ? vec2(118.0,-11.1) : vec2(319.2,-34.5));
	vec2 d = p-vec2(-1158.8,-137.8);
	float s = dot(d,richtung);
	float q = abs(dot(d,vec2(-richtung.y,richtung.x)));
	float rand = max(fwidth(q)*0.5,0.006);
	float ende = max(fwidth(s)*0.5,0.009);
	float spur = 1.0-smoothstep(0.06-rand,0.06+rand,q);
	float strich = 1.0-smoothstep(1.5-ende,1.5+ende,abs(mod(s+4.5,9.0)-4.5));
	float korn = texture(asphaltkorn,p/1.9).r;
	float blank = 1.0-smoothstep(0.45,1.15,rand);
	float reifen = 1.0-smoothstep(0.08,0.44,min(abs(q-0.93),abs(q-2.46)));
	alt *= 1.0-0.058*reifen*blank;
	return mix(alt,vec3(0.62,0.6,0.54),spur*strich*blank*(0.54+0.42*korn));
}

vec3 strassenbelag(vec3 alt,vec2 p) {
	if (p.y < -90.0 && p.y > -162.0 && p.x > -1473.0 && p.x < -1049.0) {
		return westfahrbahn(alt,p);
	}
	vec2 uv=(p+vec2(1500.0,64.0))/vec2(1920.0,960.0);
	if (any(lessThan(uv,vec2(0))) || any(greaterThan(uv,vec2(1)))) { return alt; }
	vec2 maske=texture(streckenmaske,uv).rg;
	if (maske.g>0.02) {
		// Kleinformatiger Reihenverband in der Steigung. Fugen und Kanten
		// verlieren sich erst, wenn ein Stein weniger als zwei Pixel einnimmt.
		vec2 richtung=p.x<190.0 ? normalize(vec2(0.73,0.68)) : normalize(vec2(1.0,-0.08));
		vec2 raster=vec2(dot(p,richtung),dot(p,vec2(-richtung.y,richtung.x)))/vec2(0.135,0.18);
		vec2 fw=max(fwidth(raster),vec2(0.008));
		raster.y+=mod(floor(raster.x),2.0)*0.5;
		vec2 kante=min(fract(raster),1.0-fract(raster));
		vec2 fuge=1.0-smoothstep(vec2(0.028)-fw*0.5,vec2(0.028)+fw*0.5,kante);
		float stein=streckenkorn(floor(raster));
		float nah=1.0-smoothstep(0.24,0.85,max(fw.x,fw.y));
		vec3 granit=mix(vec3(0.245,0.228,0.202),vec3(0.35,0.342,0.308),0.5+(stein-0.5)*nah);
		float grundton=clamp(dot(alt,vec3(0.21,0.72,0.07)),0.12,0.29);
		granit*=grundton/0.285;
		return mix(alt,granit*(1.0-0.44*max(fuge.x,fuge.y)*nah),maske.g*0.87);
	}
	if (maske.r>0.02) {
		float korn=streckenkorn(floor(p*28.0))-0.5;
		float fein=1.0-smoothstep(0.015,0.08,length(fwidth(p)));
		return alt*(1.0+0.15*korn*fein*maske.r);
	}
	return alt;
}


// Materialübergänge in Weltmetern, identisch für Rand- und Innenstadtshader.
vec3 viertelbelag(vec3 c, vec3 p, bool boden, bool platz, float dist) {
	if (boden && p.x< -1780.0 && p.z> -110.0 && p.z< -30.0 && c.g>c.b*1.3) {
		// Zwei ausgefahrene Spuren im Gras zwischen den Baumgruppen.
		float breite = abs(p.z+69.0-0.13*(p.x+1880.0)-2.1*sin((p.x+1895.0)*0.074));
		float saum = (1.0-smoothstep(0.0,1.0,abs(breite-0.75)))*smoothstep(1780.0,1825.0,-p.x)*smoothstep(-1940.0,-1905.0,p.x);
		if (saum>0.0) {
			float korn = streckenkorn(floor(p.xz*22.0));
			float kies = 1.0-smoothstep(0.08,0.34,abs(breite-0.75)+0.16*(korn-0.5));
			c = mix(c,vec3(0.28,0.221,0.133)*(0.78+0.39*korn),saum*(0.25+0.72*kies));
		}
	}
	if (p.x > -1632.0 && p.x < -1480.0 && p.z > 336.1 && p.z < 717.7 && p.y>26.0 && p.y<32.0) {
		float achse = p.z<373.5 ? -1620.1+(p.z-336.1)*0.38235 :
			(p.z<520.7 ? -1605.8+(p.z-373.5)*0.3553 : -1553.5+(p.z-520.7)*0.3269);
		float quer = abs(p.x-achse)*0.944;
		c=rinnensaum(c,vec2(p.z,quer),abs(quer-4.10),dist);
		// Der importierte Grünstreifen schneidet schräg durch die westliche Spur.
		if (quer<4.03 && c.r<0.34 && c.g>c.b*1.15 && c.r<c.g*1.22) {
			float korn = streckenkorn(floor(p.xz*30.0));
			c = vec3(0.092,0.098,0.108)*(0.94+0.12*korn);
		} else if (boden && quer>4.10 && quer<5.92 && c.g>c.b*1.18 && c.g>c.r*0.79) {
			float laenge = p.z*0.944+p.x*0.33;
			vec2 stein = vec2(quer-4.10,laenge)/vec2(0.455,0.6);
			stein.y += 0.5*mod(floor(stein.x),2.0);
			float fuge = max(abs(fract(stein.x)-0.5),abs(fract(stein.y)-0.5));
			float ton = streckenkorn(floor(stein));
			c = vec3(0.276,0.257,0.23)*(0.925+ton*0.15);
			c *= 1.0-0.32*smoothstep(0.47,0.50,fuge)*(1.0-smoothstep(7.0,24.0,dist));
		}
	}
	if (platz && p.x>70.0 && p.x<377.0 && p.z>0.0 && p.z<160.0) {
		// Helle Granitläufer und dunkle Entwässerungsrinne entlang der Torachse.
		float rand = abs(p.z-116.1+0.095*(p.x-325.0));
		if (p.x>313.0 && rand>3.51 && rand<4.08) {
			c=rinnensaum(c,vec2(p.x,rand),abs(rand-3.69),dist);
			float stein = streckenkorn(floor(vec2(p.x*2.5,rand*6.0)));
			c *= (rand<3.72 ? 0.59 : 1.26)*(0.89+0.22*stein);
		} else {
			c *= vec3(1.045,1.01,0.94);
		}
	}
	return c;
}
