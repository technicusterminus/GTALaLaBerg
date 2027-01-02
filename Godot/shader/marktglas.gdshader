shader_type spatial;
#include "res://shader/strassenspiegel.gdshaderinc"
#include "res://shader/ladenraum.gdshaderinc"
global uniform float nacht;
uniform vec2 scheibenmass = vec2(4.58,2.50);
varying vec2 feld;
varying vec3 blick;
varying flat vec3 rechts;
varying flat vec3 vorne;
varying flat float ware;
void vertex() {
	feld = VERTEX.xy/scheibenmass+0.5;
	blick = CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	rechts = normalize(MODEL_MATRIX[0].xyz);
	vorne = normalize(MODEL_MATRIX[2].xyz);
	ware = ladenzufall(floor(MODEL_MATRIX[3].xz*3.0));
}
void fragment() {
	vec3 v=normalize(blick);
	vec2 geneigt = vec2(dot(v,rechts),v.y)/max(0.23,dot(v,vorne));
	ladenraum(feld,geneigt,ware,nacht,ALBEDO,EMISSION);
	float nah = strassenspiegel(CAMERA_POSITION_WORLD-blick);
	ROUGHNESS = mix(0.32,0.085,nah);
	SPECULAR = mix(0.48,0.96,nah);
}
