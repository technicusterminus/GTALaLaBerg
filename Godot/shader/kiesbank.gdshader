shader_type spatial;
render_mode cull_disabled;
// Kiesbank am Westufer: runde Lechkiesel, zum Wasser hin feucht und dunkler.
global uniform float naesse;
varying vec3 welt;
float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float wert(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),
			mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)),f.x),f.y);
}
#include "res://shader/fotoboden.gdshaderinc"

void vertex() { welt = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }

void fragment() {
	float d = length(VERTEX);
	vec3 grund = vec3(0.205,0.200,0.184)*(0.6+0.8*dot(COLOR.rgb,vec3(0.333)));
	ALBEDO = grund*fotokorn(welt.xz,FOTO_FLUSSKIES,2.3)*(1.0-0.35*naesse);
	vec3 r = fotorelief(welt.xz,FOTO_FLUSSKIES,2.3);
	ROUGHNESS = clamp(r.z,0.5,1.0)*(1.0-0.45*naesse);
	SPECULAR = 0.3;
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(r.x,0.0,r.y)*0.9*(1.0-smoothstep(18.0,45.0,d)));
}
