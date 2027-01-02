// Strassenbelag der Alten Bergstrasse und Details am Hauptplatz, nach Ortsansichten.
// Bergstrasse: Reihenpflaster quer zur Fahrt, Rinne, Granitbord und Gehweg aus rotbraunem Klinker.
// gassenkarte (Tools/baue_gassenkarte.py): R Lauflaenge, G Abstand zur Mitte, B Abstand zur
// Fahrbahnkante (Fahrbahn negativ), A Abstand zur Hauswand, alles in Metern.
uniform sampler2D gassenkarte : hint_default_black, filter_linear, repeat_disable;
const vec2 GASSE_ECKE = vec2(66.0,-18.0);
const vec2 GASSE_MASS = vec2(272.0,156.0);
const float GASSE_RASTER = 0.4;
const float GASSE_LAENGE = 318.0;
const float BORD = 0.24;

// Verband aus Rechtecksteinen: x Fuge (0) bis Stein (1), y Zufall je Stein, yz Gefaelle am Rand.
vec4 verband(vec2 p, vec2 mass, float fuge, float versatz) {
	vec2 z = p/mass;
	vec2 fw = max(fwidth(z),vec2(0.0005));
	z.x += versatz*floor(z.y);
	vec2 f = fract(z);
	vec2 rand = min(f,1.0-f)*mass;
	vec2 weich = fw*mass;
	vec2 stein = smoothstep(vec2(fuge*0.5)-weich*0.5,vec2(fuge*0.5+0.004)+weich*0.5,rand);
	float fein = 1.0-smoothstep(0.25,0.75,max(fw.x,fw.y));
	vec2 fase = (1.0-smoothstep(0.0,0.012,rand-fuge*0.5))*sign(f-0.5)*fein;
	return vec4(mix(0.86,stein.x*stein.y,fein),mix(0.5,hash21(floor(z)+3.0),fein),fase);
}

// Kanaldeckel und Schaechte: x Deckung, y Muster.
vec2 deckel(vec2 p, float radius) {
	float r = length(p);
	float fw = max(fwidth(r),0.0005);
	float innen = 1.0-smoothstep(radius-fw,radius+fw,r);
	vec2 n = abs(fract(p/0.075)-0.5);
	float noppen = smoothstep(0.17,0.24,max(n.x,n.y));
	noppen = mix(0.6,noppen,1.0-smoothstep(0.02,0.06,fw));
	float ring = smoothstep(radius*0.80-fw,radius*0.80+fw,r)*(1.0-smoothstep(radius*0.86-fw,radius*0.86+fw,r));
	return vec2(innen,noppen*(1.0-0.65*ring));
}

bool gassenbelag(vec2 p, float abstand, inout vec3 c, inout float rau, inout vec3 feinrelief) {
	vec2 uv = (p-GASSE_ECKE)/GASSE_MASS;
	if (any(lessThan(uv,vec2(0.002))) || any(greaterThan(uv,vec2(0.998)))) { return false; }
	vec4 g = textureLod(gassenkarte,uv,0.0);
	// Am Anfang und Ende mischt das Feld mit leeren Zellen: gerade abschneiden.
	if (g.b>3.2 || g.r<1.0 || g.r>GASSE_LAENGE-1.0) { return false; }
	// Richtungen quer und laengs aus dem Feld selbst.
	vec2 quer = vec2(textureLod(gassenkarte,uv+vec2(GASSE_RASTER/GASSE_MASS.x,0.0),0.0).g-g.g,
			textureLod(gassenkarte,uv+vec2(0.0,GASSE_RASTER/GASSE_MASS.y),0.0).g-g.g);
	quer = dot(quer,quer)>0.0004 && dot(quer,quer)<0.4 ? normalize(quer) : vec2(1.0,0.0);
	vec2 laengs = vec2(quer.y,-quer.x);
	float s = g.r;
	float nah = 1.0-smoothstep(20.0,75.0,abstand);
	float px = max(fwidth(g.b),0.001);
	float schmutz = rauschen(p*0.23);
	float fleck = rauschen(p*1.9+4.0);
	vec2 neigung = vec2(0.0);
	feinrelief = vec3(0.0);
	rau = 0.86;
	// --- Fahrbahn: graubeiges Granitgrosspflaster, in den Radspuren glatt gefahren
	vec4 karte = texture(reihenkarte,vec2(g.g,s)/3.3);
	float spur = exp(-pow((abs(g.g)-0.78)/0.38,2.0));
	vec3 fahrbahn = vec3(0.300,0.281,0.245)*(0.62+0.38*karte.b/0.46)*(0.84+0.28*schmutz);
	fahrbahn *= 1.0+0.10*spur;
	fahrbahn = mix(fahrbahn,vec3(0.070,0.068,0.046),(1.0-karte.a)*(0.30+0.35*smoothstep(0.45,0.75,schmutz)));
	vec2 k = (karte.rg*2.0-1.0)*KARTENGEFAELLE*1.25;
	// --- Rinne: eine Reihe laengs gelegter Platten vor dem Bord
	vec4 rinne = verband(vec2(s,g.b+0.30),vec2(0.42,0.30),0.010,0.0);
	vec3 rinnstein = vec3(0.318,0.305,0.278)*(0.80+0.30*rinne.y)*(0.42+0.58*rinne.x)*(0.80+0.30*fleck);
	float in_rinne = smoothstep(-0.30-px*0.5,-0.30+px*0.5,g.b);
	c = mix(fahrbahn,rinnstein,in_rinne);
	neigung = mix(k,rinne.zw*0.5,in_rinne);
	rau = mix(mix(0.92,0.66,karte.a*(0.5+0.5*spur)),0.80,in_rinne);
	// --- Granitbord, Stoesse alle 1,1 m, zur Fahrbahn gerundete dunkle Kante
	float bord = smoothstep(-px*0.5,px*0.5,g.b);
	float stoss = abs(fract(s/1.1)-0.5)*1.1;
	float ps = max(fwidth(s),0.001);
	vec3 granit = vec3(0.385,0.374,0.348)*(0.82+0.22*hash21(vec2(floor(s/1.1+0.5),7.0))+0.14*(wert(p*46.0)-0.5)*nah)*(0.86+0.22*fleck);
	granit *= 1.0-0.55*smoothstep(0.55-0.007-ps*0.5,0.55-0.002,stoss)*min(1.0,0.014/ps);
	granit *= mix(0.50,1.0,smoothstep(0.0,0.045+px*0.5,g.b));
	c = mix(c,granit,bord);
	neigung = mix(neigung,vec2(-sign(g.g)*0.75*(1.0-smoothstep(0.0,0.05,g.b)),0.0),bord);
	rau = mix(rau,0.74,bord);
	// --- Gehweg: Klinker im Laeuferverband, zur Hauswand Moos, Gras und Staub
	float gehweg = smoothstep(BORD-px*0.5,BORD+px*0.5,g.b);
	vec4 ziegel = verband(vec2(s,g.b-BORD),vec2(0.205,0.105),0.006,0.5);
	vec3 klinker = mix(vec3(0.185,0.098,0.078),vec3(0.300,0.165,0.128),ziegel.y);
	klinker = mix(klinker,vec3(0.235,0.190,0.165),0.30+0.30*schmutz);
	klinker *= 0.86+0.26*fleck;
	klinker = mix(vec3(0.110,0.100,0.084),klinker,ziegel.x);
	float saum = (1.0-smoothstep(0.04,0.42,g.a+0.22*(fleck-0.5)))*step(-0.5,g.a);
	klinker = mix(klinker,vec3(0.088,0.094,0.050),saum*(0.35+0.45*smoothstep(0.40,0.62,schmutz)));
	c = mix(c,klinker,gehweg);
	neigung = mix(neigung,vec2(ziegel.w*sign(g.g),ziegel.z)*0.55,gehweg);
	rau = mix(rau,0.84,gehweg);
	// Querlaufende Granitzeile an beiden Enden.
	float zeile = 1.0-smoothstep(0.22-ps*0.5,0.22+ps*0.5,min(s-1.0,GASSE_LAENGE-1.0-s));
	float zs = abs(fract(g.g/0.8)-0.5);
	c = mix(c,vec3(0.36,0.35,0.325)*(0.84+0.24*fleck)*(1.0-0.5*smoothstep(0.488,0.496,zs)),zeile);
	neigung *= 1.0-zeile;
	// --- Schaechte: runde Deckel in der Fahrbahn, Einlaeufe in der Rinne
	float feld = floor(s/27.0);
	vec2 ort = vec2((hash21(vec2(feld,1.0))-0.5)*1.6,(feld+0.25+0.5*hash21(vec2(feld,2.0)))*27.0);
	vec2 d = deckel(vec2(g.g,s)-ort,0.33);
	c = mix(c,vec3(0.128,0.082,0.060)*(0.55+0.60*d.y)*(0.8+0.4*fleck),d.x);
	rau = mix(rau,0.58,d.x);
	vec2 e = vec2(g.b+0.16,mod(s+(g.g>0.0 ? 0.0 : 9.0),18.0)-9.0);
	vec2 fe = max(fwidth(e),vec2(0.001));
	float einlauf = smoothstep(0.15+fe.x*0.5,0.15-fe.x*0.5,abs(e.x))*smoothstep(0.23+fe.y*0.5,0.23-fe.y*0.5,abs(e.y))*(1.0-smoothstep(0.3,0.6,fe.y));
	float schlitz = mix(0.5,smoothstep(0.25,0.32,abs(fract(e.y/0.052)-0.5)),1.0-smoothstep(0.012,0.04,fe.y));
	schlitz = max(schlitz,step(0.125,abs(e.x)));
	c = mix(c,mix(vec3(0.012),vec3(0.105,0.098,0.090),schlitz),einlauf);
	rau = mix(rau,0.60,einlauf);
	neigung *= (1.0-0.8*max(d.x,einlauf))*nah;
	feinrelief = -vec3(quer.x*neigung.x+laengs.x*neigung.y,0.0,quer.y*neigung.x+laengs.y*neigung.y);
	return true;
}

// Hauptplatz: zwei helle Granitsteine je Quadrat mit um 90 Grad
// gedrehter Nachbargruppe. Fugen laufen nur bis zur nächsten Gruppe.
void flechtpflaster(vec2 p, float abstand, inout vec3 c, inout float rau, inout vec3 relief) {
	vec2 x = vec2(0.97,0.24), y = vec2(-0.24,0.97);
	vec2 uv = vec2(dot(p,x),dot(p,y));
	vec2 feld = floor(uv/0.36);
	bool quer = mod(feld.x+feld.y,2.0)>0.5;
	vec2 f = (fract(uv/0.36)-0.5)*0.36;
	vec2 k = quer ? f.yx : f;
	float px = max(length(fwidth(uv))*0.46,0.0007);
	vec2 rand = vec2(0.18-abs(k.x),min(0.18-abs(k.y),abs(k.y)));
	float nah = (1.0-smoothstep(0.025,0.105,px))*(1.0-smoothstep(23.0,66.0,abstand));
	float stein = hash21(feld*2.0+vec2(step(0.0,k.y),0.0));
	float fuge = (1.0-smoothstep(0.0025-px,0.0055+px,min(rand.x,rand.y)))*nah;
	vec2 bevel = (1.0-smoothstep(vec2(0.002),vec2(0.009),rand))*sign(vec2(k.x,k.y-0.09*sign(k.y)));
	vec2 g = quer ? bevel.yx : bevel;
	float korn = (wert(p*118.0)-0.5)*(1.0-smoothstep(0.002,0.014,px));
	c = vec3(0.306,0.298,0.278)*(0.91+0.16*rauschen(p*0.26)+0.21*(stein-0.5)*nah+0.29*korn-0.49*fuge);
	c += vec3(0.011,0.002,-0.009)*nah*(hash21(feld+19.0)-0.5);
	rau = 0.80+0.10*fuge-0.07*nah*(stein-0.5);
	relief = vec3(x.x*g.x+y.x*g.y,0.0,x.y*g.x+y.y*g.y)*0.28*nah;
}

// Die steile Gasse läuft bis an den Platz. Messpunkte in Weltmetern
// verbinden die Turmachse mit der bestehenden Gassenkarte ab Haus 1.
void torweg(vec2 p, float abstand, inout vec3 c, inout float rau, inout vec3 relief) {
	if (p.x<14.0 || p.x>84.0 || p.y< -31.0 || p.y>4.0) { return; }
	vec2 x = vec2(0.9265,0.3763), y = vec2(-0.3763,0.9265);
	vec2 q = p-vec2(49.74,-18.59);
	float s = dot(q,x);
	float bogen = 1.0-smoothstep(-32.8,-6.8,s);
	float d = dot(q,y)-8.06*bogen-0.31*max(0.0,s-21.1);
	// Ab der Abzweigung begleiten die Muldensteine den sanften Knick.
	float abzweig = smoothstep(13.0,26.0,s);
	float breit = smoothstep(4.0,20.0,abs(s));
	float halbe = 1.57+breit*0.85-0.26*abzweig;
	float rand = abs(d)-halbe;
	float px = max(0.002,0.5*length(fwidth(p)));
	float innen = smoothstep(-34.0,-29.0,s)*(1.0-smoothstep(31.5,35.0,s))*(1.0-smoothstep(0.21-px,0.21+px,rand));
	if (innen<=0.0) { return; }
	float spur = 1.0-smoothstep(0.11,0.54,abs(abs(d)-0.79));
	float wolke = rauschen(p*0.63);
	vec4 reihe = texture(reihenkarte,vec2(d,s)/3.35);
	vec3 grund = vec3(0.203,0.200,0.183)*(0.87+0.26*wolke)*(0.44+0.56*reihe.b/0.46);
	grund *= 0.95+0.11*spur+0.32*smoothstep(7.0,24.0,s);
	vec4 mulde = verband(vec2(s,rand),vec2(0.42,0.21),0.008,0.0);
	float rinne = smoothstep(-px,px,rand);
	vec3 r = vec3(0.074,0.075,0.073)*(0.85+0.30*mulde.y)*(0.6+0.4*mulde.x);
	c = mix(c,mix(grund,r,rinne),innen);
	rau = mix(rau,mix(0.88-0.22*reihe.a*spur,0.73,rinne),innen);
	vec2 g = mix((reihe.rg*2.0-1.0)*KARTENGEFAELLE,mulde.wz*0.28,rinne);
	relief = mix(relief,-vec3(y.x*g.x+x.x*g.y,0.0,y.y*g.x+x.y*g.y)*(1.0-smoothstep(22.0,72.0,abstand)),innen);
}

// Die Fahrbahn hebt sich durch Muldensteine aus Anthrazit ab.
const vec2 WECHSELKANTE[19] = vec2[19](vec2(35.00,-17.50),vec2(33.94,-19.41),vec2(32.60,-21.40),vec2(30.90,-23.31),vec2(28.80,-25.00),vec2(26.14,-26.34),
		vec2(23.20,-27.20),vec2(20.20,-27.34),vec2(17.20,-26.90),vec2(14.41,-25.84),vec2(11.60,-24.40),vec2(8.61,-22.69),
		vec2(5.40,-21.00),vec2(1.88,-19.63),vec2(-2.00,-18.60),vec2(-6.28,-18.05),vec2(-11.00,-18.00),vec2(-16.81,-18.71),
		vec2(-22.00,-19.60));
const vec2 BRUNNENMITTE = vec2(0.3,-5.2);

void platzdetails(vec2 p, float abstand, inout vec3 c, inout float rau, inout vec3 feinrelief) {
	float fleck = rauschen(p*1.7+2.0);
	float px = max(max(fwidth(p.x),fwidth(p.y)),0.001);
	// Kiesel um den Marienbrunnen, gefasst von einer breiten Granitstufe.
	float r = length((p-BRUNNENMITTE)/vec2(1.0,0.92));
	if (r<8.0) {
		vec4 karte = texture(bogenkarte,p/2.35);
		vec3 kiesel = vec3(0.262,0.236,0.192)*(0.45+0.55*karte.b/0.41)*(0.82+0.34*fleck);
		kiesel = mix(kiesel,vec3(0.085,0.082,0.055),(1.0-karte.a)*0.45);
		float innen = 1.0-smoothstep(7.2-px*0.5,7.2+px*0.5,r);
		float ring = 1.0-smoothstep(7.62-px*0.5,7.62+px*0.5,r);
		float winkel = atan(p.y-BRUNNENMITTE.y,p.x-BRUNNENMITTE.x)*32.0/6.28318;
		float stoss = abs(fract(winkel)-0.5);
		vec3 stufe = vec3(0.262,0.250,0.232)*(0.85+0.24*fleck);
		stufe *= 1.0-0.5*smoothstep(0.494-px*0.35,0.498,stoss)*min(1.0,0.02/px);
		stufe *= mix(0.45,1.0,smoothstep(0.0,0.05,7.62-r));
		vec2 g = (karte.rg*2.0-1.0)*KARTENGEFAELLE*1.5*(1.0-smoothstep(20.0,70.0,abstand));
		c = mix(mix(c,stufe,ring),kiesel,innen);
		feinrelief = mix(feinrelief*(1.0-ring),-vec3(g.x,0.0,g.y),innen);
		rau = mix(rau,0.86,ring);
	}
	// Entwaesserungsrinne vor der Westzeile, mit Gusseisenrosten.
	float x = p.x+33.2-0.022*p.y;
	if (abs(x)<0.3 && p.y>-44.0 && p.y<32.0) {
		float rinne = 1.0-smoothstep(0.13-px*0.5,0.13+px*0.5,abs(x));
		float stab = mix(0.5,smoothstep(0.24,0.32,abs(fract(p.y/0.06)-0.5)),1.0-smoothstep(0.012,0.05,px));
		stab = max(stab,step(0.10,abs(x)));
		c = mix(c,mix(vec3(0.02),vec3(0.122,0.086,0.066),stab),rinne);
		rau = mix(rau,0.62,rinne);
		feinrelief *= 1.0-rinne;
	}
	if (p.x>-22.0 && p.x<36.0 && p.y>-29.0 && p.y<-15.0) {
		float nah = 1e6, lauf = 0.0, ort = 0.0;
		for (int i=0; i<18; i++) {
			vec2 a = WECHSELKANTE[i], b = WECHSELKANTE[i+1]-a;
			float l = length(b);
			float t = clamp(dot(p-a,b)/(l*l),0.0,1.0);
			float d = length(p-a-b*t);
			if (d<nah) { nah = d; ort = lauf+t*l; }
			lauf += l;
		}
		float kante = (1.0-smoothstep(0.11-px*0.5,0.11+px*0.5,nah))*(1.0-smoothstep(15.0,18.3,p.x));
		if (kante>0.0) {
			float w = ort/1.0;
			float stoss = smoothstep(0.46,0.50,abs(fract(w*2.0)-0.5))*(1.0-smoothstep(0.01,0.08,px));
			vec3 stein = vec3(0.079,0.082,0.085)*(0.81+0.30*fleck-0.33*stoss);
			c = mix(c,stein,kante);
			rau = mix(rau,0.72,kante);
			feinrelief *= 1.0-kante;
		}
	}
	// Schachtdeckel, locker verteilt.
	vec2 zelle = floor(p/17.0);
	vec2 ort = (zelle+0.22+0.56*vec2(hash21(zelle+31.0),hash21(zelle+57.0)))*17.0;
	if (hash21(zelle+11.0)>0.35 && distance(p,ort)<0.6) {
		vec2 d = deckel(p-ort,0.33);
		c = mix(c,vec3(0.110,0.088,0.074)*(0.55+0.60*d.y),d.x);
		rau = mix(rau,0.58,d.x);
		feinrelief *= 1.0-d.x;
	}
}
