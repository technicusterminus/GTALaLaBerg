shader_type spatial;

uniform vec4 farbe : source_color = vec4(0.8, 0.75, 0.67, 1.0);
varying vec3 punkt;

float korn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 t = fract(sin(vec4(dot(i, vec2(21.7, 63.8)), dot(i + vec2(1, 0), vec2(21.7, 63.8)),
		dot(i + vec2(0, 1), vec2(21.7, 63.8)), dot(i + vec2(1, 1), vec2(21.7, 63.8)))) * 4721.51);
	return mix(mix(t.x, t.y, f.x), mix(t.z, t.w, f.x), f.y);
}

void vertex() {
	punkt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Metrische Projektion auch auf schraegen Platzfronten. Eine feste
	// Diagonale streckt den Putz auf den quer dazu stehenden Waenden.
	vec3 normal_welt = mat3(INV_VIEW_MATRIX)*NORMAL;
	vec2 p = vec2(abs(normal_welt.x)>abs(normal_welt.z) ? punkt.z : punkt.x,punkt.y);
	float sorte = fract(dot(floor(farbe.rgb*127.0),vec3(0.213,0.537,0.321)));
	float nah = 1.0-smoothstep(19.0,72.0,length(VERTEX));
	float wolke = korn(p*vec2(0.39,0.57)+sorte*5.0)-0.5;
	float lasur = korn(p*vec2(2.1,0.73))-0.5;
	float fein = 1.0-smoothstep(0.008,0.032,max(fwidth(p.x),fwidth(p.y)));
	float struktur = (korn(p*mix(29.0,58.0,sorte))-0.5)*fein;
	float lauf = smoothstep(0.63,0.95,korn(p*vec2(6.4,0.58)));
	float patina = (0.17*wolke+0.13*lasur-0.085*lauf)*(0.66+0.64*sorte);
	ALBEDO = farbe.rgb * (0.99+nah*patina+0.17*struktur);
	ROUGHNESS = 0.86+0.085*struktur+0.055*lasur;
}
