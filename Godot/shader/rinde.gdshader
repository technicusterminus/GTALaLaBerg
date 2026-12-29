shader_type spatial;
// Fotografierte Borke (Poly Haven, CC0): Lage 0 laengsrissige Laubbaumrinde,
// Lage 1 Schuppen fuer Nadelbaeume. Birken behalten ihre gerechnete Querzeichnung.
global uniform float naesse;
uniform sampler2D struktur : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rindenfarbe : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rindenrelief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool birke;
uniform bool nadelbaum;
varying vec3 lokal;
varying vec3 richtung;
varying flat float versatz;

void vertex() {
	lokal = VERTEX;
	richtung = NORMAL;
	versatz = fract(dot(MODEL_MATRIX[3].xz,vec2(0.381,0.217)));
}

void fragment() {
	float moos = 1.0-smoothstep(0.0,0.75,lokal.y+0.35*texture(struktur,lokal.xz*0.7+versatz).r);
	vec3 farbe;
	float rau = 0.92;
	if (birke) {
		vec2 uv = vec2(lokal.x+lokal.z*0.47+versatz,lokal.y);
		vec2 achsen = vec2(0.32,1.65);
		float schale = texture(struktur,uv*achsen).r;
		float korn = texture(struktur,vec2(lokal.z-lokal.x*0.38,lokal.y)*achsen*3.4).r;
		float riss = smoothstep(0.56,0.71,schale*0.62+korn*0.38);
		farbe = vec3(0.61,0.565,0.47)*(0.56+0.97*korn-0.69*riss);
		farbe = mix(farbe,vec3(0.071,0.084,0.039)*(0.6+korn),moos*0.7);
	} else {
		// Zwei Ansichten am Stamm, nach der Flaechenrichtung gemischt.
		float lage = nadelbaum ? 1.0 : 0.0;
		vec2 mass = nadelbaum ? vec2(0.95) : vec2(0.80,1.05);
		vec2 vorn = vec2(lokal.x+versatz,-lokal.y)/mass;
		vec2 seite = vec2(lokal.z-versatz,-lokal.y)/mass+0.5;
		vec2 q = pow(abs(normalize(richtung).xz)+0.001,vec2(4.0));
		float w = q.x/(q.x+q.y);
		vec3 foto = mix(texture(rindenfarbe,vec3(vorn,lage)).rgb,texture(rindenfarbe,vec3(seite,lage)).rgb,w)/0.22;
		vec3 a = texture(rindenrelief,vec3(vorn,lage)).rgb;
		vec3 b = texture(rindenrelief,vec3(seite,lage)).rgb;
		vec3 holz = nadelbaum ? vec3(0.128,0.088,0.064) : vec3(0.150,0.124,0.094);
		farbe = holz*foto;
		farbe = mix(farbe,vec3(0.066,0.082,0.030)*(0.3+0.7*foto.g),moos*0.65);
		vec3 kippe = mix(vec3(a.r*2.0-1.0,a.g*2.0-1.0,0.0),vec3(0.0,b.g*2.0-1.0,b.r*2.0-1.0),w);
		float nah = 1.0-smoothstep(12.0,38.0,length(VERTEX));
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*kippe*0.85*nah);
		rau = clamp(mix(a.b,b.b,w),0.7,1.0);
	}
	ALBEDO = farbe*(1.0-0.31*naesse);
	ROUGHNESS = rau-0.22*naesse;
	SPECULAR = 0.18;
}
