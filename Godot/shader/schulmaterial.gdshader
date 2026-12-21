shader_type spatial;
// Die Achsen des Flügels sind fast weltparallel. Maßstab in Metern, auch über
// mehrere unterschiedlich große Bauteile hinweg dieselbe Korngröße.
uniform sampler2D koernung : filter_linear_mipmap,repeat_enable;
varying vec3 ort;
varying vec3 achse;
void vertex(){
	ort=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	achse=abs(normalize(MODEL_NORMAL_MATRIX*NORMAL));
}
void fragment(){
	vec2 fl=achse.y>0.72 ? ort.xz : vec2(achse.x>0.72 ? ort.z:ort.x,ort.y);
	vec3 grund=COLOR.rgb;
	bool holz=grund.r>grund.g*1.35 && grund.g>grund.b*1.28;
	float korn=texture(koernung,fl*0.82).r;
	float relief=texture(koernung,fl*vec2(0.55,5.6)).g;
	float pigment=holz ? 0.79+0.38*relief : 0.91+0.16*korn;
	float hoehe=mod(ort.y-20.28+0.02,3.42);
	if(achse.y<0.7){
		pigment*=mix(0.74,1.0,smoothstep(0.0,0.53,hoehe));
		pigment*=1.0-0.085*smoothstep(2.84,3.21,hoehe);
	}
	ALBEDO=grund*pigment;
	ROUGHNESS=holz ? 0.52+0.17*relief : 0.68+0.18*korn;
	SPECULAR=0.28;
}
