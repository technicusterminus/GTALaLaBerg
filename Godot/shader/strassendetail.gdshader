shader_type spatial;
render_mode cull_disabled;
// Tonnen, Kästen, Kisten und Kleinmüll. Vertexfarbe = Grundton, ihr Alpha = Anteil der
// Einzelfarbe aus INSTANCE_CUSTOM.rgb. INSTANCE_CUSTOM.a = Alter (Schmutz, Ausbleichen).
varying vec3 ort;
varying vec4 einzeln;

float h(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float wert(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);
}

void vertex() {
	ort = VERTEX;
	einzeln = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 q = vec2(ort.x+ort.z*0.8,ort.y)+einzeln.a*17.0;
	float grob = wert(q*5.0);
	float fein = wert(q*31.0);
	vec3 c = mix(COLOR.rgb,einzeln.rgb,COLOR.a);
	// Straßenstaub unten, Laufspuren von oben, matte Stellen.
	float staub = smoothstep(0.42,0.0,ort.y-grob*0.16)*(0.25+0.55*einzeln.a);
	float lauf = smoothstep(0.62,0.9,wert(vec2(q.x*23.0,ort.y*1.3)))*0.28*einzeln.a;
	c = mix(c,vec3(0.205,0.182,0.145),staub*0.62);
	c *= 1.0-lauf-0.13*(fein-0.5);
	ALBEDO = c*(0.90+0.20*grob);
	ROUGHNESS = mix(0.56,0.93,clamp(staub+grob*0.5,0.0,1.0));
	SPECULAR = 0.32;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
