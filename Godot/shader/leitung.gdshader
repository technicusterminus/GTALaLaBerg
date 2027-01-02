shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Draht als Band zur Kamera. Ferne Drähte wären schmaler als ein Bildpunkt und würden flimmern:
// Sie bleiben einen Bildpunkt breit und werden stattdessen durchsichtig.
// UV.x = Seite, UV.y = Durchhang 0..1, NORMAL = Richtung des Drahts.
varying float deckung;

void vertex() {
	vec3 ort = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	ort += vec3(0.055,0.0,0.035)*UV.y*sin(TIME*1.3+ort.x*0.05+ort.z*0.03);
	vec3 p = (VIEW_MATRIX*vec4(ort,1.0)).xyz;
	vec3 d = normalize((VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*NORMAL,0.0)).xyz);
	float punkt = 2.0*max(-p.z,0.05)/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
	float halb = max(0.007,punkt*0.6);
	deckung = clamp(0.007/halb*1.35,0.0,1.0);
	vec3 quer = cross(d,normalize(p));
	p += normalize(quer+vec3(0.0,1e-5,0.0))*UV.x*halb;
	POSITION = PROJECTION_MATRIX*vec4(p,1.0);
	VERTEX = (INV_VIEW_MATRIX*vec4(p,1.0)).xyz;
	VERTEX = (inverse(MODEL_MATRIX)*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	ALBEDO = vec3(0.028,0.029,0.031);
	ALPHA = deckung;
}
