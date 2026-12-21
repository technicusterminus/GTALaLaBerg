shader_type spatial;
render_mode cull_disabled;
global uniform float naesse;
uniform sampler2D kalk : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 ort;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(n,VIEW)<0.0) { n=-n; }
	vec3 w = mat3(INV_VIEW_MATRIX)*n;
	vec2 p = abs(w.y)>0.68 ? ort.xz : vec2(dot(ort.xz,vec2(w.z,-w.x)),ort.y);
	float d = length(VERTEX);
	float stein = texture(kalk,p*1.73).r;
	float kalksaum = texture(kalk,p*0.17).r;
	vec3 c = vec3(0.264,0.245,0.207)*(0.65+0.28*stein+0.25*kalksaum);
	if (abs(w.y)<0.68) {
		float naht = abs(fract(p.x*0.992)-0.5);
		float breite = max(0.001,fwidth(p.x));
		float fuge = 1.0-smoothstep(0.004,0.010+breite,naht);
		c *= 0.81-0.44*fuge*min(1.0,0.02/breite);
	}
	ALBEDO = c*(1.0-0.22*naesse);
	NORMAL = n;
	ROUGHNESS = 0.91-0.25*naesse;
}
