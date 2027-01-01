shader_type spatial;
render_mode cull_disabled;

#include "res://shader/lechschatten.gdshaderinc"
global uniform float naesse;
global uniform float nacht;
varying vec3 welt;
varying vec3 relativ;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	relativ = welt - CAMERA_POSITION_WORLD;
}

void fragment() {
	// Blöcke an den beiden Toren behalten auch in der Ferne den Nahshader.
	// haeuserblock.gd schließt sie vor Erzeugung dieser zweiten Instanz aus.
	int art = int(round(UV2.x));
	int wandart = int(round(UV2.y));
	vec3 n = normalize(cross(dFdx(relativ), dFdy(relativ)));
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec3 licht = vec3(0.0);
	if (art == 3 && abs(n.y) < 0.12) {
		float winkel = round(atan(n.x, -n.z) / 0.0087266) * 0.0087266;
		float u = dot(welt.xz, vec2(cos(winkel), sin(winkel)));
		float achse = distance(welt.xz,vec2(110.0,-40.0)) < 330.0 ? 2.4 : 2.7;
		vec2 zelle = vec2(u / achse, (welt.y - 0.4) / 3.25);
		vec2 fw = clamp(fwidth(zelle), vec2(0.002),vec2(0.45));
		vec2 halb = wandart == 1 ? vec2(0.36,0.27) : vec2(0.475 / achse,0.24);
		vec2 fenster = 1.0 - smoothstep(halb - fw * 0.5, halb + fw * 0.5, abs(fract(zelle) - 0.5));
		float glas = fenster.x * fenster.y * step(0.1, abs(UV2.y - 0.25));   // WandBlind: kein Fenster
		float luma = dot(c, vec3(0.299,0.587,0.114));
		if (wandart <= 1) {
			// Farbabstand der Häuser bis zum Horizont erhalten. Licht und
			// Verschattung bleiben je Fenster stabil, auch in Bewegung.
			c = mix(vec3(luma),c,0.78) * mix(vec3(0.81,0.79,0.74),vec3(0.93,0.90,0.82),smoothstep(290.0,370.0,distance(welt.xz,vec2(110.0,-40.0))));
			vec3 h = fract(floor(zelle).xyx * vec3(0.1031,0.1030,0.0973));
			h += dot(h,h.yzx+33.33);
			float wohnung = fract((h.x+h.y)*h.z);
			vec3 scheibe = mix(vec3(0.076,0.097,0.105),vec3(0.21,0.265,0.31),wohnung);
			// Heller Rahmen und dunklere Laibung bleiben auch unter einem Pixel weich.
			vec2 rand = abs(fract(zelle)-0.5)-halb;
			vec2 band = 1.0-smoothstep(-fw,fw,rand-vec2(0.052,0.035));
			float rahmen = max(0.0,band.x*band.y-glas)*step(0.1,abs(UV2.y-0.25));
			c = mix(c,vec3(0.79,0.745,0.63),rahmen*0.62);
			c = mix(c,scheibe*0.71,glas);
			licht = vec3(0.64,0.36,0.15) * step(0.63,wohnung) * glas * nacht;
		}
	} else if (art == 4 || art == 10) {
		float ton = smoothstep(0.02,0.09,c.r-c.b);
		// Alterung in zusammenhängenden Tonziegelfeldern.
		float brand = sin(dot(welt.xz,vec2(1.13,0.47))+welt.y*1.9)
			* sin(dot(welt.xz,vec2(-0.34,0.61)));
		c *= mix(vec3(0.84),vec3(0.64,0.43,0.35)*(1.0+0.115*brand),ton);
	} else if (art == 7) {
		c = vec3(0.29,0.27,0.24);
	} else if (art == 8 || art == 12) {
		c = vec3(0.16,0.19,0.20);
	}
	// Wie in der Nahansicht zur Kamera drehen: die Kreuzprodukt-Normale zeigt je nach
	// Wicklung nach unten - die Daecher lagen dann im Schatten und waren fast schwarz.
	vec3 vn = normalize(mat3(VIEW_MATRIX) * n);
	NORMAL = dot(vn, VIEW) < 0.0 ? -vn : vn;
	ALBEDO = c * (1.0 - 0.11 * naesse) * lechschatten(welt,length(relativ));
	ROUGHNESS = 0.86 - 0.23 * naesse;
	EMISSION = licht;
}
