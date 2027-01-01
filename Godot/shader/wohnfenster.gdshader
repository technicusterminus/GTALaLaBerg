shader_type spatial;
uniform bool strukturglas = false;
// Lokale Gegenansicht der Häuserzeile, 116 Grad vertikal, 16:9.
// Der zweite Blick gehört zur gegenüberliegenden Seite im Wohnhof.
uniform bool vorstadtglas = false;
uniform float spiegelstaerke = 1.0;
uniform bool wohnhof = false;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D gegenueber : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 aufnahme;
uniform float spiegelebene = 16.0;
global uniform float nacht;
global uniform float naesse;

// Lokale Koordinaten der Einheitsscheibe bleiben über alle MultiMesh-Instanzen stabil.
varying vec2 scheibe;
varying vec3 ort;
varying flat vec3 rechts;
varying flat vec3 aussen;
varying flat float muster;

void vertex() {
	scheibe = VERTEX.xy + 0.5;
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rechts = normalize(MODEL_MATRIX[0].xyz);
	aussen = normalize(MODEL_MATRIX[2].xyz);
	vec3 h = fract(floor(MODEL_MATRIX[3].xyz * 3.0) * vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx + 33.33);
	muster = fract((h.x+h.y)*h.z);
}

#include "res://shader/wohnraum.gdshaderinc"

void gegenlicht(vec3 blick, inout vec3 innen, inout vec3 schein) {
	vec3 ray = reflect(-blick,aussen);
	float cosinus = clamp(dot(blick,aussen),0.0,1.0);
	bool nord = wohnhof && aussen.z<0.0;
	vec3 kamera = nord ? vec3(-250.68,9.42,440.97) : aufnahme;
	vec3 delta = ort-kamera;
	// Wiederkehrende Wohnriegel haben denselben Hofquerschnitt.
	// Den Tiefenversatz hier auf die zugehörige Zeile zurückführen.
	float abstand = wohnhof ? 0.0 : clamp(dot(delta,aussen),-3.0,3.0);
	float quer = dot(delta,rechts);
	if (wohnhof) {
		quer = dot(ort-vec3(-260.0,9.5,ort.z),rechts);
	}
	float f = (spiegelebene-abstand)/max(0.08,cosinus);
	vec2 uv = vec2(0.5)-vec2((quer+dot(ray,rechts)*f)*0.5625,delta.y+ray.y*f)/(3.20067*spiegelebene);
	vec2 rand = abs(uv-0.5);
	float anteil = 1.0-smoothstep(0.41,0.50,max(rand.x,rand.y));
	vec3 glas = nord ? texture(gegenueber,uv,0.44).rgb : texture(panorama,uv,0.44).rgb;
	vec3 himmel = mix(vec3(0.055,0.091,0.059),vec3(0.49,0.67,0.83),smoothstep(-0.11,0.26,ray.y));
	glas = mix(himmel,glas,anteil);
	float fresnel = pow(1.0-cosinus,4.0);
	float reflex = clamp(spiegelstaerke*(0.33+0.1*muster)+0.51*fresnel+0.05*naesse,0.0,0.91);
	vec2 kante = min(scheibe,1.0-scheibe);
	float saum = smoothstep(0.0,0.028,min(kante.x,kante.y));
	innen *= (1.0-reflex)*mix(0.54,0.95,saum);
	schein = schein*(1.0-reflex*0.5)+glas*vec3(0.75,0.89,1.0)*reflex*mix(0.93,0.055,nacht)*mix(0.42,1.0,saum)*(1.0-0.94*strassenspiegel(ort));
}

void fragment() {
	vec3 blick = normalize(CAMERA_POSITION_WORLD - ort);
	float frontal = max(0.25, dot(blick, aussen));
	vec2 versatz = vec2(dot(blick, rechts), blick.y) / frontal;
	wohnraum(scheibe, versatz, frontal, reflect(-blick, aussen).y, muster, strukturglas, nacht, ALBEDO, EMISSION);
	if (vorstadtglas && !strukturglas) {
		gegenlicht(blick,ALBEDO,EMISSION);
	}
	float nah = strukturglas ? 0.0 : strassenspiegel(ort);
	ROUGHNESS = (strukturglas ? 0.38 : 0.22-0.112*nah) * (1.0 - naesse*0.27);
	SPECULAR = 0.66+0.26*nah;
}
