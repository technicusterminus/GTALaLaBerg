shader_type spatial;
global uniform float naesse;
uniform sampler2D struktur : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool birke;
varying vec3 lokal;

void vertex() {
	lokal = VERTEX;
	lokal.xz += fract(MODEL_MATRIX[3].xz*0.381);
}

void fragment() {
	// Zwei Projektionen am Stamm. Die Rillen laufen an der Birke quer.
	vec2 uv = vec2(lokal.x+lokal.z*0.47,lokal.y);
	vec2 achsen = birke ? vec2(0.32,1.65) : vec2(1.31,0.21);
	float schale = texture(struktur,uv*achsen).r;
	float korn = texture(struktur,vec2(lokal.z-lokal.x*0.38,lokal.y)*achsen*3.4).r;
	float riss = smoothstep(0.56,0.71,schale*0.62+korn*0.38);
	vec3 holz = birke ? vec3(0.61,0.565,0.47) : vec3(0.155,0.118,0.081);
	float moos = 1.0-smoothstep(0.0,0.52,lokal.y+schale*0.27);
	vec3 farbe = mix(holz,vec3(0.071,0.084,0.039),moos*0.7);
	ALBEDO = farbe*(0.56+0.97*korn-0.69*riss)*(1.0-0.31*naesse);
	ROUGHNESS = 0.89+0.10*riss-0.22*naesse;
	SPECULAR = 0.18;
}
