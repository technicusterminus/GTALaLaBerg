shader_type spatial;
render_mode cull_disabled;
global uniform float naesse;
uniform sampler2D saum_wiese : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D saum_korn : filter_linear_mipmap_anisotropic, repeat_enable;
// Belagkarte aus Tools/baue_randgelaende.py: Rot Abstand zur Fahrbahn, Grün Abstand zu Weg
// und Hof (0 = 12 m innen, 1 = 12 m außen), Blau Siedlung.
uniform sampler2D randkarte : filter_linear, repeat_disable, hint_default_white;
uniform vec2 rand_ab;
uniform vec2 rand_groesse;
varying vec3 saum_welt;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float wert(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

#define FOTOBODEN
#include "res://shader/fotoboden.gdshaderinc"
#include "res://shader/rasen.gdshaderinc"

void vertex() {
	saum_welt = VERTEX;
}

void fragment() {
	vec2 ort = saum_welt.xz;
	float licht = texture(saum_wiese,ort*0.0071).g;
	float halm = texture(saum_wiese,ort*0.29).g;
	float stein = texture(saum_korn,ort*0.49).r;
	vec2 feld = mat2(vec2(0.948,0.318),vec2(-0.318,0.948))*ort;
	float nr = hash21(floor(feld/vec2(164.0,95.0)));
	vec3 saat = mix(vec3(0.086,0.142,0.044),vec3(0.255,0.203,0.086),nr);
	float fleck = wert(ort*0.009)+0.4*wert(ort*0.038)+0.24*licht;
	vec3 c = mix(saat,vec3(0.053,0.093,0.038),smoothstep(0.79,1.13,fleck));
	c *= 0.54+licht*1.03+halm*1.18+stein*0.22;
	float rau = 0.95;
	vec2 lage = (ort-rand_ab)/rand_groesse;
	bool im_blatt = all(greaterThan(lage,vec2(0.0))) && all(lessThan(lage,vec2(1.0)));
	vec3 belag = im_blatt ? texture(randkarte,lage).rgb : vec3(1.0,1.0,0.0);
	vec2 abstand = belag.rg*24.0-12.0;
	// Zwischen den Häusern gemähter Rasen statt Ackerstreifen, in jedem Garten etwas anders.
	float garten = hash21(floor(feld/vec2(21.0,17.0)));
	vec3 hausrasen = vec3(0.108,0.156,0.046)*(0.58+1.0*licht+halm*1.0)*mix(0.86,1.14,garten);
	c = mix(c,hausrasen,smoothstep(0.04,0.42,belag.b));
	// Über die ersten Geländereihen dieselben Fototexturen wie im Stadtsektor.
	// Dadurch gibt es am letzten Dreieck keinen geraden Materialwechsel.
	float uebergang = smoothstep(4.0,51.0,UV.x + 13.0*(licht-0.18));
	if (uebergang<1.0) {
		float d = length(VERTEX);
		vec3 grund = vec3(0.12,0.17,0.065);
		if (UV2.x>2.5) {
			grund = vec3(0.17,0.19,0.087);
		}
		vec3 nah = (UV2.x>1.5 && UV2.x<2.5) ? boeschungsboden(ort,d)
				: rasen(grund*mix(0.83,1.09,gruenanteil(ort)),ort,d);
		vec3 relief = vec3(0.0);
		fotogelaende(nah,rau,relief,saum_welt,0.0,d);
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*relief*(1.0-uebergang));
		c = mix(nah,c,uebergang);
	}
	float weg = smoothstep(0.95,1.0,UV.y)*(1.0-smoothstep(27.0,74.0,UV.x+licht*12.0));
	c = mix(c,vec3(0.074,0.082,0.093)*(0.60+stein*0.71),weg);
	float weich = max(0.12,fwidth(abstand.r)*0.7);
	float hof = 1.0-smoothstep(-weich,weich,abstand.g);
	float bahn = 1.0-smoothstep(-weich,weich,abstand.r);
	// Entlang der Fahrbahn ein heller Gehweg, nur in der Siedlung.
	float gehweg = (1.0-smoothstep(1.7-weich,1.7+weich,abstand.r))*smoothstep(0.1,0.3,belag.b);
	vec3 pflaster = vec3(0.245,0.237,0.220)*(0.66+stein*0.62);
	vec3 asphalt = vec3(0.074,0.082,0.093)*(0.60+stein*0.71)*mix(0.86,1.12,wert(ort*0.13));
	// Zufahrten zwischen Häusern sind befestigt, Feldwege draußen geschottert.
	vec3 schotter = vec3(0.196,0.178,0.142)*(0.58+stein*0.78);
	vec3 zufahrt = mix(schotter,mix(asphalt*1.35,pflaster,smoothstep(0.35,0.62,wert(ort*0.021))),smoothstep(0.02,0.2,belag.b));
	c = mix(c,zufahrt,hof);
	c = mix(c,pflaster,gehweg);
	c = mix(c,asphalt,bahn);
	rau = mix(rau,0.86,max(bahn,hof));
	ALBEDO = c*(1.0-naesse*0.27);
	ROUGHNESS = rau-0.18*naesse;
}
