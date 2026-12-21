shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
global uniform vec4 sonnenwind;
global uniform float naesse;
uniform bool birke;
uniform sampler2D zweig : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 kronenmitte;
uniform float kronenhoehe;
uniform bool nadeln = false;
varying float hoehe;
varying float individueller_ton;
varying vec3 blattnormale;
varying float lichtung;
varying flat float laubbaum;

void vertex() {
	hoehe = clamp((VERTEX.y - kronenmitte.y) / kronenhoehe + 0.52,0.0,1.0);
	vec3 stamm = MODEL_MATRIX[3].xyz;
	individueller_ton = fract(dot(fract(stamm.xz*vec2(0.1031,0.0973)),vec2(19.19,37.21)));
	vec3 arm = (VERTEX - kronenmitte) / kronenhoehe;
	arm.y = arm.y*0.60+0.26;
	vec3 radial = normalize(arm+vec3(0.0001));
	// Nach Wuchshöhe gewichten, damit auch außerhalb der Vorstadt
	// Laubbäume variieren, niedrige Sträucher aber kompakt bleiben.
	float h = length(MODEL_MATRIX[1].xyz)*kronenhoehe;
	laubbaum = nadeln ? 0.0 : smoothstep(2.0,4.3,h);
	lichtung = 0.0;
	if (!nadeln && laubbaum < 1.0) {
		// Auch niedrige Sträucher erhalten eine eigene, unregelmäßige Kontur.
		float busch = (1.0-laubbaum)*smoothstep(0.05,0.63,hoehe);
		float trieb = sin(arm.x*12.0+individueller_ton*11.0)*cos(arm.z*9.0+arm.y*3.0);
		VERTEX += radial*kronenhoehe*busch*(0.065*trieb+0.04*individueller_ton);
		VERTEX.y += busch*kronenhoehe*(individueller_ton-0.5)*0.16;
	}
	if (laubbaum>0.0) {
		vec3 gruppe = VERTEX*2.81+individueller_ton*21.0;
		lichtung = dot(sin(gruppe+sin(gruppe.yzx)),vec3(0.38,0.31,0.31));
		// Wuchs am ganzen Seitenast. Zu starke lokale Verschiebungen
		// ziehen einzelne Zweige zu langen Streifen oder lösen sie vom Ast.
		float form = fract(individueller_ton*5.73)-0.5;
		float ast = sin(arm.x*8.0+arm.y*4.0+form*9.0)*sin(arm.z*8.0-arm.y*4.0);
		lichtung = 0.76*lichtung+0.51*ast;
		float seite = smoothstep(0.05,0.33,length(arm.xz));
		float wuchs = kronenhoehe*laubbaum*(birke ? 0.32 : 1.0);
		vec2 zug = vec2(sin(individueller_ton*17.0),cos(individueller_ton*23.0));
		VERTEX.xz += wuchs*(zug*0.047*hoehe*hoehe + radial.xz*seite*(0.045*ast+0.09*form));
		VERTEX.y += wuchs*seite*(0.037*ast+0.048*form-0.016);
		radial = normalize(radial+laubbaum*0.35*sin(gruppe.zxy));
	}
	// Beidseitige Blattkarten behalten die weiche Außenrichtung auch auf der Rückseite.
	blattnormale = normalize(MODELVIEW_NORMAL_MATRIX * radial);
	// Die Böe wandert durch den Straßenzug, Zweigspitzen schwingen nach.
	float boe = sin(dot(stamm.xz,vec2(0.19,0.11))-TIME*1.15)*sonnenwind.w;
	float zeit = TIME*1.45+individueller_ton*6.283;
	VERTEX.xz += vec2(0.010,0.006)*boe*hoehe*hoehe*kronenhoehe*laubbaum;
	float wind = sin(zeit+VERTEX.y*0.83+laubbaum*(VERTEX.x*0.84+lichtung))+0.34*sin(zeit*1.87+VERTEX.z*1.6);
	VERTEX.xz += vec2(0.020,0.011)*(1.0+laubbaum*0.77)*wind*sonnenwind.w*hoehe*hoehe*(nadeln ? 0.54 : 1.0);
}

void fragment() {
	// Jede Karte behält ihren Zweig über alle Entfernungen. Die Schwelle
	// berücksichtigt die niedrigere Abdeckung von Nadeln in kleinen Mipmaps.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	// Vier kurze Triebe statt eines übergroßen Zweigs auf den breiten
	// Laubkarten. Explizite Ableitungen halten den Maßstab an UV-Nähten.
	vec4 blatt = nadeln ? textureGrad(zweig,UV,dx,dy)
			: textureGrad(zweig,fract(UV*2.0),dx*2.0,dy*2.0);
	float pixel = max(length(dx),length(dy))*1024.0;
	float fern = smoothstep(3.0,22.0,pixel);
	float luecke = laubbaum*smoothstep(-0.06,0.76,-lichtung+individueller_ton*0.14);
	// Kameranahe Zweige öffnen die Sicht auf die Spielfigur.
	ALPHA = blatt.a * smoothstep(0.65, 2.85, length(VERTEX));
	ALPHA_SCISSOR_THRESHOLD = nadeln ? mix(0.47,0.157,fern) :
			mix(0.57+0.42*luecke,0.31+0.25*luecke,fern);

	// Die Rückseiten behalten die Wuchsrichtung. Die Faltung längs der
	// Mittelrippe unterbricht große, gleichmäßig helle Flächen im Gegenlicht.
	float falte = (blatt.b-0.5)*(1.0-0.64*fern);
	vec3 lage = mat3(VIEW_MATRIX)*vec3(falte,0.11-0.82*falte,0.48*falte);
	NORMAL = normalize(blattnormale+lage);
	float spitze = smoothstep(0.19,0.91,hoehe+0.29*lichtung);
	vec3 innen = vec3(0.027,0.071,0.023);
	vec3 aussen = mix(vec3(0.060,0.141,0.037),vec3(0.174,0.206,0.040),individueller_ton);
	if (nadeln) {
		innen = vec3(0.035,0.065,0.047);
		aussen = vec3(0.085,0.145,0.083);
	} else if (birke) {
		aussen = vec3(0.128,0.197,0.037);
	}
	float gruen = smoothstep(0.05,0.40,blatt.g);
	vec3 farbe = mix(vec3(0.135,0.084,0.042),mix(innen,aussen,spitze),gruen);
	// Tief in der Krone faellt kaum Licht, aussen stehen einzelne helle und trockene Triebe.
	if (!nadeln) {
		farbe *= mix(0.58,1.16,smoothstep(0.10,0.80,spitze));
		float trieb = fract(sin(dot(floor(UV*2.0)+floor(vec2(hoehe*9.0,lichtung*5.0)),vec2(12.7,78.2))+individueller_ton*40.0)*4375.5);
		farbe = mix(farbe,farbe*vec3(1.55,1.16,0.62),0.60*smoothstep(0.66,0.98,trieb)*spitze);
	}
	// Unterschiedliche Lichtdurchlässigkeit von frischem und altem Laub.
	float jung = smoothstep(0.21,0.87,lichtung+0.28*spitze);
	vec3 akzent = mix(vec3(0.76,0.97,1.14),vec3(1.15,1.06,0.81),individueller_ton);
	farbe *= mix(akzent,vec3(1.18,1.12,0.85),jung*0.44)*mix(1.22,1.0,spitze);
	ALBEDO = farbe*(0.13+1.43*blatt.r)*(1.0-0.22*naesse);
	float gegenlicht = smoothstep(0.38,0.97,dot(-VIEW,mat3(VIEW_MATRIX)*sonnenwind.xyz));
	BACKLIGHT = ALBEDO*vec3(1.12,1.0,0.58)*blatt.g*(0.36+2.1*gegenlicht);
	ROUGHNESS = mix(0.73,0.40,naesse)-0.17*falte;
	SPECULAR = 0.15+0.10*blatt.g;
}
