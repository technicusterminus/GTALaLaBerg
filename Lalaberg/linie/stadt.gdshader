shader_type spatial;
render_mode diffuse_burley;
varying vec3 ort;
varying vec3 achse;
float korn(vec2 p) {
	vec3 z=fract(p.xyx*vec3(.1031,.103,.0973));
	z+=dot(z,z.yzx+33.33);
	return fract((z.x+z.y)*z.z);
}
float wolke(vec2 p) {
	vec2 i=floor(p);
	vec2 t=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(korn(i),korn(i+vec2(1.,0.)),t.x),mix(korn(i+vec2(0.,1.)),korn(i+1.),t.x),t.y);
}
void vertex() {
	ort=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	achse=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 f=COLOR.rgb;
	float rauheit=.84;
	float licht=0.;
	int art=int(UV.x+.5);
	vec2 boden=ort.xz;
	vec2 wand=vec2(abs(achse.x)>.7 ? ort.z:ort.x,ort.y);
	float nah=1.-smoothstep(.013,.19,length(fwidth(boden)));
	float fern=1.-smoothstep(.18,.85,length(fwidth(boden)));
	float aussen=1.-smoothstep(.035,.31,length(fwidth(wand)));
	if(art==1){
		f*=.81+.14*wolke(wand*.34)+.049*(korn(floor(wand*54.))-.5)*aussen;
		f*=.76+.24*smoothstep(.03,1.35,ort.y);
	} else if(art==2){
		vec2 ziegel=vec2(abs(achse.z)>.1 ? ort.x:ort.z,ort.y)*vec2(3.4,4.7);
		ziegel.x+=mod(floor(ziegel.y),2.)*.5;
		vec2 fugen=abs(fract(ziegel)-.5);
		f*=1.+(.2*(korn(floor(ziegel))-.5)-.24*smoothstep(.39,.5,max(fugen.x,fugen.y)))*aussen;
	} else if(art==3){
		float rippe=cos(ort.y*31.);
		f*=.94+rippe*.11*aussen;
		rauheit=.61;
	} else if(art==4){
		float himmel=smoothstep(-.14,.33,-VIEW.y);
		vec3 spiegel=mix(vec3(.08,.13,.14),vec3(.38,.57,.67),himmel);
		float galerie=wolke(vec2(wand.x*.62+VIEW.x*6.,wand.y*1.3));
		float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
		f=mix(f*.58,spiegel,.54+.31*fresnel);
		f*=.59+.56*galerie;
		licht=.06+.16*himmel;
		rauheit=.18;
	} else if(art==5){
		f*=.81;
		licht=.48;
	} else if(art==6){
		vec2 klinker=wand*vec2(2.94,7.2);
		klinker.x+=mod(floor(klinker.y),2.)*.5;
		vec2 rand=min(fract(klinker),1.-fract(klinker));
		float fuge=1.-smoothstep(.03,.13,min(rand.x*2.,rand.y));
		f*=1.+(korn(floor(klinker))-.5)*.24*aussen;
		f=mix(f,vec3(.75,.68,.55),.45*fuge*aussen);
		f*=.73+.27*smoothstep(.05,1.7,ort.y);
	} else if(art==7){
		float wolken=wolke(boden*.33)*.57+wolke(boden*1.6)*.43;
		f*=.89+.23*wolken+.19*nah*(korn(floor(boden*58.))-.5);
		if(abs(ort.z+6.14)<5.51&&abs(ort.x)<102.){
			f=mix(vec3(.451,.459,.471),f,smoothstep(47.,95.,abs(ort.x)));
		}
		rauheit=.78;
	} else if(art==8){
		vec2 gruen=boden+ort.yy;
		float blatt=wolke(gruen*5.7);
		f*=.71+.28*blatt*fern+.29*korn(floor(gruen*15.))*nah;
		f*=.72+.25*smoothstep(.2,6.,ort.y);
		rauheit=.92;
	} else if(art==9){
		f*=.72+.28*wolke(boden*.32)+.16*nah*(korn(floor(boden*13.))-.5);
	} else if(art==10){
		vec2 stein=boden*vec2(1.63,2.1);
		stein.x+=.5*mod(floor(stein.y),2.);
		vec2 rand=abs(fract(stein)-.5);
		f*=.85+.11*(korn(floor(stein))-.5)*fern-.19*smoothstep(.46,.51,max(rand.x,rand.y))*nah;
	} else if(art==11){
		vec2 w=boden*vec2(.53,1.1)+vec2(0.,TIME*.85);
		float welle=wolke(w)+wolke(w*2.7+vec2(TIME*.21,0.))*.28;
		float winkel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
		f=mix(f,vec3(.48,.69,.76),winkel*.69);
		f*=.83+.28*welle;
		licht=.14+.26*smoothstep(.95,1.13,welle);
		rauheit=.18;
	}
	if(art==0) {f*=.94;}
	if(!OUTPUT_IS_SRGB){f=pow(f,vec3(2.2));}
	ALBEDO=f;
	ROUGHNESS=rauheit;
	EMISSION=f*licht;
}
