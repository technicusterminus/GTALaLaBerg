shader_type spatial;
render_mode cull_disabled;
global uniform float naesse;
uniform sampler2D achse : filter_linear, repeat_disable;
varying vec2 ort;

void vertex() {
	ort = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}

float korn(vec2 p) {
	vec3 z=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	z+=dot(z,z.yzx+33.33);
	return fract((z.x+z.y)*z.z);
}

void fragment() {
	// Lage, Steigung dx/dz und Bogenlänge im Abstand von zwei Metern.
	vec3 p = texture(achse,vec2(((ort.y-270.0)*0.5+0.5)/float(textureSize(achse,0).x),0.5)).rgb;
	float quer = (ort.x-p.x)*inversesqrt(1.0+p.y*p.y);
	float s = p.z + quer*p.y;
	float q = abs(quer);
	float breite = max(0.008,0.55*fwidth(quer));
	float ds = max(0.01,0.55*fwidth(s));
	float nah = 1.0-smoothstep(0.018,0.092,length(fwidth(ort)));
	float stein = (korn(floor(ort*17.0))-0.5)*nah;
	vec3 c = vec3(0.134,0.117,0.103)*(1.0+stein*0.93);
	float stahl = 0.0;
	if (ort.y>=270.0 && ort.y<=2179.0) {
		float holz = (1.0-smoothstep(0.11-ds,0.11+ds,abs(fract(s/0.61)-0.5)*0.61))
				*(1.0-smoothstep(1.23-breite,1.23+breite,q));
		float abstand = abs(q-0.7525);
		float rost = 1.0-smoothstep(0.078-breite,0.078+breite,abstand);
		stahl = 1.0-smoothstep(0.032-breite,0.032+breite,abstand);
		c = mix(c,vec3(0.074,0.055,0.039)*(1.0+stein*0.26),holz);
		c = mix(c,vec3(0.071,0.035,0.022),rost);
		c = mix(c,vec3(0.32,0.315,0.296),stahl);
	}
	ALBEDO = c*(1.0-0.25*naesse);
	ROUGHNESS = mix(0.91,0.39,stahl)-0.19*naesse;
	METALLIC = stahl*0.7;
}
