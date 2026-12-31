shader_type spatial;
render_mode diffuse_burley;
uniform vec3 blatt : source_color;
varying vec3 p;
varying float hoch;
float korn(vec3 z){
	z=fract(z*vec3(.1031,.1030,.0973));
	z+=dot(z,z.yzx+33.33);
	return fract((z.x+z.y)*z.z);
}
void vertex(){
	vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX*=.88+korn(floor(w*3.1))*.29;
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hoch=VERTEX.y;
	NORMAL=normalize(NORMAL+vec3(0.,0.46,0.));
}
void fragment(){
	vec3 zone=floor(p*5.2);
	float a=korn(zone);
	float b=korn(floor(p*18.));
	float rand=clamp(1.-dot(NORMAL,VIEW),0.,1.);
	if (a*.49+b*.51<.13+rand*.22) discard;
	ALBEDO=blatt*(.47+.48*a+.25*b+hoch*.39);
	ROUGHNESS=.88;
}
