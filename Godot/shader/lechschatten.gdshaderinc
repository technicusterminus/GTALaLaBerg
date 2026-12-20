// Geometrische Dachhöhen in 50-cm-Schritten. Die regulären Sonnenschatten
// enden bei 140 m. Im Übergang auf die Silhouetten der Nachbardächer blenden.
global uniform vec4 sonnenwind;
uniform sampler2D dachhoehen : hint_default_black, filter_linear, repeat_disable;

float lechschatten(vec3 p, float entfernung) {
	float anteil = smoothstep(118.0,160.0,entfernung)
		* smoothstep(0.025,0.22,sonnenwind.y)
		* (1.0-smoothstep(453.0,490.0,max(abs(p.x),abs(p.z))));
	if (anteil<=0.0) { return 1.0; }
	vec3 strahl = sonnenwind.xyz / max(0.35,length(sonnenwind.xz));
	float schatten = 0.0;
	float weg = 1.35;
	for (int i=0; i<7; i++) {
		vec3 probe = p+strahl*weg;
		vec2 hoch = textureLod(dachhoehen,probe.xz/1024.0+0.5,0.0).rg*127.5;
		float dach = hoch.r;
		schatten = max(schatten,0.78*smoothstep(0.5,3.8,hoch.g-probe.y));
		schatten = max(schatten,smoothstep(0.46,1.35+weg*0.106,dach-probe.y));
		weg *= 1.59;
	}
	return 1.0-0.69*anteil*schatten;
}
