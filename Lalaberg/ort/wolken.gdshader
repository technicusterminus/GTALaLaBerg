shader_type sky;
// Tag, Abendrot und Mondlicht. Die Grundfarbe gehört zur Morgenszene.
uniform vec3 tagesfarben=vec3(0.);
uniform vec3 gestirn=vec3(-.57,.48,-.66);

vec3 farbe(vec3 morgen,vec3 tag,vec3 rot,vec3 nacht){
	return morgen*(1.-dot(tagesfarben,vec3(1.)))+
		tag*tagesfarben.x+rot*tagesfarben.y+nacht*tagesfarben.z;
}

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
	vec3 sonne=normalize(gestirn);
	float g=max(0.,dot(sonne,dir));
	vec2 p=dir.xz/(max(.0,dir.y)+.11)*vec2(1.8,2.1);
	float fleck=n(p)*.49+n(p*2.1)*.25+n(p*4.4)*.14+n(p*9.3)*.08+n(p*21.)*.04;
	vec3 hinten=farbe(vec3(.85,.76,.62),vec3(.68,.81,.94),vec3(1.,.44,.22),vec3(.063,.105,.19));
	hinten+=farbe(vec3(.4,.25,.14),vec3(.36,.34,.30),vec3(.72,.33,.06),vec3(.06,.09,.16))*pow(g,7.);
	vec3 oben=farbe(vec3(.15,.32,.5),vec3(.09,.32,.71),vec3(.20,.15,.37),vec3(.008,.015,.057));
	vec3 blau=mix(hinten,oben,smoothstep(.0,.54,dir.y));
	vec3 hell=farbe(vec3(.97,.84,.68),vec3(1.,1.,.98),vec3(1.,.56,.31),vec3(.085,.12,.19));
	vec3 dunkel=farbe(vec3(.28,.34,.39),vec3(.32,.43,.58),vec3(.27,.17,.30),vec3(.014,.023,.06));
	vec3 wolke=mix(hell,dunkel,smoothstep(.45,.8,fleck));
	vec3 licht=farbe(vec3(1.,.73,.41),vec3(1.,.95,.81),vec3(1.,.56,.19),vec3(.13,.21,.39));
	vec3 glanz=licht*(pow(g,18.)*.56+pow(g,260.)*1.3+smoothstep(.99978,.9999,g)*5.);
	if(tagesfarben.z>.01 && dir.y>.025){
		// Stereografische Projektion für einen nahtlosen Sternenhimmel.
		vec2 feld=dir.xz/(1.+dir.y)*158.;
		float stern=smoothstep(.975,1.,h(floor(feld)));
		blau+=vec3(.74,.85,1.)*stern*(1.-smoothstep(.015,.21,length(fract(feld)-.5)))*
			tagesfarben.z*smoothstep(.025,.22,dir.y);
	}
	COLOR=mix(blau,wolke,smoothstep(.43,.58,fleck)*smoothstep(.025,.24,dir.y))+glanz;
}
