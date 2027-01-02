// Der Nahbereich benutzt das vom Renderer aufgenommene Straßenbild.
// Außerhalb des Aufnahmevolumens weich zur Fernansicht überblenden.
global uniform vec4 glasort;

float strassenspiegel(vec3 punkt) {
	vec3 abstand = abs(punkt - glasort.xyz);
	float rand = max(max(abstand.x,abstand.z),abstand.y*1.72);
	return glasort.w * (1.0 - smoothstep(11.0,21.5,rand));
}
