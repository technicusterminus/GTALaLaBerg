// Die Landsberger Stadtmauer. Das Gebäudemodell führt sie als Halle, sie stand in Trapezblech da.
// Mittellinie des Rings aus den Wänden mit Unterkante 3,8 m und ohne Dach, im Uhrzeigersinn ab Norden.
const vec2 MAUERRING[45] = vec2[45](
	vec2(44.4,-416.5),vec2(47.3,-417.3),vec2(52.4,-416.6),vec2(73.3,-416.4),vec2(100.0,-415.8),
	vec2(105.4,-416.9),vec2(109.1,-415.7),vec2(124.9,-414.7),vec2(131.5,-414.0),vec2(141.1,-407.9),
	vec2(189.0,-378.6),vec2(224.0,-357.5),vec2(227.9,-356.6),vec2(228.1,-352.3),vec2(299.5,-147.5),
	vec2(346.9,-11.0),vec2(356.7,22.0),vec2(363.7,42.5),vec2(371.0,65.5),vec2(374.0,77.0),
	vec2(376.6,89.7),vec2(379.7,106.1),vec2(376.2,110.6),vec2(381.0,114.6),vec2(379.3,136.1),
	vec2(374.5,150.0),vec2(366.1,166.6),vec2(359.8,177.0),vec2(356.1,181.1),vec2(348.1,187.8),
	vec2(337.6,194.2),vec2(323.3,199.6),vec2(223.1,222.5),vec2(199.8,229.4),vec2(170.2,247.4),
	vec2(165.4,247.6),vec2(126.1,242.3),vec2(101.9,249.6),vec2(87.4,255.5),vec2(75.6,258.8),
	vec2(54.7,261.0),vec2(49.0,262.3),vec2(35.1,271.7),vec2(30.4,274.9),vec2(20.7,281.4));

// Halbrunde Türme und Vorsprünge, sie treten bis zu 4 m aus der Mauer.
const vec2 MAUERTUERME[14] = vec2[14](vec2(258.4,-271.8),vec2(272.9,-230.6),vec2(358.8,23.2),vec2(344.7,-22.8),vec2(189.0,-380.0),vec2(151.3,-402.8),vec2(372.5,64.7),vec2(167.9,249.2),vec2(315.7,-106.2),vec2(287.4,-189.2),vec2(301.0,-147.7),vec2(330.7,-64.8),vec2(243.5,-313.0),vec2(52.9,260.9));

// Läuft je Eckpunkt einer Hallenwand, nicht je Bildpunkt.
bool an_der_stadtmauer(vec2 p) {
	if (p.x < 18.0 || p.x > 384.0 || p.y < -420.0 || p.y > 284.0) { return false; }
	for (int i = 0; i < 44; i++) {
		vec2 a = MAUERRING[i], b = MAUERRING[i+1]-a;
		vec2 d = p-a-b*clamp(dot(p-a,b)/dot(b,b),0.0,1.0);
		if (dot(d,d) < 3.2) { return true; }
	}
	for (int i = 0; i < 14; i++) {
		vec2 d = p-MAUERTUERME[i];
		if (dot(d,d) < 27.0) { return true; }
	}
	return false;
}

// Klosterformat in Lagen, unten und in Flicken Tuffquader, dazu Reste von Kalkputz,
// Rüstlöcher in Reihen und einzelne Schießscharten.
void stadtmauer(float u, float y, inout vec3 c, inout float rau, inout float spek, inout float relief) {
	vec2 fw = max(vec2(fwidth(u),fwidth(y)),vec2(0.0005));
	float gross = rauschen(vec2(u*0.13,y*0.21));
	float mittel = rauschen(vec2(u*0.61+9.0,y*0.83));
	float fein = mix(wert(vec2(u*23.0,y*23.0)),0.5,smoothstep(0.02,0.07,max(fw.x,fw.y)));
	// Ziegel 31 x 9 cm.
	vec2 z = vec2(u/0.31,y/0.09);
	z.x += 0.5*mod(floor(z.y),2.0)+0.12*(hash21(vec2(floor(z.y),3.0))-0.5);
	vec2 k = min(fract(z),1.0-fract(z))*vec2(0.31,0.09);
	float nah_z = 1.0-smoothstep(0.02,0.055,fw.y);
	float fuge_z = 1.0-smoothstep(0.004,0.010+fw.y,min(k.x,k.y));
	float ton_z = mix(0.5,hash21(floor(z)),nah_z);
	vec3 ziegel = mix(vec3(0.262,0.132,0.086),vec3(0.372,0.222,0.150),ton_z);
	ziegel = mix(ziegel,vec3(0.130,0.074,0.060),step(0.90,ton_z)*nah_z);
	ziegel = mix(ziegel,vec3(0.305,0.280,0.238),mix(0.22,fuge_z*0.85,nah_z));
	// Tuffquader 62 x 34 cm.
	vec2 t = vec2(u/0.62,y/0.34);
	t.x += 0.5*mod(floor(t.y),2.0)+0.3*hash21(vec2(floor(t.y),7.0));
	vec2 q = min(fract(t),1.0-fract(t))*vec2(0.62,0.34);
	float nah_t = 1.0-smoothstep(0.07,0.18,fw.y);
	float fuge_t = 1.0-smoothstep(0.007,0.018+fw.y,min(q.x,q.y));
	float ton_t = mix(0.5,hash21(floor(t)+31.0),nah_t);
	vec3 tuff = mix(vec3(0.262,0.243,0.200),vec3(0.372,0.352,0.300),ton_t)*(0.86+0.24*mittel);
	tuff *= 1.0-0.34*fuge_t*nah_t;
	float stein = smoothstep(0.55,0.62,gross+0.10*(mittel-0.5));
	c = mix(ziegel,tuff,stein);
	// Putzreste: helle Schollen mit dunklem Rand.
	float scholle = rauschen(vec2(u*0.29+40.0,y*0.37))+0.16*(mittel-0.5);
	float putz = smoothstep(0.615,0.635,scholle);
	c = mix(c,c*0.62,smoothstep(0.590,0.615,scholle)*(1.0-putz)*nah_t);
	c = mix(c,vec3(0.415,0.388,0.330)*(0.82+0.26*mittel),putz*0.92);
	// Rüstlöcher alle 2,6 m, in Reihen von 1,7 m.
	vec2 r = vec2(u/2.6+0.37*floor(y/1.7),y/1.7);
	vec2 lo = abs(fract(r)-0.5)*vec2(2.6,1.7);
	float loch = step(0.34,hash21(floor(r)))*(1.0-smoothstep(0.055,0.060+fw.x,max(lo.x,lo.y)));
	// Schießscharten: schmaler Schlitz mit hellen Gewänden.
	vec2 s = vec2(u/7.4,y/5.2);
	vec2 so = abs(fract(s)-0.5)*vec2(7.4,5.2);
	float da = step(0.45,hash21(floor(s)+17.0));
	float gewaende = da*(1.0-smoothstep(0.17,0.175+fw.x,so.x))*(1.0-smoothstep(0.56,0.565+fw.y,so.y));
	float schlitz = da*(1.0-smoothstep(0.045,0.050+fw.x,so.x))*(1.0-smoothstep(0.42,0.425+fw.y,so.y));
	c = mix(c,vec3(0.392,0.368,0.312)*(0.85+0.2*mittel),gewaende*0.85);
	c = mix(c,vec3(0.012),max(loch*0.92,schlitz));
	// Regenläufer, Flechten und Moos.
	float lauf = rauschen(vec2(u*1.7,y*0.11));
	c *= 1.0-0.36*smoothstep(0.52,0.80,lauf);
	c = mix(c,vec3(0.098,0.112,0.052),smoothstep(0.66,0.84,rauschen(vec2(u*0.47,y*0.62)+80.0))*0.55);
	c *= 0.86+0.28*fein;
	relief = -0.012*mix(fuge_z*nah_z,fuge_t*nah_t*1.4,stein)*(1.0-putz)+0.004*putz+0.004*(fein-0.5)-0.04*max(loch,schlitz);
	rau = 0.95;
	spek = 0.18;
}
