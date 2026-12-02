shader_type spatial;
render_mode cull_disabled;
uniform float welle = 0.0;
uniform bool sportbecken = false;
varying vec2 ort;

void vertex() { ort=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz; }

void fragment() {
	vec2 p=ort*vec2(2.8,3.4);
	float a=sin(p.x+p.y*0.63+TIME*1.6+0.55*sin(p.y*1.8));
	float b=sin(p.y-p.x*0.48-TIME*1.2+0.8*sin(p.x));
	float kaustik=pow(max(0.0,1.0-abs(a+b)*0.91),8.0);
	float nah=1.0-smoothstep(0.14,0.62,length(fwidth(p)));
	float flanke=pow(1.0-clamp(dot(normalize(NORMAL),VIEW),0.0,1.0),3.8);
	vec3 farbe=mix(vec3(0.018,0.25,0.34),vec3(0.071,0.45,0.50),0.50+0.22*a*b);
	if (sportbecken) {
		vec2 d=ort-vec2(-263.41,-83.27)+vec2(a,b)*0.033;
		vec2 richtung=normalize(vec2(36.18,33.43));
		float s=dot(d,richtung);
		float q=dot(d,vec2(-richtung.y,richtung.x));
		float mitte=abs(fract(q/(20.70/8.0))-0.5)*(20.70/8.0);
		float endlinie=min(abs(s-1.75),abs(s-47.51));
		float marke=max((1.0-smoothstep(0.085,0.14,mitte))*step(1.75,s)*step(s,47.51),
			(1.0-smoothstep(0.08,0.14,endlinie))*(1.0-smoothstep(0.38,0.48,mitte)));
		farbe=mix(farbe,vec3(0.016,0.13,0.19),marke*(1.0-flanke)*0.73);
	}
	ALBEDO=mix(farbe,vec3(0.30,0.48,0.55),flanke*0.67)+vec3(0.12,0.13,0.10)*kaustik*nah;
	NORMAL_MAP=vec3(0.5+0.055*a+0.065*welle*sin(p.y*0.32-TIME),0.5+0.048*b,0.99);
	ROUGHNESS=0.17;
	SPECULAR=0.76;
}
