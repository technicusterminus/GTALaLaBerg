shader_type spatial;
render_mode unshaded, skip_vertex_transform, shadows_disabled;

global uniform vec4 sonnenwind;
global uniform float naesse;
global uniform float nacht;
uniform sampler2D struktur : filter_linear_mipmap, repeat_enable;
varying vec3 landschaft;
varying vec3 hang;
varying float tiefe;

void vertex() {
	landschaft = VERTEX;
	hang = NORMAL;
	vec3 blick = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float meter = length(blick);
	tiefe = smoothstep(4100.0, 36900.0, meter);
	// Nur den Tiefenwert in die letzte Scheibe des Sichtbereichs verlegen.
	// Blickwinkel und Parallaxe bleiben die der echten Position. Die Kamera
	// behält die hohe Tiefengenauigkeit für Pflaster, Markierungen und Wasser.
	POSITION = PROJECTION_MATRIX * vec4(blick, 1.0);
	float z = mix(0.00000094, 0.00000012, tiefe);
	POSITION.z = POSITION.w * (CLIP_SPACE_FAR + (1.0 - CLIP_SPACE_FAR) * z);
	// Den vorhandenen Wetterdunst an den letzten sichtbaren Hektar anschließen.
	VERTEX = blick * (mix(3020.0, 4860.0, tiefe) / meter);
}

float streuung(vec2 zelle) {
	vec3 q = fract(zelle.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	// Wo im Steigflug der Horizont unter die Kamera fällt, die Flur entlang
	// des Blickstrahls auf Talhöhe abbilden. So gibt es keine senkrechten Felder.
	vec3 strahl = landschaft - CAMERA_POSITION_WORLD;
	float tal = 1.0 - smoothstep(-78.0, 24.0, landschaft.y);
	float anteil = clamp((CAMERA_POSITION_WORLD.y - 34.0) / max(1.0, -strahl.y), 0.1, 1.0);
	vec2 ort = CAMERA_POSITION_WORLD.xz + strahl.xz * mix(1.0, anteil, tal);
	vec2 welle = texture(struktur, ort * 0.000038).rg;
	float bruch = texture(struktur, ort * 0.00028).r;
	float hain = smoothstep(0.43, 0.63, welle.r + 0.39 * (bruch - 0.5));
	vec2 flur = mat2(vec2(0.917, 0.399), vec2(-0.399, 0.917)) * ort;
	flur = (flur + 170.0 * welle) / vec2(295.0, 138.0);
	float korn = streuung(floor(flur));
	float scharf = 1.0 - smoothstep(0.35, 1.15, length(fwidth(flur)));
	vec3 gras = mix(vec3(0.093, 0.148, 0.049), vec3(0.295, 0.228, 0.103), mix(0.36, korn, scharf));
	vec3 wald = vec3(0.029, 0.071, 0.048) * (0.53 + bruch);
	float berg = smoothstep(208.0, 890.0, landschaft.y);
	vec3 grund = mix(gras, wald, max(hain, berg));
	// In hellen Tallichtungen bleiben kleine Gruppen von Dächern und in
	// der Dämmerung einzelne warme Fenster als Teil des Bodens sichtbar.
	float dorf = (1.0 - smoothstep(0.255, 0.33, welle.r)) * (1.0 - berg);
	float dach = smoothstep(0.51, 0.74, bruch) * dorf;
	grund = mix(grund, vec3(0.31, 0.196, 0.13), dach);
	vec3 n = normalize(mix(hang, vec3(0.0, 1.0, 0.0), max(tal, 0.42 * (1.0 - berg))));
	float kalke = smoothstep(870.0, 1560.0, landschaft.y + 530.0 * (bruch - 0.4) - 330.0 * n.y);
	vec3 kalk = mix(vec3(0.128, 0.151, 0.178), vec3(0.42, 0.405, 0.37), welle.r * bruch + 0.22);
	float firn = smoothstep(1940.0, 2350.0, landschaft.y + 670.0 * (bruch - 0.55) - 480.0 * (1.0 - n.y));
	grund = mix(mix(grund, kalk, kalke), vec3(0.76, 0.80, 0.89), firn);
	float licht = max(0.0, dot(n, sonnenwind.xyz));
	float tag = smoothstep(-0.11, 0.23, sonnenwind.y);
	float gold = (1.0 - smoothstep(0.0, 0.43, sonnenwind.y)) * tag;
	vec3 sonnig = mix(vec3(1.14, 1.03, 0.89), vec3(1.48, 0.672, 0.28), gold);
	vec3 farbe = grund * (vec3(0.23, 0.34, 0.49) + sonnig * licht * (1.0 - naesse * 0.85));
	vec3 luft = mix(vec3(0.30, 0.457, 0.65), vec3(0.71, 0.417, 0.259), gold);
	farbe = mix(farbe, luft, 0.13 + 0.44 * tiefe + 0.17 * naesse);
	farbe *= mix(vec3(0.013, 0.021, 0.05), vec3(1.0), tag);
	farbe += vec3(0.182, 0.076, 0.021) * dach * nacht * smoothstep(0.62, 0.77, bruch);
	ALBEDO = OUTPUT_IS_SRGB ? pow(farbe, vec3(1.0 / 2.2)) : farbe;
}
