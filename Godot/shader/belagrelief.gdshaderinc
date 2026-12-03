// Tangenten für importierte Dreiecke ohne UVs. In beiden Stadthälften
// verläuft U entlang der Traufe, V an der Dachhaut abwärts.
uniform sampler2D reliefkarte : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int reliefart = 0; // Asphalt, Betonplatten, Ziegeldach
vec2 dachrichtung(vec3 nw) {
	float winkel = atan(nw.x,-nw.z);
	winkel = round(winkel*114.59156)/114.59156;
	return vec2(cos(winkel),sin(winkel));
}

void belagrelief(vec3 ort, float entfernung, mat3 ansicht, float nassanteil, inout vec3 normale) {
	if (reliefart==0 || entfernung>115.0) { return; }
	vec3 nw = normalize(transpose(ansicht)*normale);
	if (nw.y<0.12) { return; }
	vec3 rechts;
	vec3 unten;
	vec2 uv;
	float staerke;
	if (reliefart==3) {
		if (nw.y>0.985) { return; }
		vec2 r = dachrichtung(nw);
		rechts = vec3(r.x,0,r.y);
		unten = normalize(cross(nw,rechts));
		if (unten.y>0.0) { unten=-unten; }
		uv = vec2(dot(ort.xz,r)/3.6,-ort.y/2.1);
		staerke = 0.54;
	} else {
		rechts = normalize(vec3(1,0,0)-nw*nw.x);
		unten = normalize(cross(rechts,nw));
		uv = ort.xz / (reliefart==1 ? 2.8 : 2.0);
		staerke = reliefart==1 ? 0.36 : 0.28;
	}
	// Quelldaten sind DirectX-Normalen, der grüne Kanal zeigt zur nächsten Bildzeile.
	vec2 rille = texture(reliefkarte,uv).rg*2.0-1.0;
	float nah = 1.0-smoothstep(32.0,115.0,entfernung);
	normale = normalize(normale+ansicht*(rechts*rille.x+unten*rille.y)*staerke*nah*(1.0-0.42*nassanteil));
}
