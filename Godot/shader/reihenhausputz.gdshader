shader_type spatial;
uniform vec4 anstrich : source_color = vec4(0.88,0.82,0.72,1.0);
uniform sampler2D putz : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float koernigkeit = 1.0;
global uniform float naesse;
varying vec2 meter;
varying float wandfuss;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 laengs = normalize(MODEL_MATRIX[0].xyz);
	meter = vec2(dot(p,laengs),p.y);
	float hoehe = length(MODEL_MATRIX[1].xyz);
	// Nur die 3,03 m hohen Erdgeschossflächen haben Kontakt zum Spritzwasser.
	wandfuss = abs(hoehe-3.03)<0.015 ? p.y-MODEL_MATRIX[3].y+1.33 : 5.0;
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
	float saum = (1.0-smoothstep(0.32,0.73+0.12*kalk,wandfuss))*mix(0.45,1.0,wolke);
	vec3 mineral = mix(anstrich.rgb,anstrich.rgb*vec3(0.80,0.77,0.68),saum*(0.55+0.22*koernigkeit));
	ALBEDO = mineral * trocken * (1.0-0.10*naesse);
	ROUGHNESS = mix(0.84,0.97,koernigkeit*0.5) - 0.10*naesse;
}
