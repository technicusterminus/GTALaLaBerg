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
	vec2 versatz = haus[3].xz*0.135;
	float feld = fract(dot(floor(haus[3].xz),vec2(0.618,0.173)));
	vec2 uv = ort*mix(0.217,0.374,feld) + versatz;
	float kies = texture(struktur,uv*3.37).g;
	float putz = texture(struktur,uv).r;
	float waschung = texture(struktur,ort*vec2(0.58,0.142)-versatz).r;
	float regen = clamp(0.92-waschung,-0.04,0.32);
	float wolken = texture(struktur,ort*vec2(0.085,0.135)+versatz).g-0.91;
	float laeufer = texture(struktur,vec2(ort.x*1.42,ort.y*0.19)+versatz).r;
	float schlieren = smoothstep(0.022,0.135,0.918-laeufer);
	float schmutz = 1.0-smoothstep(0.16,0.90+regen*2.2,lokal.y);
	float gesims = exp(-max(0.0,traufe-lokal.y)*4.6)*step(lokal.y,traufe);
	float rand = smoothstep(0.01,0.15,0.41-lokal.z);
	vec3 ton = farbe.rgb * clamp(1.035+1.10*(putz-0.92)+0.65*(kies-0.87)-0.78*regen,0.55,1.12);
	ton *= 1.0-0.21*gesims-0.10*rand-0.25*schmutz;
	float sockel = 1.0-smoothstep(0.02,0.58+0.49*schlieren,lokal.y);
	ton *= clamp(1.01+wolken*1.68+0.85*(kies-0.90),0.75,1.12);
	ton *= 1.0-0.22*schlieren*(gesims+sockel);
	ton *= mix(vec3(1.04,1.0,0.93),vec3(0.965,0.989,1.02),feld);
	float relief = clamp((putz-0.925)*38.0,-2.5,2.5);
	float tiefe = 0.048*(1.0-smoothstep(14.0,52.0,length(VERTEX)));
	vec3 da = vec3(dFdx(relief),dFdy(relief),0.0)*tiefe;
	NORMAL = normalize(NORMAL - da + NORMAL*dot(da,NORMAL));
	ton *= 0.94 + relief*tiefe + clamp(wolken*3.1,-0.09,0.09);
	// Sonnenbleiche in grossen Feldern, gegen die Schattenseiten stumpfer.
	float bleich = smoothstep(-0.01,0.05,wolken);
	ton = mix(ton,vec3(dot(ton,vec3(0.33,0.50,0.17)))*vec3(1.12,1.07,0.95),0.28*bleich);
	ton *= 1.0-0.20*schlieren*(1.0-sockel);
	ALBEDO = mix(ton,ton*vec3(0.76,0.75,0.59),schmutz);
	ROUGHNESS = 0.86+0.11*schmutz;
	SPECULAR = 0.19;
}
