uniform sampler2D fusswegkarte : hint_default_black, filter_linear, repeat_disable;
uniform bool fusswegflaeche = false;

vec3 rueckwegbelag(vec3 basis, vec2 p) {
	vec2 uv=(p+vec2(1770.0,590.0))/vec2(1600.0,680.0);
	if (!fusswegflaeche || any(lessThan(uv,vec2(0.0))) || any(greaterThan(uv,vec2(1.0)))) {return basis;}
	vec2 weg=texture(fusswegkarte,uv).rg;
	float nah=1.0-smoothstep(0.22,0.85,length(fwidth(p*20.0)));
	float split=(streckenkorn(floor(p*32.0))-0.5)*nah;
	float fleck=streckenkorn(floor(p*1.8))-0.5;
	vec3 asphalt=vec3(0.163,0.158,0.143)*(1.0+0.19*split+0.045*fleck);
	vec3 kies=vec3(0.31,0.276,0.211)*(1.0+0.52*split+0.10*fleck);
	return mix(mix(basis,asphalt,weg.r*0.84),kies,weg.g*0.93);
}
