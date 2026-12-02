shader_type spatial;
uniform bool strukturglas = false;
global uniform float nacht;
global uniform float naesse;

// Lokale Koordinaten der Einheitsscheibe bleiben über alle MultiMesh-Instanzen stabil.
varying vec2 scheibe;
varying vec3 ort;
varying flat vec3 rechts;
varying flat vec3 aussen;
varying flat float muster;

void vertex() {
	scheibe = VERTEX.xy + 0.5;
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rechts = normalize(MODEL_MATRIX[0].xyz);
	aussen = normalize(MODEL_MATRIX[2].xyz);
	vec3 h = fract(floor(MODEL_MATRIX[3].xyz * 3.0) * vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx + 33.33);
	muster = fract((h.x+h.y)*h.z);
}

float kasten(vec2 p, vec2 mitte, vec2 halb) {
	vec2 d = abs(p-mitte) - halb;
	float aa = max(0.003, max(fwidth(p.x),fwidth(p.y)));
	return 1.0 - smoothstep(-aa,aa,max(d.x,d.y));
}

void fragment() {
	vec3 blick = normalize(CAMERA_POSITION_WORLD - ort);
	float frontal = max(0.25, dot(blick, aussen));
	vec2 versatz = vec2(dot(blick, rechts), blick.y) / frontal;
	vec2 stoff = scheibe - clamp(versatz, vec2(-2.0), vec2(2.0)) * 0.085;
	// Sichtstrahl durch eine Laibung in einen Raum; die erste berührte Fläche
	// kann Rückwand, Decke, Boden oder Seitenwand sein.
	vec2 strahl = -versatz * vec2(0.75,0.64);
	vec2 wandweg = (step(vec2(0.0),strahl)-scheibe) /
		(mix(vec2(-1.0),vec2(1.0),step(vec2(0.0),strahl))*max(abs(strahl),vec2(0.0001)));
	float tiefe = clamp(min(wandweg.x,wandweg.y),0.0,1.0);
	vec2 zimmer = clamp(scheibe + strahl*tiefe,vec2(0.0),vec2(1.0));
	vec3 wand = mix(vec3(0.36, 0.42, 0.40), vec3(0.65, 0.46, 0.29), muster);
	float rueckwand = smoothstep(0.96,1.0,tiefe);
	float seite = 1.0-smoothstep(0.0,0.035,min(zimmer.x,1.0-zimmer.x));
	wand *= mix(0.72+0.17*tiefe,1.0,rueckwand)*(1.0-0.24*seite);
	float boden = 1.0-smoothstep(0.0,0.07,zimmer.y);
	wand = mix(wand,vec3(0.28,0.20,0.13),boden*0.75);
	float lampe = kasten(zimmer,vec2(0.66,0.27),vec2(0.012,0.16));
	float schirm = kasten(zimmer,vec2(0.66,0.45),vec2(0.10+(0.52-zimmer.y)*0.27,0.064));
	if (muster < 0.47) {
		wand = mix(wand,vec3(0.24,0.22,0.18),lampe*rueckwand);
		wand = mix(wand,vec3(0.82,0.69,0.51),schirm*rueckwand);
	}
	float gardine = 0.0;
	if (muster < 0.25) {
		float rand = min(stoff.x * (1.0 + muster), 1.0-stoff.x);
		gardine = 1.0 - smoothstep(0.17,0.19,rand+0.095*sin(stoff.y*3.14));
	} else if (muster < 0.44) {
		gardine = 0.84 * (1.0 - smoothstep(0.25,0.27,stoff.x));
	} else if (muster < 0.57) {
		gardine = 0.79 * (1.0-smoothstep(0.42,0.44,stoff.y+0.016*cos(stoff.x*53.0)));
	} else if (muster > 0.81) {
		gardine = smoothstep(0.55,0.57,stoff.y-(muster-0.81)*0.9);
	}
	vec2 brett = scheibe - clamp(versatz,vec2(-2.0),vec2(2.0))*0.055;
	if (muster > 0.54 && muster < 0.79) {
		wand = mix(wand,vec3(0.28,0.19,0.14),kasten(brett,vec2(0.66,0.15),vec2(0.275,0.020)));
		for (int i=0; i<4; i++) {
			float h = 0.065 + 0.042 * fract(float(i)*0.57+muster);
			vec2 pos = vec2(0.53+float(i)*0.052,0.17+h);
			wand = mix(wand,mix(vec3(0.20,0.30,0.30),vec3(0.48,0.30,0.19),float(i%2)),kasten(brett,pos,vec2(0.022,h)));
		}
	}
	float falte = muster < 0.81 ? cos(stoff.x * 87.0) * exp(-fwidth(stoff.x) * 50.0) :
		cos(stoff.y * 82.0) * exp(-fwidth(stoff.y) * 50.0);
	vec3 tuch = mix(vec3(0.85,0.82,0.70),vec3(0.74,0.62,0.49),smoothstep(0.26,0.44,muster));
	vec3 innen = mix(wand, tuch * (0.85 + 0.15 * falte), gardine);
	if (strukturglas) {
		float rille = cos(scheibe.x * 77.0) * exp(-fwidth(scheibe.x)*50.0);
		innen = mix(vec3(0.30,0.37,0.35),vec3(0.53,0.57,0.53),scheibe.y) + 0.026*rille;
	}
	vec3 spiegel = reflect(-blick, aussen);
	float himmel = smoothstep(-0.16, 0.27, spiegel.y);
	vec3 glas = mix(vec3(0.19, 0.28, 0.23), vec3(0.53, 0.70, 0.84), himmel);
	float reflex = 0.21 + 0.46 * pow(1.0 - frontal, 2.0);
	ALBEDO = mix(innen, glas, reflex);
	// Räume gehen mit der Dämmerung zu unterschiedlichen Zeitpunkten an.
	float bewohnt = smoothstep(0.08+muster*0.72,0.29+muster*0.66,nacht)*step(0.30,muster);
	vec3 licht = mix(vec3(1.0,0.57,0.26),vec3(0.94,0.79,0.56),muster);
	float lampe_an = strukturglas ? 0.10 : 1.0;
	float lichtfeld = exp(-4.0*length((zimmer-vec2(0.66,0.45))*vec2(0.80,1.0)));
	EMISSION = innen * licht * bewohnt * lampe_an * (0.5+0.56*lichtfeld) * (1.0-reflex);
	ROUGHNESS = (strukturglas ? 0.38 : 0.22) * (1.0 - naesse*0.27);
	SPECULAR = 0.66;
}
