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
