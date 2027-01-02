shader_type spatial;
#include "res://shader/strassenspiegel.gdshaderinc"
// Hofaufnahme aus dem Spiel, 116° vertikal. Parallaxe auf die Parkreihe
// und die tiefer liegende Werkstatt separat projizieren.
uniform sampler2D hof : source_color,filter_linear_mipmap,repeat_disable;
global uniform float nacht;
global uniform float naesse;
varying vec3 ort;
varying vec2 scheibe;
varying flat vec3 aussen;
varying flat vec3 rechts;
varying flat vec2 masse;

void vertex() {
	ort = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	aussen = normalize(MODEL_MATRIX[2].xyz);
	rechts = normalize(MODEL_MATRIX[0].xyz);
	masse = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	scheibe = VERTEX.xy*masse;
}

float streifen(float x,float b) {
	return 1.0-smoothstep(b,b+max(0.01,fwidth(x)),abs(x));
}

void fragment() {
	vec3 blick = normalize(CAMERA_POSITION_WORLD-ort);
	float front = max(0.12,dot(blick,aussen));
	vec3 strahl = reflect(-blick,aussen);
	vec3 delta = ort-vec3(-1462.0,24.1,-137.15);
	vec2 uv = vec2(0.5)-vec2(0.5625,1.0)*(vec2(dot(delta,rechts),delta.y)+
		vec2(dot(strahl,rechts),strahl.y)*(15.0-dot(delta,aussen))/front)/48.01;
	vec3 spiegel = texture(hof,uv,0.62).rgb;
	spiegel = mix(spiegel,vec3(0.22,0.31,0.42),smoothstep(0.43,0.51,max(abs(uv.x-0.5),abs(uv.y-0.5))));
	vec2 p = scheibe-vec2(dot(blick,rechts),blick.y)/front*2.62;
	float hoehe = p.y+masse.y*0.5;
	float pfosten = streifen(abs(p.x)-1.22,0.096);
	float regal = streifen(fract(hoehe*1.68)-0.5,0.037)*smoothstep(0.85,1.15,abs(p.x));
	float licht = streifen(hoehe-2.17,0.029)*streifen(p.x,1.13);
	vec3 raum = mix(vec3(0.050,0.044,0.036),vec3(0.012,0.024,0.092),pfosten);
	raum += regal*0.062;
	vec2 rand = masse*0.5-abs(scheibe);
	float kante = smoothstep(0.0,0.08,min(rand.x,rand.y));
	float fresnel = pow(1.0-front,3.0);
	ALBEDO = raum*(0.32+0.5*kante);
	float nah = strassenspiegel(ort);
	EMISSION = spiegel*(0.148+0.34*fresnel+0.046*naesse)*mix(0.61,1.0,kante)*(1.0-nacht*0.94)*(1.0-0.94*nah)
		+vec3(1.0,0.91,0.72)*licht*0.42;
	ROUGHNESS = mix(0.24,0.11,nah);
	SPECULAR = mix(0.47,0.92,nah);
}
