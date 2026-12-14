shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D zweig : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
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
		// Kleine voneinander unabhängige Zweiggruppen. Die Kronenmitte
		// bleibt dichter und die Außenkontur folgt dem jeweiligen Wuchs.
		float aussen = smoothstep(0.08,0.39,length(arm.xz)+0.28*hoehe);
		float ast = sin(arm.x*9.0+individueller_ton*17.0)*cos(arm.z*11.0+arm.y*4.0);
		// Lockere, überhängende Seitenäste und steiler aufragende Kronen.
		// Nur die äußeren Blattgruppen verformen, damit die Zweige verbunden bleiben.
		// Große zusammenhängende Astpartien statt einer einheitlichen Kugel.
		float form = fract(individueller_ton*5.73)-0.5;
		float lappen = sin(arm.x*12.0+arm.y*8.0+form*9.0)*sin(arm.z*10.0-arm.y*7.0);
		lichtung = 0.67*lichtung+0.64*lappen;
		float seitenast = smoothstep(0.08,0.32,length(arm.xz));
		VERTEX.y += kronenhoehe*laubbaum*seitenast*(lappen*0.068-0.014);
		VERTEX.xz += kronenhoehe*laubbaum*radial.xz*seitenast*(0.055*lappen+0.034);
		float breite = 0.076*ast+0.048*lichtung-0.021+form*(0.115-0.18*hoehe);
		float hang = smoothstep(0.16,0.42,length(arm.xz))*max(0.0,form)*0.18;
		VERTEX.y -= hang*kronenhoehe*laubbaum;
		vec2 neigung = vec2(sin(individueller_ton*17.0),cos(individueller_ton*23.0));
		VERTEX.xz += neigung*(hoehe*hoehe)*kronenhoehe*0.064*laubbaum;
		VERTEX.xz += (radial.xz*breite+vec2(0.038,-0.017)*ast)*kronenhoehe*laubbaum*aussen;
		VERTEX.y += (0.043*lichtung+0.064*ast-0.018)*kronenhoehe*laubbaum*aussen;
		// Einseitig gewachsene Kronen. Der Stamm bleibt am ursprünglichen Ort.
		float krone = laubbaum*aussen*smoothstep(0.10,0.85,hoehe);
		float zug = dot(arm.xz,neigung);
		VERTEX.xz += krone*kronenhoehe*neigung*(zug*0.17+0.045);
		VERTEX.y += krone*kronenhoehe*(form*0.13+zug*0.10);
		radial = normalize(radial+laubbaum*0.35*sin(gruppe.zxy));
	}
	// Beidseitige Blattkarten behalten die weiche Außenrichtung auch auf der Rückseite.
	blattnormale = normalize(MODELVIEW_NORMAL_MATRIX * radial);
	// Die Böe wandert durch den Straßenzug, Zweigspitzen schwingen nach.
	float boe = sin(dot(stamm.xz,vec2(0.19,0.11))-TIME*1.15);
	float zeit = TIME*1.45+individueller_ton*6.283;
	VERTEX.xz += vec2(0.010,0.006)*boe*hoehe*hoehe*kronenhoehe*laubbaum;
	float wind = sin(zeit+VERTEX.y*0.83+laubbaum*(VERTEX.x*0.84+lichtung))+0.34*sin(zeit*1.87+VERTEX.z*1.6);
	VERTEX.xz += vec2(0.020,0.011)*(1.0+laubbaum*0.77)*wind*hoehe*hoehe*(nadeln ? 0.54 : 1.0);
}

void fragment() {
	// Der Atlas enthält vier Zweige. Auf großen Kronen aus der Nähe
	// alle vier auf einer Karte zeigen, damit die Einzelblätter kleiner sind.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec4 blatt;
	float distanz = length(VERTEX);
	if (laubbaum>=1.0 && distanz<=19.0) {
		blatt = textureGrad(zweig,fract(UV*2.0),dx*2.0,dy*2.0);
	} else {
		blatt = textureGrad(zweig,UV,dx,dy);
		if (laubbaum>0.0 && distanz<37.0) {
			vec4 fein = textureGrad(zweig,fract(UV*2.0),dx*2.0,dy*2.0);
			float nah = laubbaum*(1.0-smoothstep(19.0,37.0,distanz));
			blatt = mix(blatt,fein,nah);
		}
	}
	ALPHA = blatt.a;
	float breite = max(length(dx),length(dy))*512.0;
	float grenze = mix(0.49,0.32,smoothstep(2.0,12.0,breite));
	NORMAL = normalize(blattnormale);
	float hell = dot(blatt.rgb,vec3(0.22,0.70,0.08));
	vec3 motiv = mix(blatt.rgb,vec3(hell)*vec3(0.77,1.13,0.59),0.26);
	vec3 frisch = nadeln ? vec3(0.032,0.056,0.031) : vec3(0.040,0.072,0.019);
	ALBEDO = (motiv + frisch) * mix(0.71,1.11,hoehe)
		* mix(vec3(0.87,1.01,1.02),vec3(1.08,1.02,0.87),individueller_ton);
	if (laubbaum>0.0) {
		float spitze = smoothstep(0.37,0.96,hoehe+0.33*lichtung);
		vec3 schatten = mix(vec3(0.56,0.69,0.79),vec3(0.88,0.78,0.54),individueller_ton);
		vec3 sonne = mix(vec3(0.77,1.02,1.24),vec3(1.85,1.28,0.68),individueller_ton);
		ALBEDO *= mix(vec3(1.0),mix(schatten,sonne,spitze),laubbaum);
		// Größere Lichtfenster bei einzelnen Bäumen, ohne das Laub in
		// der Entfernung durch zu kleine Alphatest-Flächen zu verlieren.
		float offen = smoothstep(0.26,0.76,individueller_ton);
		grenze += laubbaum*clamp(0.20+0.12*offen-lichtung*0.56,0.0,0.59);
		ALBEDO *= 1.07+0.20*lichtung;
	}
	ALPHA_SCISSOR_THRESHOLD = grenze;
	BACKLIGHT = ALBEDO*vec3(0.35,0.44,0.19)*(1.0+0.44*laubbaum);
	ROUGHNESS = 0.92;
	SPECULAR = 0.13;
}
