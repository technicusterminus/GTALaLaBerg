shader_type spatial;
#include "res://shader/strassenspiegel.gdshaderinc"
uniform sampler2D umfeld : source_color, filter_linear_mipmap, repeat_disable;
global uniform float nacht;
varying vec3 ort;
varying flat float raum;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	raum = fract(sin(dot(floor(MODEL_MATRIX[3].xy*2.0),vec2(7.1,13.3))) * 352.71);
}

void fragment() {
	vec3 blick = normalize(CAMERA_POSITION_WORLD - ort);
	vec3 aussen = vec3(-0.31646,0.0,-0.94860);
	vec3 strahl = reflect(-blick,aussen);
	vec2 uv = vec2(0.5) - vec2(dot(strahl,vec3(-0.94860,0.0,0.31646))*0.5625,strahl.y+0.105)
			/ (3.2*max(0.25,dot(blick,aussen)));
	vec3 umgebung = texture(umfeld,clamp(uv,vec2(0.02),vec2(0.98)),1.1).rgb;
	float stoff = (0.5+0.5*cos(UV.x*71.0)) * smoothstep(0.32,0.47,abs(UV.x-0.5));
	ALBEDO = vec3(0.027,0.059,0.075) * (0.6+0.75*raum) + stoff*0.045;
	float nah = strassenspiegel(ort);
	ROUGHNESS = mix(0.24,0.13,nah);
	SPECULAR = mix(0.38,0.87,nah);
	EMISSION = umgebung*vec3(0.060,0.088,0.107)*(1.0-0.96*nacht)*(1.0-0.94*nah)
			+ vec3(0.64,0.45,0.24)*nacht*step(0.64,raum)*(0.82+stoff*0.18);
}
