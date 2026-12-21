shader_type spatial;
render_mode cull_disabled;
global uniform float nacht;
global uniform float naesse;
uniform bool handlauf = false;
uniform bool gleisbett = false;
varying vec2 ort;
void vertex() { ort=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz; }
float korn(vec2 p) {
	vec3 z=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	z+=dot(z,z.yzx+33.33);
	return fract((z.x+z.y)*z.z);
}
void fragment() {
	float nah=1.0-smoothstep(0.22,0.80,length(fwidth(ort*28.0)));
	float kies=(korn(floor(ort*45.0))-0.5)*nah;
	float wolke=sin(ort.x*0.72+sin(ort.y*1.12))*0.014;
	ALBEDO=handlauf ? vec3(0.53,0.46,0.33) : vec3(0.248,0.237,0.21)*(0.95+0.18*kies+wolke)*(1.0-0.18*naesse);
	if (gleisbett) {
		vec3 grund = COLOR.rgb;
		// Nur die oliv markierte Böschung. Schotter, taktile Streifen und Rampe bleiben.
		if (grund.g > 0.80*grund.r && grund.b < 0.56*grund.r) {
			grund = mix(vec3(0.071,0.102,0.036),vec3(0.159,0.153,0.069),0.5+wolke*3.0);
		}
		ALBEDO=grund*(0.96+0.46*kies+wolke*2.0);
	}
	ROUGHNESS=handlauf ? 0.42 : 0.88-0.31*naesse;
	EMISSION=handlauf ? vec3(1.0,0.68,0.32)*nacht*1.8 : vec3(0.0);
}
