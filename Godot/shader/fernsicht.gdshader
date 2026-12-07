shader_type spatial;
render_mode cull_disabled;

global uniform float naesse;
global uniform float nacht;
varying vec3 welt;
varying vec3 relativ;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	relativ = welt - CAMERA_POSITION_WORLD;
}

void fragment() {
	int art = int(round(UV2.x));
	int wandart = int(round(UV2.y));
	vec3 n = normalize(cross(dFdx(relativ), dFdy(relativ)));
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec3 licht = vec3(0.0);
	if (art == 3 && abs(n.y) < 0.12) {
		float winkel = round(atan(n.x, -n.z) / 0.0087266) * 0.0087266;
		float u = dot(welt.xz, vec2(cos(winkel), sin(winkel)));
		float achse = mix(2.4, 2.7, smoothstep(290.0,370.0,distance(welt.xz,vec2(110.0,-40.0))));
		vec2 zelle = vec2(u / achse, (welt.y - 0.4) / 3.25);
		vec2 fw = clamp(fwidth(zelle), vec2(0.002),vec2(0.45));
		vec2 halb = wandart == 1 ? vec2(0.36,0.27) : vec2(0.475 / achse,0.24);
		vec2 fenster = 1.0 - smoothstep(halb - fw * 0.5, halb + fw * 0.5, abs(fract(zelle) - 0.5));
		float glas = fenster.x * fenster.y;
		float luma = dot(c, vec3(0.299,0.587,0.114));
		if (wandart <= 1) {
			c = mix(vec3(luma),c,0.55) * vec3(0.75,0.72,0.67);
			c = mix(c,vec3(0.12,0.15,0.17),glas);
			float wohnung = fract(sin(dot(floor(zelle),vec2(19.17,65.73)))*2375.0);
			licht = vec3(0.64,0.36,0.15) * step(0.63,wohnung) * glas * nacht;
		}
	} else if (art == 4 || art == 10) {
		c *= mix(0.84,0.74,smoothstep(0.02,0.09,c.r-c.b));
	} else if (art == 7) {
		c = vec3(0.29,0.27,0.24);
	} else if (art == 8 || art == 12) {
		c = vec3(0.16,0.19,0.20);
	}
	// Wie in der Nahansicht zur Kamera drehen: die Kreuzprodukt-Normale zeigt je nach
	// Wicklung nach unten - die Daecher lagen dann im Schatten und waren fast schwarz.
	vec3 vn = normalize(mat3(VIEW_MATRIX) * n);
	NORMAL = dot(vn, VIEW) < 0.0 ? -vn : vn;
	ALBEDO = c * (1.0 - 0.11 * naesse);
	ROUGHNESS = 0.86 - 0.23 * naesse;
	EMISSION = licht;
}
