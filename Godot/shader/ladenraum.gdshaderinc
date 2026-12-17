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
	if (sorte<0.31) {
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
	} else if (sorte>0.67) {
		// Senkrechte Kühlschrankprofile und Lichtleisten stehen vor den Waren.
		float tuer = abs(fract((regal.x+0.13)*3.0)-0.5);
		float pfosten = 1.0-smoothstep(0.02,0.034+fwidth(regal.x),tuer);
		float kabinet = smoothstep(0.04,0.065,regal.y)*(1.0-smoothstep(0.79,0.82,regal.y));
		c=mix(c,vec3(0.080,0.115,0.117),pfosten*kabinet);
		float griff = pfosten*smoothstep(0.30,0.33,regal.y)*(1.0-smoothstep(0.50,0.53,regal.y));
		c=mix(c,vec3(0.50,0.51,0.48),griff);
	}
	// Die Galerie hat keine Warenregale. Zwei gerahmte Landschaftsdrucke
	// haengen an der Rueckwand, davor steht eine niedrige Eichenkonsole.
	if (sorte>=0.4 && sorte<0.62) {
		vec2 kunst = vec2(fract(rueckwand.x*2.0),rueckwand.y);
		vec2 delta = abs(kunst-vec2(0.5,0.54));
		float distanz = max(delta.x*0.62,delta.y);
		float weich = clamp(fwidth(distanz),0.004,0.045);
		vec3 druck = mix(vec3(0.26,0.48,0.53),vec3(0.95,0.65,0.31),step(0.5,rueckwand.x));
		float berg = abs(kunst.x-0.47)*0.34 + kunst.y;
		druck = mix(druck,vec3(0.09,0.19,0.21),1.0-smoothstep(0.59,0.59+weich,berg));
		druck = mix(druck,vec3(0.55,0.20,0.10),1.0-smoothstep(0.47,0.47+weich,kunst.y+kunst.x*0.06));
		c = mix(vec3(0.065,0.043,0.027),vec3(0.65,0.56,0.43),smoothstep(0.21,0.21+weich,distanz));
		c = mix(c,vec3(0.85,0.77,0.57),1.0-smoothstep(0.182,0.182+weich,distanz));
		c = mix(c,druck,1.0-smoothstep(0.139,0.139+weich,distanz));
		c = mix(c,vec3(0.26,0.13,0.061),tisch);
	}
	// Pendelleuchten ueber dem Verkaufstisch, mit sichtbarer Unterkante.
	vec2 lampe = vec2(fract(regal.x*3.0)-0.5,regal.y-0.72);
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
	float sturz = smoothstep(0.69,1.0,fenster_uv.y);
	ladenfarbe=mix(c*0.82,spiegel*0.68,reflex)*(1.0-0.20*sturz);
	ladenlicht=(c*vec3(0.94,0.78,0.56)*(0.055+0.43*nachtanteil)+leiste*vec3(0.72,0.67,0.49))
		*(1.0-reflex);
}
