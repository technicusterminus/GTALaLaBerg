// Achsen des animierten Kopfes relativ zur Ruhepose, Ursprung zwischen den Augen.
// Haut und Haar nutzen dasselbe Bezugssystem, auch wenn sich der Kopf dreht.
instance uniform vec4 kopf_x = vec4(0.0);
instance uniform vec4 kopf_y = vec4(0.0);
instance uniform vec4 kopf_z = vec4(0.0);
instance uniform vec4 profil = vec4(0.0);
varying vec3 ort;
mat3 ausrichtung() {
	return mat3(kopf_x.xyz,kopf_y.xyz,kopf_z.xyz);
}
vec3 lokal(vec3 punkt, mat3 basis) {
	vec3 strecke = punkt-vec3(kopf_x.w,kopf_y.w,kopf_z.w);
	return (strecke*basis)/max(vec3(0.01),vec3(dot(basis[0],basis[0]),dot(basis[1],basis[1]),dot(basis[2],basis[2])));
}
float korn(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

// Gemeinsame Kontur auf Stirn und Deckhaar. Abstaende in Metern.
instance uniform vec3 saum = vec3(0.0);
vec2 haaransatz(vec3 p) {
	float x = abs(p.x);
	float bogen = smoothstep(0.014,0.049,x);
	float hoehe = saum.x+saum.y*(0.6+bogen)-0.009*bogen
		-0.062*smoothstep(0.046,0.073,x)+p.x*saum.z*0.14
		+0.0025*sin(171.0*p.x+saum.z*7.0);
	float spur = p.x+p.y*saum.z*0.52+0.0016*sin(p.y*85.0+p.x*41.0);
	float buendel = korn(vec2(floor(spur*395.0),1.0));
	float haar = korn(vec2(floor(spur*1380.0),2.0));
	return vec2(p.y-hoehe+0.0028*(buendel-0.5)+0.003*(haar-0.5),haar);
}
