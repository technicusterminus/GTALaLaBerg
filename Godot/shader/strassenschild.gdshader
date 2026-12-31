shader_type spatial;
// Schilder, Pfosten, Gullys und Kanaldeckel. Farbe aus der Tafel, COLOR.r = Glätte.
uniform sampler2D tafel : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 welt;

float h(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float wert(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);
}

void vertex() {
	welt = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 c = texture(tafel,UV).rgb;
	vec2 q = vec2(welt.x+welt.z,welt.y+welt.x*0.3);
	float grob = wert(q*2.3);
	// Ausgebleichte und verstaubte Stellen, je Standort verschieden.
	c = mix(c,vec3(dot(c,vec3(0.3,0.59,0.11)))*vec3(1.02,1.0,0.95),0.10+0.16*grob);
	c *= 0.86+0.16*wert(q*11.0);
	ALBEDO = c;
	ROUGHNESS = mix(0.88,0.42,COLOR.r)+0.14*(grob-0.5);
	SPECULAR = 0.4;
}
