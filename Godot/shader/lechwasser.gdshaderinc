#ifdef STADTWASSER
uniform sampler2D ufermaske : filter_linear, repeat_disable, hint_default_white;
#endif
// Dieselbe Wasseroberfläche auf beiden Seiten der Sektorgrenze.
// Strömung in Metern; kurzwellige Kräuselung verschwindet mit dem Pixelabstand.
void lechwasser(vec3 ort, vec3 blick, mat3 ansicht, float zeit,
		out vec3 grund, out vec3 normale, out float rau, out float wasserglanz) {
	vec2 p = ort.xz;
	float band = wert(p * vec2(0.105,0.046) + vec2(0,zeit*0.042));
	float wirbel = wert(p * 0.27 + vec2(0.02,-0.09)*zeit);
	vec2 stroemung = vec2(wert(p*0.19+vec2(zeit*0.045,5.1)),wert(p*0.14-vec2(3.7,zeit*0.053)))-0.5;
	// Kleine Strömungsfelder zerlegen lange, durchgehende Wellenkämme.
	// Das Gefälle bleibt auf beiden Seiten der Sektorgrenzen stetig.
	vec2 drift = p+vec2(0.11,0.63)*zeit;
	float fuss = max(fwidth(p.x),fwidth(p.y));
	vec2 riff = vec2(wert(drift*0.77+stroemung),wert(drift.yx*1.18+8.1))-0.5;
	p += stroemung*2.7+riff*0.89;
	vec3 phase = vec3(dot(p,vec2(0.7,2.3)),dot(p,vec2(-2.8,4.7)),dot(p,vec2(5.6,8.6)))
		+ vec3(zeit*1.6+band*7.0,zeit*2.7+wirbel*5.0,zeit*3.8+band*9.0);
	vec3 w = cos(phase) * (vec3(1.0)-smoothstep(vec3(0.35),vec3(2.6),fwidth(phase)));
	float kraft = mix(0.48,1.32,band);
	vec2 neigung = (w.x*vec2(0.011,0.018)+w.y*vec2(-0.026,0.028)+w.z*vec2(0.023,0.031))*kraft;
	neigung += riff*0.081*(1.0-smoothstep(0.3,1.45,fuss));
	neigung += (vec2(band,wirbel)-0.5)*vec2(0.052,0.061);
	normale = normalize(ansicht*vec3(-neigung.x,1,-neigung.y));
	float flach = 1.0-clamp(dot(normale,blick),0.0,1.0);
	grund = mix(vec3(0.021,0.050,0.044),vec3(0.044,0.086,0.076),band);
	grund *= 1.0-0.20*flach;
	rau = mix(0.17,0.255,wirbel);
	wasserglanz = 0.46;
#ifdef STADTWASSER
	// Das gesamte Flussbett hat eine gemeinsame Maske, auch an Kachelgrenzen.
	float tiefe = texture(ufermaske,(ort.xz+vec2(800.0,1160.0))/vec2(1024.0,3340.0)).r;
	// Jenseits der Karte würde die letzte Zeile der Maske als gerader Streifen weiterlaufen.
	tiefe = mix(tiefe,1.0,smoothstep(0.0,55.0,max(-1160.0-ort.z,ort.z-2180.0)));
	float saum = 1.0-smoothstep(0.52,0.98,tiefe+0.07*riff.x);
	// Kies scheint unter dem bewegten Flachwasser durch. Glanz bleibt erhalten.
	vec3 kies = mix(vec3(0.088,0.108,0.072),vec3(0.176,0.188,0.136),wirbel);
	grund=mix(grund,kies,saum*(0.62-0.42*flach));
	float kamm = 1.0-smoothstep(0.01,0.058,abs(tiefe-0.61-0.065*w.z));
	grund+=vec3(0.09,0.13,0.116)*kamm*smoothstep(-0.2,0.43,riff.y)*(1.0-smoothstep(0.12,0.60,fuss));
#endif
}
