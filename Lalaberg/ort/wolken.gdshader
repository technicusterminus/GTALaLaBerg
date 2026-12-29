shader_type sky;
float h(vec2 p){
	vec3 z=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	z+=dot(z,z.yzx+33.33);
	return fract((z.x+z.y)*z.z);
}
float n(vec2 p){
	vec2 i=floor(p);
	vec2 t=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(h(i),h(i+vec2(1,0)),t.x),mix(h(i+vec2(0,1)),h(i+1.),t.x),t.y);
}
void sky(){
	vec3 dir=EYEDIR;
	vec3 sonne=normalize(vec3(-.57,.48,-.66));
	float g=max(0.,dot(sonne,dir));
	vec2 p=dir.xz/(max(.0,dir.y)+.11)*vec2(1.8,2.1);
	float fleck=n(p)*.49+n(p*2.1)*.25+n(p*4.4)*.14+n(p*9.3)*.08+n(p*21.)*.04;
	vec3 hinten=vec3(.85,.76,.62)+vec3(.4,.25,.14)*pow(g,7.);
	vec3 blau=mix(hinten,vec3(.15,.32,.5),smoothstep(.0,.54,dir.y));
	vec3 wolke=mix(vec3(.97,.84,.68),vec3(.28,.34,.39),smoothstep(.45,.8,fleck));
	vec3 glanz=vec3(1.,.73,.41)*(pow(g,18.)*.56+pow(g,260.)*1.3+smoothstep(.99978,.9999,g)*5.);
	COLOR=mix(blau,wolke,smoothstep(.43,.58,fleck)*smoothstep(.025,.24,dir.y))+glanz;
}
