shader_type spatial;
uniform vec4 anstrich : source_color = vec4(0.88,0.82,0.72,1.0);
uniform sampler2D putz : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float naesse;
varying vec2 meter;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 laengs = normalize(MODEL_MATRIX[0].xyz);
	meter = vec2(dot(p,laengs),p.y);
}

void fragment() {
	float koernung = dot(texture(putz,meter*0.89).rgb,vec3(0.299,0.587,0.114));
	float wolke = texture(putz,meter.yx*0.093).g;
	vec2 relief = vec2(dFdx(koernung),dFdy(koernung));
	NORMAL = normalize(NORMAL - TANGENT*relief.x*0.18 - BINORMAL*relief.y*0.18);
	ALBEDO = anstrich.rgb * (0.78+0.24*koernung+0.12*wolke)*(1.0-0.09*naesse);
	ROUGHNESS = 0.91 - 0.12*naesse;
}
