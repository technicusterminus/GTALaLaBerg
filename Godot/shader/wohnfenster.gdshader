shader_type spatial;
uniform bool strukturglas = false;
global uniform float nacht;
global uniform float naesse;

// Lokale Koordinaten der Einheitsscheibe bleiben über alle MultiMesh-Instanzen stabil.
varying vec2 scheibe;
varying vec3 ort;
varying flat vec3 rechts;
varying flat vec3 aussen;
varying flat float muster;

void vertex() {
	scheibe = VERTEX.xy + 0.5;
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rechts = normalize(MODEL_MATRIX[0].xyz);
	aussen = normalize(MODEL_MATRIX[2].xyz);
	vec3 h = fract(floor(MODEL_MATRIX[3].xyz * 3.0) * vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx + 33.33);
	muster = fract((h.x+h.y)*h.z);
}

#include "res://shader/wohnraum.gdshaderinc"

void fragment() {
	vec3 blick = normalize(CAMERA_POSITION_WORLD - ort);
	float frontal = max(0.25, dot(blick, aussen));
	vec2 versatz = vec2(dot(blick, rechts), blick.y) / frontal;
	wohnraum(scheibe, versatz, frontal, reflect(-blick, aussen).y, muster, strukturglas, nacht, ALBEDO, EMISSION);
	ROUGHNESS = (strukturglas ? 0.38 : 0.22) * (1.0 - naesse*0.27);
	SPECULAR = 0.66;
}
