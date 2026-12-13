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
	return grund * clamp(1.0+fein*1.35+alt*1.02,0.70,1.24);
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
		vec2 richtung=p.x < -1010.0 ? normalize(vec2(0.48,0.88)) : normalize(vec2(0.75,-0.66));
		vec2 m=vec2(dot(p,richtung),dot(p,vec2(-richtung.y,richtung.x)));
		float korn=streckenkorn(floor(p*28.0))-0.5;
		float fein=1.0-smoothstep(0.015,0.08,length(fwidth(p)));
		float flick=sin(m.x*0.49+sin(m.y*0.34))*0.5+0.5;
		float feld=smoothstep(0.42,0.49,flick)*smoothstep(0.68,0.77,cos(m.x*0.093+m.y*0.31));
		return mix(alt,alt*(1.0+0.15*korn*fein-0.115*feld),maske.r);
	}
	return alt;
}
