shader_type spatial;
// Durchgehende Projektion über Putzfelder, Laibungen und Giebel in Hauskoordinaten.
uniform vec4 farbe : source_color;
uniform sampler2D struktur : repeat_enable, filter_linear_mipmap_anisotropic;
uniform mat4 haus;
uniform float traufe;
varying vec3 lokal;

void vertex() {
	vec4 welt = MODEL_MATRIX*vec4(VERTEX,1.0);
	lokal = (haus*welt).xyz;
}

void fragment() {
	vec2 ort = vec2(lokal.x+lokal.z,lokal.y);
	vec2 versatz = haus[3].xy*0.135;
	vec2 uv = ort*0.355 + versatz;
	float kies = texture(struktur,uv*3.37).g;
	float putz = texture(struktur,uv).r;
	float waschung = texture(struktur,ort*vec2(0.58,0.142)-versatz).r;
	float regen = clamp(0.92-waschung,-0.04,0.32);
	float schmutz = 1.0-smoothstep(0.16,0.90+regen*2.2,lokal.y);
	float gesims = exp(-max(0.0,traufe-lokal.y)*4.6)*step(lokal.y,traufe);
	float rand = smoothstep(0.01,0.15,0.41-lokal.z);
	vec3 ton = farbe.rgb * clamp(1.035+1.10*(putz-0.92)+0.65*(kies-0.87)-0.78*regen,0.55,1.12);
	ton *= 1.0-0.21*gesims-0.10*rand-0.25*schmutz;
	ALBEDO = mix(ton,ton*vec3(0.76,0.75,0.59),schmutz);
	ROUGHNESS = 0.86+0.11*schmutz;
	SPECULAR = 0.19;
}
