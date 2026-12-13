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
varying flat float vorstadt;

void vertex() {
	hoehe = clamp((VERTEX.y - kronenmitte.y) / kronenhoehe + 0.52,0.0,1.0);
	vec3 stamm = MODEL_MATRIX[3].xyz;
	individueller_ton = fract(dot(fract(stamm.xz*vec2(0.1031,0.0973)),vec2(19.19,37.21)));
	vec3 arm = (VERTEX - kronenmitte) / kronenhoehe;
	arm.y = arm.y*0.60+0.26;
	vec3 radial = normalize(arm+vec3(0.0001));
	// Laubbäume der Vorstadt bis zum westlichen Stadtrand. Sträucher und
	// Nadelbäume behalten die Form ihres zugeschnittenen Modells.
	float h = length(MODEL_MATRIX[1].xyz)*kronenhoehe;
	vec2 rand = min(stamm.xz-vec2(-1780.0,-495.0),vec2(-185.0,870.0)-stamm.xz);
	vorstadt = nadeln ? 0.0 : smoothstep(2.6,4.6,h)*smoothstep(0.0,22.0,min(rand.x,rand.y));
	lichtung = 0.0;
	if (vorstadt>0.0) {
		vec3 gruppe = VERTEX*2.81+individueller_ton*21.0;
		lichtung = dot(sin(gruppe+sin(gruppe.yzx)),vec3(0.38,0.31,0.31));
		// Kleine voneinander unabhängige Zweiggruppen. Die Kronenmitte
		// bleibt dichter und die Außenkontur folgt dem jeweiligen Wuchs.
		float aussen = smoothstep(0.08,0.39,length(arm.xz)+0.28*hoehe);
		float ast = sin(arm.x*9.0+individueller_ton*17.0)*cos(arm.z*11.0+arm.y*4.0);
		float breite = 0.067*ast+0.067*lichtung-0.014;
		VERTEX.xz += (radial.xz*breite+vec2(0.038,-0.017)*ast)*kronenhoehe*vorstadt*aussen;
		VERTEX.y += (0.043*lichtung+0.068*ast-0.038)*kronenhoehe*vorstadt*aussen;
		radial = normalize(radial+vorstadt*0.35*sin(gruppe.zxy));
	}
	// Beidseitige Blattkarten behalten die weiche Außenrichtung auch auf der Rückseite.
	blattnormale = normalize(MODELVIEW_NORMAL_MATRIX * radial);
	float zeit = TIME*1.45+individueller_ton*6.283;
	float wind = sin(zeit+VERTEX.y*0.83+vorstadt*(VERTEX.x*0.84+lichtung))+0.34*sin(zeit*1.87+VERTEX.z*1.6);
	VERTEX.xz += vec2(0.020,0.011)*(1.0+vorstadt*0.77)*wind*hoehe*hoehe*(nadeln ? 0.54 : 1.0);
}

void fragment() {
	// Der Atlas enthält vier Zweige. Auf großen Kronen aus der Nähe
	// alle vier auf einer Karte zeigen, damit die Einzelblätter kleiner sind.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec4 blatt = textureGrad(zweig,UV,dx,dy);
	if (vorstadt>0.0 && length(VERTEX)<37.0) {
		vec4 fein = textureGrad(zweig,fract(UV*2.0),dx*2.0,dy*2.0);
		float nah = vorstadt*(1.0-smoothstep(19.0,37.0,length(VERTEX)));
		blatt = mix(blatt,fein,nah);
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
	if (vorstadt>0.0) {
		float spitze = smoothstep(0.37,0.96,hoehe+0.33*lichtung);
		vec3 schatten = vec3(0.51,0.68,0.57);
		vec3 sonne = mix(vec3(0.87,1.16,0.98),vec3(1.52,1.25,0.66),individueller_ton);
		ALBEDO *= mix(vec3(1.0),mix(schatten,sonne,spitze),vorstadt);
		grenze += vorstadt*clamp(0.11-lichtung*0.29,0.0,0.34);
	}
	ALPHA_SCISSOR_THRESHOLD = grenze;
	BACKLIGHT = ALBEDO*vec3(0.35,0.44,0.19)*(1.0+0.44*vorstadt);
	ROUGHNESS = 0.92;
	SPECULAR = 0.13;
}
