shader_type sky;
render_mode use_half_res_pass;

uniform vec3 zenit : source_color = vec3(0.12, 0.33, 0.78);
uniform vec3 horizont : source_color = vec3(0.60, 0.75, 0.93);
uniform vec3 boden : source_color = vec3(0.32, 0.30, 0.27);
uniform float wolken_menge : hint_range(0.0, 1.0) = 0.45;
// Helligkeit der Wolken (scripts/wetter.gd): 1 am Tag, dunkel bei Regen und in der Nacht.
uniform float stadtglanz = 0.0;
uniform float wolkenzeit = 0.0;
uniform float wolken_licht = 1.0;

// Fünf vorberechnete Rauschebenen. Bewegung, Wolkenhöhe, Lichtkante
// und Schlechtwetterfront werden weiterhin für die aktuelle Blickrichtung bestimmt.
uniform sampler2D wolkenfeld : repeat_enable, filter_linear_mipmap;

float fbm(vec2 p) {
	return texture(wolkenfeld, p / 32.0).r;
}

// Sonnenhöhe bleibt auch erhalten, wenn das gerichtete Licht nachts
// zum Mond wechselt. Sterne und Wolken bewegen sich unabhängig davon.
uniform vec3 sonnenweg = vec3(0.0,1.0,0.0);
uniform float sternzeit = 0.0;

// Stereographisches Himmelsgewölbe ohne Naht am Nordmeridian.
// Die Sternkarte dreht sich um den Pol, die Sichtbarkeit folgt der Dunstschicht.
float sterne(vec3 d) {
	vec3 pol = vec3(0.0,0.744,-0.668);
	float a = cos(sternzeit);
	vec3 r = d*a+cross(pol,d)*sin(sternzeit)+pol*dot(pol,d)*(1.0-a);
	vec2 p = vec2(r.x,dot(r,vec3(0.0,0.668,0.744)))*168.0/max(0.18,1.0+dot(r,pol));
	vec3 zufall = fract(floor(p).xyx*vec3(0.1031,0.1030,0.0973));
	zufall += dot(zufall,zufall.yzx+33.33);
	vec3 h = fract((zufall.xxy+zufall.yzz)*zufall.zyx);
	vec2 offset = fract(p)-0.18-0.64*h.xy;
	float radius = clamp(fwidth(p.x)*0.65,0.064,0.26);
	float punkt = 1.0-smoothstep(0.0,radius,length(offset));
	return punkt*step(0.976,h.z)*mix(0.05,0.78,pow(h.z,83.0))*min(1.0,0.14/radius);
}

// Mehrere Schnitte durch eine gemeinsame Wolkenbank, vom oberen
// beleuchteten Rand bis zur dunklen Basis. Alpha verdeckt Mond und Sterne.
vec4 wolkenhimmel(vec3 d) {
	float h = max(0.0,d.y);
	float abend = (1.0-smoothstep(0.0,0.155,abs(sonnenweg.y+0.036)))*(1.0-0.76*smoothstep(0.5,1.0,wolken_menge));
	float westen = clamp(0.48+0.52*dot(d.xz,sonnenweg.xz),0.0,1.0);
	float dunkel = 1.0-smoothstep(-0.17,0.015,sonnenweg.y);
	vec3 c = mix(horizont,zenit,pow(h,mix(0.53,0.39,smoothstep(0.08,0.48,sonnenweg.y))));
	float glanz = abend*(0.3+westen*0.7);
	c = mix(c,mix(vec3(0.27,0.122,0.183),vec3(0.92,0.324,0.115),westen*westen),
		glanz*exp(-h*3.4)*0.82);
	c += vec3(0.09,0.034,0.036)*abend*exp(-12.0*abs(h-0.16));
	// Über dem Zentrum hellt der Himmel in Bodennähe stärker auf.
	float stadt = stadtglanz;
	vec3 dunst = vec3(0.064,0.033,0.015)*dunkel*exp(-h*6.0)*(0.21+0.79*stadt);
	c += dunst;
	if (d.y<=0.0) {
		return vec4(mix(c,boden*wolken_licht,clamp(-d.y*5.0,0.0,1.0)),1.0);
	}
	vec2 grund = d.xz/sqrt(h*h+0.043);
	vec2 wind = wolkenzeit*vec2(0.0045,0.0018);
	vec2 uv = grund*1.62+wind;
	float schleier = smoothstep(0.50,0.75,fbm(grund*vec2(0.69,3.05)+wind*0.43+17.3))*smoothstep(0.02,0.38,h);
	c=mix(c,vec3(0.76,0.81,0.93)*wolken_licht,schleier*0.24);
	float wirbel=fbm(uv.yx*4.1+wind*0.38+vec2(3.1,7.8))-0.5;
	float fein=(fbm(uv*12.9+wirbel*0.24)-0.5)*0.13;
	vec2 q=uv+vec2(wirbel*0.16,fein*0.46);
	float grenze=0.661-0.25*wolken_menge;
	float basis=fbm(q)+wirbel*0.24+fein;
	float bauch=fbm(q+grund*0.085)+wirbel*0.17+fein*0.45;
	float gipfel=fbm(q+grund*0.175)+wirbel*0.15+fein*0.76-0.055;
	float masse=max(max(basis,bauch),gipfel);
	float dichte=smoothstep(grenze-0.048,grenze+0.089,masse);
	float kern=smoothstep(grenze-0.04,grenze+0.14,0.59*basis+0.41*bauch);
	float schirm=fbm(q+LIGHT0_DIRECTION.xz*0.20);
	float rand=clamp(0.52+4.0*(masse-schirm)-0.55*kern,0.0,1.0);
	float krone=smoothstep(-0.035,0.072,gipfel-basis);
	vec3 schatten=mix(vec3(0.68,0.755,0.88),vec3(0.28,0.345,0.46),kern);
	// Wasserdampf streut kühles Himmelslicht an der Unterseite.
	schatten *= mix(vec3(1.0),vec3(0.74,0.81,0.94),smoothstep(0.1,0.5,sonnenweg.y)*(1.0-wolken_menge));
	vec3 tageslicht=mix(schatten,vec3(1.48,1.41,1.35),clamp(rand+krone*0.46,0.0,1.0))*wolken_licht;
	vec3 abendlicht=mix(vec3(0.102,0.079,0.132),vec3(0.81,0.328,0.23),clamp(rand*0.77+krone*0.42,0.0,1.0));
	vec3 wolke=mix(tageslicht,abendlicht*(0.59+westen*0.67),glanz)+dunst*0.84;
	wolke+=vec3(0.055,0.058,0.076)*dunkel*pow(max(0.0,dot(d,LIGHT0_DIRECTION)),9.0)*rand;
	float regen=smoothstep(0.8,1.0,wolken_menge);
	dichte=max(dichte,regen*(0.78+0.22*basis));
	dichte*=smoothstep(0.012,0.14,h);
	return vec4(mix(c,wolke,dichte),clamp(dichte+0.29*schleier+regen*0.25,0.0,1.0));
}

void sky() {
	vec3 d=EYEDIR;
	if (AT_HALF_RES_PASS) {
		vec4 himmel=wolkenhimmel(d);
		COLOR=himmel.rgb;
		ALPHA=himmel.a;
	} else {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// Dort gibt es keinen Durchgang in halber Auflösung, HALF_RES_COLOR bliebe weiß.
		vec4 wolken=wolkenhimmel(d);
#else
		vec4 wolken=HALF_RES_COLOR;
#endif
		vec3 c=wolken.rgb;
		float frei=1.0-wolken.a;
		float s=clamp(dot(d,LIGHT0_DIRECTION),0.0,1.0);
		float nacht=1.0-smoothstep(-0.18,-0.025,sonnenweg.y);
		if (sonnenweg.y < -0.05234) {
			float r=length(d-LIGHT0_DIRECTION);
			float scheibe=1.0-smoothstep(0.0072,0.0094,r);
			c+=vec3(1.0,0.938,0.815)*nacht*frei*(scheibe*3.2+0.104*exp(-r*22.0)+0.017*exp(-r*4.0));
			if (!AT_CUBEMAP_PASS) {
				c+=vec3(0.82,0.89,1.0)*sterne(d)*smoothstep(0.10,0.50,d.y)*nacht*frei;
			}
		} else {
			float halo=pow(s,12.0)*0.14+pow(s,96.0)*0.31;
			c+=LIGHT0_COLOR*LIGHT0_ENERGY*(pow(s,7000.0)*40.0*frei*frei+halo*mix(0.17,1.0,frei));
		}
		COLOR=c;
	}
}
