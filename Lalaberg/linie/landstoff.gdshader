shader_type spatial;
render_mode diffuse_burley;
varying vec3 ort;
varying vec3 wandachse;

float korn(vec2 p){
	vec3 z=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	z+=dot(z,z.yzx+33.33);
	return fract((z.x+z.y)*z.z);
}

float fleck(vec2 p){
	vec2 i=floor(p);
	vec2 t=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(korn(i),korn(i+vec2(1.,0.)),t.x),mix(korn(i+vec2(0.,1.)),korn(i+1.),t.x),t.y);
}

void vertex(){
	ort=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wandachse=NORMAL;
}

void fragment(){
	vec3 f=COLOR.rgb;
	float rauheit=.82;
	vec2 boden=ort.xz;
	float nah=1.-smoothstep(.015,.2,length(fwidth(boden)));
	float fern=1.-smoothstep(.2,1.3,length(fwidth(boden)));
	float licht=0.;
	int art=int(UV.y+.5);
	if (art==1 || art==2){
		// Asphalt, Reifenabrieb und rückstrahlende Farbe. Die Fahrbahn und ihre
		// Markierungen liegen auf derselben Fläche, auch an den Kurvennähten.
		float s=-ort.z-6.14;
		float x=abs(UV.x);
		float k=(korn(floor(boden*58.))-.5)*nah;
		float wolke=fleck(boden*.33)*.57+fleck(boden*1.6)*.43;
		f*=.89+.23*wolke+k*.19;
		if(art==1){
			float spur=1.-smoothstep(.12,.57,abs(abs(x-2.75)-.83));
			f*=1.-spur*.095;
			float rand=min(.22,.48*fwidth(UV.x))+.008;
			float strich=1.-smoothstep(.074-rand,.074+rand,abs(x-4.82));
			float mitte=1.-smoothstep(.074-rand,.074+rand,x);
			float quer=min(abs(s-4530.),min(abs(s-4780.),abs(s-5070.)));
			float einfahrt=min(abs(s-2130.),abs(s-5000.));
			float sperre=smoothstep(5.8,6.1,quer)*(1.-smoothstep(5115.,5116.,s));
			mitte*=smoothstep(1.9,2.1,abs(mod(s,12.)-6.));
			strich*=smoothstep(13.,14.,einfahrt);
			f=mix(f,vec3(.90,.86,.72),max(strich,mitte)*sperre*(.66+.3*wolke));
			f*=1.-.27*smoothstep(4.92,5.55,x);
			rauheit=.76-.18*spur;
		}
	} else if (art==3 || art==4){
		float wolke=fleck(boden*.05)*.6+fleck(boden*.49)*.4;
		float fein=korn(floor(boden*13.))-.5;
		f*=.86+wolke*.25+fein*.22*nah;
		if(art==4){
			float reihe=sin((boden.x+boden.y*.16)*10.);
			float traktorspur=smoothstep(.15,.43,abs(abs(mod(boden.x+boden.y*.16,17.)-8.5)-.8));
			f*=.89+.11*traktorspur+reihe*.15*fern;
		}
	} else if(art==5){
		vec2 ziegel=vec2(abs(wandachse.x)>.7 ? ort.z:ort.x,ort.y)*vec2(2.85,7.1);
		ziegel.x+=.5*mod(floor(ziegel.y),2.);
		float m=min(fract(ziegel.x),fract(ziegel.y));
		f*=1.+(korn(floor(ziegel))-.5)*.24*fern;
		f=mix(f,vec3(.77,.7,.61),.3*(1.-smoothstep(.03,.13,m))*fern);
	} else if(art==6){
		f+=vec3(.10,.17,.22)*smoothstep(.1,.8,-VIEW.y);
		rauheit=.24;
	} else if(art==7){
		licht=.6;
	} else if(art==8){
		float rippe=sin(ort.z*17.+ort.x*.5);
		f*=.97+rippe*.085*fern;
	} else if(art==9){
		float wellen=sin(ort.z*6.5+ort.x*2.7+TIME*1.26+sin(ort.x*1.55+TIME*.75)*2.);
		f+=vec3(.08,.14,.12)*wellen*fern*.53;
		rauheit=.16;
	}
	if(!OUTPUT_IS_SRGB){ f=pow(max(f,vec3(0.)),vec3(2.2)); }
	ALBEDO=f;
	ROUGHNESS=rauheit;
	EMISSION=f*licht;
}
