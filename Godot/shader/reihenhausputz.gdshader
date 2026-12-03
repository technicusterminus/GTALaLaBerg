shader_type spatial;
uniform vec4 anstrich : source_color = vec4(0.88,0.82,0.72,1.0);
uniform sampler2D putz : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float koernigkeit = 1.0;
global uniform float naesse;
varying vec2 meter;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 laengs = normalize(MODEL_MATRIX[0].xyz);
	meter = vec2(dot(p,laengs),p.y);
}

void fragment() {
	// Körnung und Kellenspuren behalten beim Vorbeigehen ihre Größe in Metern.
	vec2 masstab = mix(vec2(1.65), vec2(0.82, 1.23), koernigkeit * 0.5);
	float korn = texture(putz, meter * masstab).g;
	float kalk = texture(putz, meter * vec2(0.24,0.18)).r;
	float wolke = texture(putz, meter.yx * 0.081).g;
	float tiefe = mix(0.14,0.43,koernigkeit * 0.5);
	float trocken = 1.0 + (korn-0.52)*tiefe + (kalk-0.5)*0.17 + (wolke-0.5)*0.13;
	vec2 da = vec2(dFdx(korn),dFdy(korn));
	NORMAL = normalize(NORMAL - TANGENT*da.x*tiefe - BINORMAL*da.y*tiefe);
	ALBEDO = anstrich.rgb * trocken * (1.0-0.10*naesse);
	ROUGHNESS = mix(0.84,0.97,koernigkeit*0.5) - 0.10*naesse;
}
