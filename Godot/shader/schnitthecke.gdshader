shader_type spatial;
render_mode cull_disabled;

uniform sampler2D kleinlaub : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D breitlaub : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform vec4 sonnenwind;
global uniform float naesse;
uniform bool liguster = false;
varying vec3 ort;
varying vec3 ausrichtung;

float zufall(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float rauschen(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	vec2 a = mix(vec2(zufall(i), zufall(i + vec3(0,1,0))),
		vec2(zufall(i + vec3(1,0,0)), zufall(i + vec3(1,1,0))), f.x);
	i.z += 1.0;
	vec2 b = mix(vec2(zufall(i), zufall(i + vec3(0,1,0))),
		vec2(zufall(i + vec3(1,0,0)), zufall(i + vec3(1,1,0))), f.x);
	return mix(mix(a.x, a.y, f.y), mix(b.x, b.y, f.y), f.z);
}

void vertex() {
	ausrichtung = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	ort = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	if (liguster && UV.y>0.5) {
		float boe = sin(ort.x*1.21+ort.z*1.6+1.65*TIME)+0.33*sin(ort.y*7.0+3.8*TIME);
		VERTEX.xz += vec2(0.005,0.003)*boe*sonnenwind.w;
	}
}

void fragment() {
	// Thuja trägt flache, senkrechte Fächer. Die Laubhecken haben breitere
	// Blattgruppen und die Hainbuche einzelne helle, trockene Blattspitzen.
	float thuja = 1.0-step(0.5,UV.x);
	vec3 gruppe = ort * mix(vec3(5.9,4.2,5.9),vec3(8.5,2.3,8.5),thuja);
	float zweig = rauschen(gruppe);
	vec3 p = ort * mix(vec3(25.0,20.0,25.0),vec3(36.0,13.0,36.0),thuja);
	p.y += (p.x+p.z)*mix(0.30,0.60,thuja);
	float detail = 1.0 - smoothstep(0.22,1.0,length(fwidth(p)));
	float blatt = mix(0.5,rauschen(p),detail);
	float licht = smoothstep(0.24,0.78,0.58*zweig+0.42*blatt);
	vec3 gewicht = pow(abs(ausrichtung),vec3(4.0));
	gewicht /= max(0.0001,gewicht.x+gewicht.y+gewicht.z);
	// Blattgröße in Weltmetern, auch auf den schrägen Schultern der Hecke.
	vec3 koordinaten = ort*mix(0.94,1.48,thuja);
	vec3 muster = texture(kleinlaub,koordinaten.zy).rgb*gewicht.x
		+ texture(kleinlaub,koordinaten.xz).rgb*gewicht.y
		+ texture(kleinlaub,koordinaten.xy).rgb*gewicht.z;
	float buche = 1.0-smoothstep(0.1,0.5,abs(UV.x-2.0));
	if (buche>0.5) {
		vec3 buchendetail = texture(breitlaub,koordinaten.zy*2.1).rgb*gewicht.x
			+ texture(breitlaub,koordinaten.xz*2.1).rgb*gewicht.y
			+ texture(breitlaub,koordinaten.xy*2.1).rgb*gewicht.z;
		muster=mix(muster,buchendetail,0.45);
	}
	float adern = dot(muster,vec3(0.24,0.65,0.11));
	vec3 laub = (COLOR.rgb*(0.30+2.75*adern) + muster*0.18)*mix(0.80,1.18,licht);
	laub += vec3(0.040,0.018,0.004)*buche*smoothstep(0.58,0.77,blatt)*detail;
	float schulter = max(0.0,ausrichtung.y);
	float saeule = rauschen(ort*vec3(1.9,0.8,1.9));
	ALBEDO = laub * mix(0.68,1.02,0.38*schulter+0.62*saeule);
	if (!liguster) {
		// Blattbuendel streuen Licht auch an den senkrechten Schnittseiten.
		// Die bereits berechneten Laubwerte brechen die harten Profilkanten.
		vec3 blattlage = vec3(0.34*(zweig-0.5),0.56+0.28*(blatt-0.5),0.24*(saeule-0.5));
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*blattlage);
		ALBEDO *= mix(vec3(0.81,0.91,0.76),vec3(1.11,1.02,0.85),zweig);
	} else {
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(0.0,0.37,0.0));
		ALBEDO *= mix(vec3(0.74,0.84,0.72),vec3(1.12,1.08,0.87),UV.y);
	}
	// Staubige Blaetter, vertrocknete Stellen und tiefe Luecken zwischen den Trieben.
	float trocken = smoothstep(0.60,0.84,rauschen(ort*vec3(1.3,1.7,1.3)+7.0));
	float grauwert = dot(ALBEDO,vec3(0.30,0.55,0.15));
	ALBEDO = mix(ALBEDO,vec3(grauwert)*vec3(1.08,1.06,0.66),0.36);
	ALBEDO = mix(ALBEDO,vec3(grauwert)*vec3(1.72,1.20,0.62),0.62*trocken);
	ALBEDO *= mix(0.50,1.12,smoothstep(0.22,0.66,0.5*zweig+0.5*blatt));
	ALBEDO *= (0.87-0.21*naesse)*(0.88+0.21*licht);
	ROUGHNESS = mix(0.73,0.86,thuja)-0.32*naesse-0.10*licht;
	SPECULAR = 0.26;
	BACKLIGHT = ALBEDO*(0.13+schulter*0.25);
}
