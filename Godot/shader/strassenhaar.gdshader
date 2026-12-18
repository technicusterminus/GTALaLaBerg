shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 ton : source_color;
uniform float fuelle;
uniform vec3 haaransatz;
uniform float schnitt;
uniform bool locken;
void vertex() {
	// An der UV-Naht müssen doppelte Eckpunkte dieselbe Bewegung ausführen.
	// Für den leichten Seitenscheitel wird der Kopf als Bezug verwendet.
	vec3 relativ = VERTEX - haaransatz;
	float krone = smoothstep(0.015,0.124,relativ.y);
	VERTEX.x += fuelle*krone*(0.64+relativ.x*3.5);
	VERTEX.y += fuelle*krone*0.59;
}
void fragment() {
	vec4 haar = texture(atlas,UV);
	ALPHA = haar.a;
	ALPHA_SCISSOR_THRESHOLD = schnitt;
	float w = UV.x*850.0+sin(UV.y*7.0)*4.0;
	float strich = (0.068*sin(w)+0.047*sin(w*1.82+UV.y*9.0))*(1.0-smoothstep(0.4,2.8,fwidth(w)));
	float hell = dot(haar.rgb,vec3(0.25,0.65,0.1));
	vec3 pigment = mix(haar.rgb,vec3(hell),0.48)*ton;
	ALBEDO = (pigment+ton*0.009)*(1.0+strich);
	if (locken) {
		float struktur = sin(UV.y*372.0+3.0*sin(UV.x*267.0))*sin(UV.x*327.0);
		ALBEDO = mix(ALBEDO,ton*0.022,0.79);
		// Die überlappenden Haarflächen sollen keine glänzenden Bänder bilden.
		EMISSION = ton*0.007*(1.0+0.29*struktur);
	}
	ROUGHNESS = locken ? 0.88 : 0.69+strich*0.41;
	SPECULAR = locken ? 0.075 : 0.19;
	RIM = 0.12;
	RIM_TINT = 0.8;
}
