// Blick durch ein Ladenfenster. Waren, Regale und Rückwand liegen in drei Ebenen.
float ladenzufall(vec2 p) {
	vec3 h=fract(p.xyx*vec3(0.1031,0.0973,0.1099));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}
void ladenraum(vec2 fenster_uv, vec2 blickversatz, float sorte, float nachtanteil,
		out vec3 ladenfarbe, out vec3 ladenlicht) {
	vec2 blick = clamp(blickversatz,vec2(-2.8),vec2(2.8));
	vec2 rueckwand = fenster_uv - blick*vec2(0.34,0.48);
	vec2 regal = fenster_uv - blick*vec2(0.18,0.27);
	vec2 vitrine = fenster_uv - blick*vec2(0.075,0.11);
	vec3 wand = mix(vec3(0.26,0.22,0.15),vec3(0.27,0.34,0.32),sorte);
	float innen = smoothstep(-0.35,0.10,rueckwand.x)*(1.0-smoothstep(0.90,1.35,rueckwand.x));
	vec3 c = wand*mix(0.49,0.85,innen);
	float decke = smoothstep(0.83,0.88,rueckwand.y);
	c = mix(c,vec3(0.44,0.43,0.36),decke);
	float leiste = smoothstep(0.88,0.893,rueckwand.y)*(1.0-smoothstep(0.903,0.916,rueckwand.y));
	leiste *= innen;
	float regalhoehe = sorte<0.31 ? 0.43 : (sorte<0.64 ? 0.64 : 0.76);
	float rand = 0.045 + 0.14*sorte;
	float regalfeld = smoothstep(rand-0.02,rand,regal.x)*(1.0-smoothstep(0.98-rand,1.0-rand,regal.x))
		*smoothstep(0.08,0.11,regal.y)*(1.0-smoothstep(regalhoehe-0.03,regalhoehe,regal.y));
	vec2 raster = vec2(regal.x*mix(8.0,13.0,sorte), (regal.y-0.09)*4.8);
	float typ = ladenzufall(floor(raster)+sorte*83.0);
	vec2 f=fract(raster);
	float aa=clamp(max(fwidth(raster.x),fwidth(raster.y)),0.028,0.25);
	float breite=mix(0.28,0.44,typ);
	float h=mix(0.42,0.90,typ);
	if (sorte>0.65) { breite*=mix(1.0,0.46,smoothstep(h*0.58,h*0.81,f.y)); }
	float packung=(1.0-smoothstep(breite-aa,breite+aa,abs(f.x-0.5)))*
		(1.0-smoothstep(h-aa,h+aa,f.y));
	vec3 packfarbe=mix(vec3(0.38,0.15,0.082), vec3(0.54,0.40,0.22),typ);
	if (typ>0.58) {packfarbe=mix(vec3(0.18,0.32,0.24),vec3(0.26,0.37,0.45),typ);}
	float etikett=smoothstep(h*0.19,h*0.26,f.y)*(1.0-smoothstep(h*0.52,h*0.59,f.y));
	packfarbe=mix(packfarbe,vec3(0.67,0.61,0.47),etikett*0.57);
	c=mix(c,packfarbe*0.77,packung*regalfeld);
	float brett=1.0-smoothstep(0.025,0.065+aa,f.y);
	c=mix(c,vec3(0.27,0.23,0.18),regalfeld*brett);
	// Ein Tisch oder eine Auslage steht nahe der Scheibe, mit freier Sicht darüber.
	float tisch=(1.0-smoothstep(0.15,0.17,vitrine.y))*smoothstep(0.11,0.15,vitrine.x)
		*(1.0-smoothstep(0.84,0.88,vitrine.x));
	c=mix(c,vec3(0.23,0.15,0.084),tisch);
	if (sorte>=0.15 && sorte<0.30) {
		// Aufgeständerte Obstkisten haben geneigte Ware und schmale Holzfronten,
		// darüber bleibt der Blick durch den Laden frei.
		vec2 kiste = vec2(vitrine.x*3.3, (vitrine.y-0.14)*6.1);
		float feld = fract(kiste.x);
		float gruppe = smoothstep(0.04,0.08,feld)*(1.0-smoothstep(0.91,0.95,feld));
		float obst = smoothstep(0.13,0.19,kiste.y)*(1.0-smoothstep(0.67,0.83,kiste.y));
		float schale = ladenzufall(vec2(floor(kiste.x),floor(sorte*31.0)));
		vec2 frucht = fract(vec2(kiste.x*9.0,kiste.y*2.5))-0.5;
		float apfel = 1.0-smoothstep(0.26,0.50,length(frucht));
		vec3 sorte_obst = mix(vec3(0.26,0.35,0.072),vec3(0.53,0.19,0.055),schale);
		c=mix(c,mix(vec3(0.145,0.093,0.049),sorte_obst,apfel),obst*gruppe);
		float kante = 1.0-smoothstep(0.055,0.13,abs(kiste.y-0.16));
		c=mix(c,vec3(0.34,0.245,0.135),gruppe*kante);
	} else if (sorte>=0.64 && sorte<=0.83) {
		// Senkrechte Kühlschrankprofile und Lichtleisten stehen vor den Waren.
		float tuer = abs(fract((regal.x+0.13)*3.0)-0.5);
		float pfosten = 1.0-smoothstep(0.02,0.034+fwidth(regal.x),tuer);
		float kabinet = smoothstep(0.04,0.065,regal.y)*(1.0-smoothstep(0.79,0.82,regal.y));
		c=mix(c,vec3(0.080,0.115,0.117),pfosten*kabinet);
		float griff = pfosten*smoothstep(0.30,0.33,regal.y)*(1.0-smoothstep(0.50,0.53,regal.y));
		c=mix(c,vec3(0.50,0.51,0.48),griff);
	}
	// Ein eigener Aufbau pro Scheibe. Die Ebenen verschieben sich beim Vorbeigehen.
	float variante = fract(sorte*79.31);
	vec3 holzton = mix(vec3(0.078,0.034,0.018),vec3(0.32,0.166,0.076),variante);
	float weich = clamp(fwidth(vitrine.x),0.002,0.021);
	if (sorte>=0.30 && sorte<0.46) {
		// Buchladen mit unterschiedlich hohen Reihen und vergoldeten Ruecken.
		vec2 buch = (regal-vec2(0.0,0.13))*vec2(21.0+floor(variante*9.0),5.4);
		vec2 lokal = fract(buch);
		float band = ladenzufall(floor(buch)+variante);
		float buchhoehe = 0.54+0.38*band;
		float rille = smoothstep(0.0,0.14,lokal.x)*(1.0-smoothstep(0.90,1.0,lokal.x));
		vec3 einband = mix(vec3(0.04,0.17,0.18),vec3(0.55,0.10,0.035),band);
		if (band>0.72) { einband = mix(vec3(0.65,0.44,0.18),vec3(0.94,0.8,0.60),band); }
		einband = mix(einband,vec3(0.94,0.69,0.31),step(abs(lokal.y-buchhoehe*0.78),0.039));
		vec3 fach = mix(vec3(0.036,0.018,0.014),einband*rille,step(lokal.y,buchhoehe));
		fach = mix(fach,holzton,step(lokal.y,0.10));
		c = mix(c,fach,step(0.0,buch.y)*step(buch.y,3.0)*step(abs(regal.x-0.5),0.49));
	} else if (sorte>=0.46 && sorte<0.64) {
		// Galerie mit wechselnden Druckformaten, Sonnen und gestaffelten Bergketten.
		float anzahl = 1.0+floor(variante*3.0);
		vec2 kunst = vec2(fract(rueckwand.x*anzahl),rueckwand.y);
		float motiv = ladenzufall(vec2(floor(rueckwand.x*anzahl),variante));
		float d = max(abs(kunst.x-0.5)*0.53,abs(kunst.y-0.49)*mix(0.72,1.17,variante));
		vec3 druck = mix(vec3(0.13,0.38,0.53),vec3(0.93,0.52,0.26),motiv);
		vec2 sonne = (kunst-vec2(0.28+motiv*0.39,0.562))*vec2(1.34/anzahl,1.0);
		druck = mix(druck,vec3(1.0,0.84,0.49),1.0-smoothstep(0.038,0.044,length(sonne)));
		float kamm = abs(kunst.x-0.21-motiv*0.54)*0.27+kunst.y;
		druck = mix(druck,vec3(0.08,0.21,0.235),1.0-smoothstep(0.55,0.55+weich,kamm));
		druck = mix(druck,holzton,1.0-smoothstep(0.46,0.46+weich,kunst.y+kunst.x*0.11));
		c = mix(vec3(0.69,0.60,0.45),holzton,1.0-smoothstep(0.20,0.20+weich,d));
		c = mix(c,vec3(0.92,0.84,0.69),1.0-smoothstep(0.186,0.186+weich,d));
		c = mix(c,druck,1.0-smoothstep(0.151,0.151+weich,d));
		c = mix(c,holzton,tisch);
	} else if (sorte<0.15 || sorte>0.83) {
		// Keramik auf einem gestuften Podest, teils mit Bluetenzweigen.
		float reihe = vitrine.x*(3.0+floor(variante*4.0));
		float art = ladenzufall(vec2(floor(reihe),sorte));
		float fuss = 0.195+0.087*art;
		float hoehe = 0.14+0.16*art;
		float y = (vitrine.y-fuss)/hoehe;
		float x = fract(reihe)-0.5;
		float bauch = 0.123+0.22*(1.0-smoothstep(0.0,0.46,abs(y-0.34)));
		float kontur = max((abs(x)-bauch)*0.21,max(-y,y-1.0)*hoehe);
		vec3 glasur = mix(vec3(0.025,0.24,0.214),vec3(0.72,0.30,0.11),art);
		glasur *= 1.12-x*0.69+0.71*(1.0-smoothstep(0.0,0.045,abs(x+0.14)));
		glasur = mix(glasur,vec3(0.86,0.73,0.49),step(abs(y-0.23),0.045));
		c = wand*(0.47+0.41*innen);
		if (sorte<0.15) {
			vec2 ast = vec2(x*0.21,vitrine.y-fuss-hoehe);
			float stiel = abs(ast.x-0.27*ast.y);
			c = mix(c,vec3(0.046,0.13,0.023),step(abs(ast.y-0.052),0.053)*(1.0-smoothstep(0.002,0.002+weich,stiel)));
			vec2 knospe = ast-vec2(0.027,0.103);
			float blatt = length(knospe)+0.008*cos(5.0*atan(knospe.y,knospe.x));
			c = mix(c,vec3(0.91,0.10+0.64*art,0.16),1.0-smoothstep(0.032,0.032+weich,blatt));
			c = mix(c,vec3(0.96,0.63,0.13),step(length(knospe),0.013));
		}
		c = mix(c,glasur,1.0-smoothstep(-weich,weich,kontur));
		c = mix(c,holzton*(0.64+0.36*art),step(vitrine.y,fuss));
		c = mix(c,vec3(0.63,0.47,0.28),step(abs(vitrine.y-fuss),0.007));
	}
	// Pendelleuchten ueber dem Verkaufstisch, mit sichtbarer Unterkante.
	vec2 lampe = vec2(fract(regal.x*(2.0+floor(variante*3.0)))-0.5,regal.y-0.73-0.06*variante);
	float schirm = max(abs(lampe.x)*0.37+lampe.y*0.5-0.063,abs(lampe.y)-0.039);
	float kabel = max(abs(lampe.x)-0.007,0.036-lampe.y);
	float deckung = 1.0-smoothstep(0.0,0.009+aa*0.08,min(schirm,kabel));
	float birne = (1.0-smoothstep(0.016,0.029,length(vec2(lampe.x*0.38,lampe.y+0.04))))*innen;
	if (sorte<0.65) {
		c = mix(c,vec3(0.20,0.105,0.046),deckung*innen);
		c += vec3(1.0,0.74,0.36)*birne;
		leiste += birne;
	}
	float frontal=inversesqrt(1.0+dot(blickversatz,blickversatz));
	float reflex=0.18+0.42*pow(1.0-frontal,2.0);
	vec3 spiegel=mix(vec3(0.092,0.14,0.126),vec3(0.34,0.43,0.48),smoothstep(-0.12,0.54,-blickversatz.y));
	// Spiegelbild einer stilisierten gegenueberliegenden Hauszeile.
	vec2 gegen = fenster_uv-blick*vec2(2.9,4.0);
	float hauskante = 1.55+0.84*ladenzufall(vec2(floor(gegen.x/3.0),sorte));
	vec2 scheibe = abs(fract(gegen*vec2(1.0,0.78))-0.5);
	float rastermaske = (1.0-smoothstep(0.16,0.21,scheibe.x))*(1.0-smoothstep(0.23,0.27,scheibe.y));
	float spiegelwand = smoothstep(-0.62,-0.26,gegen.y)*(1.0-smoothstep(hauskante-0.08,hauskante,gegen.y));
	float schaerfe = 1.0-smoothstep(0.08,0.4,max(fwidth(gegen.x),fwidth(gegen.y)));
	spiegel = mix(spiegel,vec3(0.39,0.37,0.31)*(1.0-0.69*rastermaske),spiegelwand*schaerfe);
	reflex *= 1.0-0.64*nachtanteil;
	float sturz = smoothstep(0.69,1.0,fenster_uv.y);
	ladenfarbe=mix(c*0.82,spiegel*0.68,reflex)*(1.0-0.20*sturz);
	ladenlicht=(c*vec3(0.94,0.78,0.56)*(0.055+0.43*nachtanteil)+leiste*vec3(0.72,0.67,0.49))
		*(1.0-reflex);
}
