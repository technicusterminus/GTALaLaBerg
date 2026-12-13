// Katharinenstraße vom Lechufer bis jenseits der Kapelle, mit weichem
// Übergang zu den rückwärtigen Gärten und den anschließenden Quartieren.
float vorstadt_abstand(vec2 p, vec2 a, vec2 b) {
	vec2 d = b-a;
	return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.0,1.0));
}

float katharinenvorstadt(vec2 p) {
	vec2 knick = vec2(-385.0,353.0);
	float d = min(vorstadt_abstand(p,vec2(-222.0,269.0),knick),
			vorstadt_abstand(p,knick,vec2(-478.0,535.0)));
	return 1.0-smoothstep(36.0,64.0,d);
}

// Decklänge auf der Dachschräge. Die Rundung überlappt die vorangehende
// Reihe auch dort, wo die Fuge im Halbverband um einen halben Stein springt.
vec3 vorstadt_ton(vec3 alt, vec3 ort, float u, float ny) {
	vec2 feld = vec2(u/0.19,ort.y/(0.157*max(0.36,sqrt(max(0.0,1.0-ny*ny)))));
	vec2 pixel = max(fwidth(feld),vec2(0.005));
	float schicht = floor(feld.y);
	float spalte = feld.x+0.5*mod(schicht,2.0);
	float x = fract(spalte)-0.5;
	float bogen = 0.88*x*x;
	float lage = fract(feld.y)-bogen;
	float vor = step(lage,0.0);
	float reihe = schicht-vor;
	float fuge = abs(fract(spalte+0.5*vor)-0.5);
	float brand = hash21(vec2(floor(spalte+0.5*vor),reihe));
	float licht = smoothstep(0.00,0.045+pixel.y,abs(lage));
	float saum = 1.0-smoothstep(0.45-pixel.x*0.25,0.50,fuge);
	float nah = 1.0-smoothstep(0.28,0.95,max(pixel.x,pixel.y));
	vec3 ton = mix(vec3(0.245,0.072,0.041),vec3(0.434,0.127,0.055),wert(ort.xz*0.057));
	ton = mix(ton,clamp(alt,vec3(0.12,0.033,0.019),vec3(0.48,0.18,0.092)),0.22);
	float patina = wert(ort.xz*0.53)*0.6+wert(ort.xz*2.44)*0.4;
	ton *= 1.02-0.28*smoothstep(0.48,0.83,patina);
	return ton*mix(0.87,(0.84+0.31*brand)*(0.50+0.50*licht)*(0.71+0.29*saum),nah);
}
