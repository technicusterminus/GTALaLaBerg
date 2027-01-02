shader_type spatial;
// Verwitterter Holzmast: senkrechte Faser, Risse, grauer Kopf, dunkler Fuß. Vertexfarbe = Grundton.
varying vec3 ort;
varying vec3 welt;
float h(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float wert(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	ort = VERTEX;
	welt = MODEL_MATRIX[3].xyz;
}
void fragment() {
	float rund = atan(ort.z,ort.x)*1.6+welt.x*0.37;
	float faser = wert(vec2(rund*14.0,ort.y*0.9));
	float riss = smoothstep(0.80,0.94,wert(vec2(rund*9.0+3.0,ort.y*0.45)));
	vec3 c = COLOR.rgb;
	float holz = step(c.b*1.25,c.r);
	c = mix(c,mix(c,vec3(0.235,0.225,0.205),smoothstep(-4.0,-0.2,ort.y)*0.7)*(0.72+0.5*faser)*(1.0-0.55*riss),holz);
	ALBEDO = c;
	ROUGHNESS = mix(0.35,0.93,holz);
	SPECULAR = 0.3;
}
