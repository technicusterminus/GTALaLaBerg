// Fotografierter Boden: fünf CC0-Aufnahmen von Poly Haven, aufbereitet von
// Tools/baue_cc0texturen.py. Jede ist auf den linearen Mittelwert FOTOMITTEL gebracht;
// geteilt durch ihn liefert sie Korn und Farbstreuung, die Grundfarbe bleibt ortseigen.
// Braucht wert() aus dem einbindenden Shader.
uniform sampler2DArray bodenfarbe : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bodenrelief : filter_linear_mipmap_anisotropic, repeat_enable;
const float FOTOMITTEL = 0.22;
const float FOTO_WIESE = 0.0;
const float FOTO_TROCKEN = 1.0;
const float FOTO_WALD = 2.0;
const float FOTO_FLUSSKIES = 3.0;
const float FOTO_WEGEKIES = 4.0;

// Zweite Lage gedreht und groesser. Ein weicher Fleckenplan wechselt zwischen beiden,
// damit die Kachel nirgends als Muster erscheint.
vec2 fotoquer(vec2 p) { return vec2(0.8*p.x-0.6*p.y,0.6*p.x+0.8*p.y)/1.27+0.37; }
float fotolage(vec2 p, float art) { return smoothstep(0.36,0.64,wert(p*0.43+art*7.3)); }

vec3 fotokorn(vec2 p, float art, float mass) {
	vec3 a = texture(bodenfarbe,vec3(p/mass,art)).rgb;
	vec3 b = texture(bodenfarbe,vec3(fotoquer(p)/mass,art)).rgb;
	return mix(a,b,fotolage(p,art))/FOTOMITTEL;
}

// Neigung in Weltrichtung (x, z) und Rauheit.
vec3 fotorelief(vec2 p, float art, float mass) {
	vec3 a = texture(bodenrelief,vec3(p/mass,art)).rgb;
	vec3 b = texture(bodenrelief,vec3(fotoquer(p)/mass,art)).rgb;
	vec2 na = (a.rg*2.0-1.0)*vec2(1.0,-1.0);
	vec2 nb = (b.rg*2.0-1.0)*vec2(1.0,-1.0);
	nb = vec2(0.8*nb.x+0.6*nb.y,-0.6*nb.x+0.8*nb.y);
	float w = fotolage(p,art);
	return vec3(mix(na,nb,w),mix(a.b,b.b,w));
}

// Gelaende ausserhalb der Wiese: Waldboden am Hang, Flusskies am Lech, sonst Wegekies.
// Auf Wiesen kommt die Farbe schon aus rasen(); hier folgen nur Relief und Rauheit.
void fotogelaende(inout vec3 c, inout float rau, inout vec3 feinrelief, vec3 p, float steil, float d) {
	if (d>90.0) { return; }
	float nah = 1.0-smoothstep(45.0,90.0,d);
	bool wiese = steil<0.45 && c.g>1.04*c.r;
	float art = FOTO_WIESE;
	float mass = 2.0;
	float tiefe = 0.45;
	if (steil>=0.45) {
		art = FOTO_WALD; mass = 3.0; tiefe = 0.8;
	} else if (!wiese) {
		bool ufer = p.y<6.0;
		art = ufer ? FOTO_FLUSSKIES : FOTO_WEGEKIES;
		mass = ufer ? 2.3 : 2.0;
		tiefe = ufer ? 0.9 : 0.55;
		if (ufer) { c = mix(c,vec3(0.205,0.200,0.184),0.65*nah); }
	}
	if (!wiese) { c *= mix(vec3(1.0),fotokorn(p.xz,art,mass),nah); }
	if (d<40.0) {
		float fein = 1.0-smoothstep(18.0,40.0,d);
		vec3 r = fotorelief(p.xz,art,mass);
		feinrelief += vec3(r.x,0.0,r.y)*tiefe*fein;
		rau = mix(rau,clamp(r.z,0.55,1.0),fein);
	}
}
