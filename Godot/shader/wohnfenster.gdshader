shader_type spatial;
uniform bool strukturglas = false;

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
	vec2 zimmer = scheibe - clamp(versatz, vec2(-2.0), vec2(2.0)) * 0.24;
	vec3 wand = mix(vec3(0.36, 0.42, 0.40), vec3(0.65, 0.46, 0.29), muster);
	wand *= 0.80 + 0.20 * smoothstep(0.0, 0.75, zimmer.y);
	wand *= 1.0 - 0.27 * smoothstep(0.61 + muster * 0.2, 0.65 + muster * 0.2, zimmer.x);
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
	ROUGHNESS = strukturglas ? 0.38 : 0.22;
	SPECULAR = 0.66;
}
