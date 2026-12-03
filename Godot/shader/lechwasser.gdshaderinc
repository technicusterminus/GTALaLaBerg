// Dieselbe Wasseroberfläche auf beiden Seiten der Sektorgrenze.
// Strömung in Metern; kurzwellige Kräuselung verschwindet mit dem Pixelabstand.
void lechwasser(vec3 ort, vec3 blick, mat3 ansicht, float zeit,
		out vec3 grund, out vec3 normale, out float rau, out float wasserglanz) {
	vec2 p = ort.xz;
	float band = wert(p * vec2(0.105,0.046) + vec2(0,zeit*0.042));
	float wirbel = wert(p * 0.27 + vec2(0.02,-0.09)*zeit);
	vec2 stroemung = vec2(wert(p*0.19+vec2(zeit*0.045,5.1)),wert(p*0.14-vec2(3.7,zeit*0.053)))-0.5;
	p += stroemung*2.7;
	vec3 phase = vec3(dot(p,vec2(0.7,2.3)),dot(p,vec2(-2.8,4.7)),dot(p,vec2(5.6,8.6)))
		+ vec3(zeit*1.6+band*7.0,zeit*2.7+wirbel*5.0,zeit*3.8+band*9.0);
	vec3 w = cos(phase) * (vec3(1.0)-smoothstep(vec3(0.35),vec3(2.6),fwidth(phase)));
	float kraft = mix(0.48,1.32,band);
	vec2 neigung = (w.x*vec2(0.022,0.040)+w.y*vec2(-0.032,0.042)+w.z*vec2(0.023,0.031))*kraft;
	normale = normalize(ansicht*vec3(-neigung.x,1,-neigung.y));
	float flach = 1.0-clamp(dot(normale,blick),0.0,1.0);
	grund = mix(vec3(0.019,0.084,0.074),vec3(0.040,0.151,0.128),band);
	grund *= 1.0-0.20*flach;
	rau = mix(0.17,0.255,wirbel);
	wasserglanz = 0.46;
}
