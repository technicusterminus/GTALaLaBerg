shader_type spatial;
render_mode diffuse_burley;
varying vec3 ort;

float zufall(vec2 p){
	vec3 z=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	z+=dot(z,z.yzx+33.33);
	return fract((z.x+z.y)*z.z);
}
float staub(vec2 p){
	vec2 i=floor(p);
	vec2 t=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(zufall(i),zufall(i+vec2(1,0)),t.x),mix(zufall(i+vec2(0,1)),zufall(i+1.),t.x),t.y);
}
void vertex(){
	ort=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=ort.xz;
	vec2 e=abs(p)-vec2(62.,118.);
	float d=abs(length(max(e,vec2(0.)))+min(max(e.x,e.y),0.)-38.);
	float nah=1.-smoothstep(.02,.13,length(fwidth(p)));
	float korn=(zufall(floor(p*61.))-.5)*nah;
	float wolke=staub(p*.4)*.5+staub(p*1.8)*.3+staub(p*8.)*.2;
	float spur=1.-smoothstep(.12,.59,abs(abs(d-2.67)-.78));
	float fleck=smoothstep(.57,.71,wolke+spur*.06);
	float grau=.070+.037*(wolke-.5)+korn*.038-spur*.008-fleck*.015;
	vec3 farbe=vec3(grau*.939,grau,grau*1.048);
	ALBEDO=mix(farbe,vec3(.087,.091,.063)*(.62+wolke),smoothstep(8.7,9.,d));
	ROUGHNESS=.79-.32*fleck+.08*korn;
}
