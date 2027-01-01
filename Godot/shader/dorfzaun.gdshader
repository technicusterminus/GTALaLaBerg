shader_type spatial;
render_mode cull_disabled;
// Zaunfelder von Unterdießen: Staketen, Latten und Stabgitter aus einer Fläche geschnitten.
// UV in Metern, UV2.x Höhe, UV2.y Zufall, COLOR.a Zaunart. Fern schließt sich das Feld zu einem Ton.
varying flat int art;
float h1(float i) { return fract(sin(mod(i,917.0)*12.9898+4.1)*4375.59); }
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx)*0.1031); q += dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float wert(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);
}
void vertex() { art = int(COLOR.a*255.0+0.5)/8; }
void fragment() {
	vec3 c = pow(COLOR.rgb,vec3(2.2));
	float teilung = art==2 ? 0.05 : art==1 ? 0.118 : 0.112;
	float halb = art==2 ? 0.0045 : art==1 ? 0.040 : 0.029;
	float nr = floor(UV.x/teilung);
	float q = (fract(UV.x/teilung)-0.5)*teilung+(h1(nr)-0.5)*0.008*step(float(art),1.5);
	float px = max(fwidth(UV.x),0.0005);
	float hoch = UV2.x-(art==2 ? 0.0 : 0.035*h1(nr+3.0));
	// Staketen laufen spitz zu, Latten sind oben gerundet.
	if (art==0) { hoch -= max(abs(q)-0.006,0.0)*1.25; }
	if (art==1) { hoch -= q*q*14.0; }
	float weit = smoothstep(0.35,0.9,px/teilung);
	float innen = halb-abs(q);
	if (art==2) {
		float quer = min(abs(fract(UV.y/0.2)-0.5)*0.2,abs(UV.y-UV2.x+0.01));
		innen = max(innen,0.004-quer);
	}
	float deckung = clamp(innen/px+0.5,0.0,1.0);
	float voll = clamp(2.0*halb/teilung,0.0,1.0);
	// Zu feine Felder: Anteil statt einzelner Latten, mit festem Raster statt Flimmern.
	float raster = h2(floor(FRAGCOORD.xy));
	float an = mix(step(0.5,deckung),step(raster,voll+0.12),weit);
	if (an<0.5 || UV.y>hoch) { discard; }
	float nah = 1.0-smoothstep(0.004,0.03,px);
	float maser = wert(vec2(UV.x*210.0,UV.y*5.0+h1(nr)*30.0));
	if (art<2) {
		c *= mix(1.0,0.74+0.44*h1(nr+7.0),1.0-weit);
		c *= 1.0+(maser-0.5)*0.5*nah;
		vec3 grau = vec3(dot(c,vec3(0.4,0.4,0.2)))*1.2;
		c = mix(c,grau,0.45*UV2.y*wert(vec2(UV.x*0.7,UV.y*2.0)));
		c *= mix(0.62,1.0,smoothstep(0.0,0.22,UV.y));
		c = mix(c,c*0.62,smoothstep(halb*0.55,halb,abs(q))*(1.0-weit)*nah);
		ROUGHNESS = 0.86;
	} else {
		ROUGHNESS = 0.45;
		METALLIC = 0.35;
	}
	ALBEDO = c;
}
