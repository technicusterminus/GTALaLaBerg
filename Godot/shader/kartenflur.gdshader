shader_type spatial;
render_mode cull_disabled;
global uniform float naesse;
uniform sampler2D saum_wiese : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D saum_korn : filter_linear_mipmap_anisotropic, repeat_enable;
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
	ALBEDO = c*(1.0-naesse*0.27);
	ROUGHNESS = rau-0.18*naesse;
}
