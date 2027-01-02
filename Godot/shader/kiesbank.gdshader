shader_type spatial;
render_mode cull_disabled;
// Westhang und Altstadtufer. Am Kai folgt die Textur der geneigten Kiesfläche.
global uniform float naesse;
uniform bool am_kai = false;
varying vec3 welt;
varying float wasserabstand;
#include "res://shader/lechkante.gdshaderinc"
float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float wert(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),
			mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)),f.x),f.y);
}
#include "res://shader/fotoboden.gdshaderinc"

void vertex() {
	welt = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wasserabstand = am_kai ? UV2.x : welt.y-westpegel(welt.z);
}

void fragment() {
	float d = length(VERTEX);
	vec2 ort = am_kai ? UV : welt.xz;
	float mass = am_kai ? 1.62 : 2.3;
	vec3 r = fotorelief(ort,FOTO_FLUSSKIES,mass);
	float nass = spritzwasser(wasserabstand*(am_kai ? 0.62 : 1.0), r.z);
	float licht = am_kai ? UV2.y : 0.6+0.8*dot(COLOR.rgb,vec3(0.333));
	vec3 grund = mix(vec3(0.210,0.195,0.166),vec3(0.074,0.098,0.082),nass);
	vec3 kies = grund*licht*fotokorn(ort,FOTO_FLUSSKIES,mass);
	if (am_kai) {
		// Feuchter Bewuchs wächst vom Mauersockel in einzelnen Flecken hangabwärts.
		float bewuchs = (1.0-smoothstep(0.47,0.94,licht)) * smoothstep(0.25,0.64,wert(welt.xz*1.7)+r.x*0.32);
		kies = mix(kies,vec3(0.072,0.085,0.031)*(0.72+0.6*r.z),bewuchs);
	}
	ALBEDO = kies*(1.0-0.32*naesse*(1.0-nass));
	ROUGHNESS = clamp(r.z,0.5,1.0)*(1.0-0.55*max(nass,naesse));
	SPECULAR = mix(0.3,0.4,nass);
	vec3 korn = am_kai ? TANGENT*r.x+BINORMAL*r.y : mat3(VIEW_MATRIX)*vec3(r.x,0.0,r.y);
	NORMAL = normalize(NORMAL+korn*0.9*(1.0-smoothstep(18.0,45.0,d)));
}
