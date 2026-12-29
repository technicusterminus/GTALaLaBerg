// Das LoD2 schliesst den Schmalzturm mit einer glatten Pyramide ab 35 m. Oberhalb von 33,2 m
// steht das Modell aus schmalzturm.gd; Stadt- und Fernshader lassen dort nichts stehen.
bool turmkopf_ersetzt(vec3 p) {
	if (p.y < 33.2) { return false; }
	vec2 d = p.xz - vec2(49.65, -18.60);
	return abs(dot(d, vec2(0.9265, 0.3763))) < 3.95 && abs(dot(d, vec2(-0.3763, 0.9265))) < 3.95;
}
