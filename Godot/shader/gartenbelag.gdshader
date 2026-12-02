shader_type spatial;
uniform int art = 0;
varying vec3 welt;

float korn(vec2 z) {
	vec3 h=fract(vec3(z.xyx)*vec3(0.1031,0.1030,0.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

void vertex() { welt=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }

void fragment() {
	vec2 p=welt.xz;
	float mm=length(fwidth(p));
	float sand=(korn(floor(p*135.0))-0.5)*(1.0-smoothstep(0.004,0.019,mm));
	float wolke=sin(p.x*3.3+cos(p.y*2.8))*sin(p.y*4.1-p.x);
	vec3 grund;
	if (art==0) {
		// Versetzte, leicht abgeflachte Kiesel. Die Fugen verschwinden in der Ferne.
		vec2 r=p*vec2(45.0,59.0);
		r.x+=0.52*mod(floor(r.y),2.0);
		float farbe=korn(floor(r));
		vec2 stein=fract(r)-0.5;
		float schatten=smoothstep(0.27,0.56,length(stein+vec2(0.04,0.10)));
		float nah=1.0-smoothstep(0.004,0.025,mm);
		grund=mix(vec3(0.20,0.18,0.15),vec3(0.40,0.37,0.31),0.5+(farbe-0.5)*nah);
		grund*=1.0-0.34*schatten*nah+0.10*wolke;
	} else if (art==1) {
		grund=vec3(0.10,0.073,0.047)*(0.94+0.20*wolke+0.43*sand);
	} else {
		grund=vec3(0.32,0.31,0.285)*(1.0+0.07*wolke+0.23*sand);
	}
	ALBEDO=grund;
	ROUGHNESS=0.93;
}
