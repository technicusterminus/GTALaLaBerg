shader_type spatial;

global uniform float naesse;
uniform vec4 farbe : source_color = vec4(0.8, 0.75, 0.67, 1.0);
uniform float sockel = 0.0;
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
	// Kalkputz mit flachen Kellenzügen, kleinen Poren und dunkleren Laufspuren.
	// Die Höhe ist in Metern angegeben. Ableitungen aus dem Kameraraum
	// verhindern Flimmern auf schrägen, weit entfernten Platzfronten.
	float poren = smoothstep(0.69,0.88,korn(p*37.0+sorte*3.4))*fein;
	float zug = korn(p*mix(vec2(8.0,1.2),vec2(2.1,9.4),sorte))-0.5;
	float hoehe = (struktur*0.0027+zug*0.0028-poren*0.0017)*nah;
	// Horizontale Putzquader an ausgewählten historischen Fronten.
	float reihe = (p.y-sockel)*2.24;
	float abstand = abs(fract(reihe)-0.5);
	float schatten = (1.0-smoothstep(0.009,0.028+fwidth(reihe)*0.6,abstand))*smoothstep(0.57,0.74,sorte)*nah;
	patina += 0.14*wolke*sorte-0.22*schatten;
	hoehe -= 0.012*schatten;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy,NORMAL);
	vec3 b = cross(NORMAL,dx);
	float det = dot(a,dx);
	vec3 gefaelle = (a*dFdx(hoehe)+b*dFdy(hoehe))*sign(det)/max(abs(det),1e-8);
	NORMAL = normalize(NORMAL-gefaelle/max(1.0,3.0*length(gefaelle)));
	// Spritzwasser und Kalkspuren folgen dem jeweiligen Gebäudefuß.
	float rand = (1.0-smoothstep(0.11,0.83+0.35*wolke,p.y-sockel))*nah;
	float staub = rand*clamp(0.32+0.48*lasur+lauf*0.3,0.0,1.0);
	patina -= staub*0.39;
	float film = naesse*(0.12+0.36*lauf+0.44*max(0.0,normal_welt.y));
	ALBEDO = mix(farbe.rgb,farbe.rgb*vec3(0.83,0.73,0.61),staub)*(0.971+nah*(patina+0.064*zug-0.16*poren)+0.23*struktur)*(1.0-0.29*film);
	ROUGHNESS = clamp(0.86+0.085*struktur+0.055*lasur-0.42*film,0.32,1.0);
}
