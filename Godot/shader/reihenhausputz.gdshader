shader_type spatial;
uniform vec4 anstrich : source_color = vec4(0.88,0.82,0.72,1.0);
uniform sampler2D putz : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float koernigkeit = 1.0;
global uniform float naesse;
varying vec2 meter;
varying float wandfuss;

void vertex() {
	// Exakt dieselbe Projektion in Tiefen- und Farbpass erzwingen.
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX,1.0));
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 laengs = normalize(MODEL_MATRIX[0].xyz);
	meter = vec2(dot(p,laengs),p.y);
	float hoehe = length(MODEL_MATRIX[1].xyz);
	// Nur die 3,03 m hohen Erdgeschossflächen haben Kontakt zum Spritzwasser.
	wandfuss = abs(hoehe-3.03)<0.015 ? p.y-MODEL_MATRIX[3].y+1.33 : 5.0;
}

void fragment() {
	// Körnung und Kellenspuren behalten beim Vorbeigehen ihre Größe in Metern.
	vec2 masstab = mix(vec2(1.65), vec2(0.82, 1.23), koernigkeit * 0.5);
	float korn = texture(putz, meter * masstab).g;
	float kalk = texture(putz, meter * vec2(0.24,0.18)).r;
	float wolke = texture(putz, meter.yx * 0.081).g;
	// putz.jpg ist fast weiss (R 236, G 229). Korn um den Messwert
	// zentrieren, damit grober Putz nicht heller wird als glatter.
	float tiefe = mix(0.052,0.088,koernigkeit * 0.5)*(1.0-smoothstep(12.0,42.0,length(VERTEX)));
	float relief = clamp((korn-0.897)*38.0,-2.5,2.5);
	float trocken = 0.93 + relief*tiefe + clamp((kalk-0.925)*3.1+(wolke-0.897)*4.0,-0.15,0.15);
	// Die Schalen sind nur wenige Zentimeter tief. Die Lichtnormale bleibt
	// unabhaengig von den Bildschirmableitungen der Putzkoernung.
	float spritzer = texture(putz,meter*vec2(0.81,0.39)).b;
	float sockel = 1.0-smoothstep(0.13,0.19,wandfuss+0.06*(spritzer-0.8));
	// Die Kelle hinterlässt leicht unterschiedlich raue Felder.
	float glatte_stelle = smoothstep(0.905,0.947,kalk);
	SPECULAR = 0.16+0.075*glatte_stelle;
	float saum = (1.0-smoothstep(0.32,0.73+0.12*kalk,wandfuss))*mix(0.45,1.0,wolke);
	vec3 mineral = mix(anstrich.rgb,anstrich.rgb*vec3(0.80,0.77,0.68),saum*(0.55+0.22*koernigkeit));
	mineral = mix(mineral,vec3(0.32,0.29,0.25),sockel);
	// Anstrich bestimmt die Putzart für alle Schalen desselben Hauses.
	float sorte=fract(dot(floor(anstrich.rgb*127.0),vec3(0.311,0.417,0.253)));
	float schlier=texture(putz,meter*mix(vec2(0.91,0.105),vec2(0.17,1.07),step(0.5,sorte))).r;
	trocken+=clamp((schlier-0.925)*9.5,-0.14,0.14)*(0.42+sorte);
	mineral=mix(mineral,mineral*vec3(0.91,0.90,0.83),smoothstep(0.66,0.96,sorte));
	ALBEDO = mineral * clamp(trocken,0.68,1.18) * (1.0-0.10*naesse);
	ROUGHNESS = mix(0.84,0.97,koernigkeit*0.5) - 0.10*naesse - 0.07*glatte_stelle;
}
