shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D ansichten : source_color, filter_linear_mipmap, repeat_disable;
uniform float art;
uniform vec3 modellmitte;
uniform float ausschnitt;
varying flat vec3 auswahl;
varying flat vec3 laubton;
varying flat float hochsicht;

void vertex() {
	// Dasselbe Sichtzentrum wie beim detaillierten Baum. Außerhalb
	// des Intervalls entsteht kein Fragment, auch im Rückspiegel.
	float distanz = distance(CAMERA_POSITION_WORLD, INSTANCE_CUSTOM.xyz);
	float nah = art == 4.0 ? 34.0 : 78.0;
	if (distanz < nah || distanz >= INSTANCE_CUSTOM.w) {
		VERTEX = vec3(0.0);
	} else {
		float farbe = fract(dot(fract(MODEL_MATRIX[3].xz*vec2(0.1031,0.0973)),vec2(19.19,37.21)));
		laubton = art<2.5 ? mix(vec3(0.74,0.93,1.16),vec3(1.46,1.10,0.68),farbe) : vec3(1.0);
		vec3 mitte = (MODEL_MATRIX*vec4(modellmitte,1.0)).xyz;
		vec3 zum = normalize(CAMERA_POSITION_WORLD-mitte);
		vec3 x = MODEL_MATRIX[0].xyz;
		vec3 y = MODEL_MATRIX[1].xyz;
		vec3 z = MODEL_MATRIX[2].xyz;
		vec3 rechts = abs(zum.y)<0.999 ? normalize(vec3(zum.z,0,-zum.x)) : normalize(x);
		vec3 hoch = normalize(cross(zum,rechts));
		float breite = length(vec2(dot(rechts,x),dot(rechts,z)));
		float hoehe = length(vec3(dot(hoch,x),dot(hoch,y),dot(hoch,z)));
		float winkel = atan(dot(zum,normalize(x)),dot(zum,normalize(z)))*1.27323954;
		float erst = floor(winkel);
		auswahl = vec3(mod(erst,8.0),mod(erst+1.0,8.0),smoothstep(0.26,0.74,fract(winkel)));
		hochsicht = smoothstep(0.44,0.66,zum.y);
		MODELVIEW_MATRIX = VIEW_MATRIX*mat4(vec4(rechts,0),vec4(hoch,0),vec4(zum,0),vec4(mitte,1));
		VERTEX = vec3((UV.x-0.5)*ausschnitt*breite,(0.5-UV.y)*ausschnitt*hoehe,0.0);
	}
}

vec4 seitenansicht(vec2 uv, float reihe) {
	// Abseits der Überblendung nur die tatsächlich sichtbare Seite lesen.
	vec2 schritt = uv / vec2(8,10);
	vec2 dx = dFdx(schritt);
	vec2 dy = dFdy(schritt);
	vec2 a = (vec2(auswahl.x,reihe)+uv)/vec2(8,10);
	vec2 b = (vec2(auswahl.y,reihe)+uv)/vec2(8,10);
	if (auswahl.z >= 1.0) return textureGrad(ansichten,b,dx,dy);
	vec4 links = textureGrad(ansichten,a,dx,dy);
	if (auswahl.z <= 0.0) return links;
	return mix(links,textureGrad(ansichten,b,dx,dy),auswahl.z);
}
void fragment() {
	vec2 uv = clamp(UV,vec2(0.004),vec2(0.996));
	vec4 blatt;
	if (hochsicht<=0.0) {
		blatt=seitenansicht(uv,art*2.0);
	} else if (hochsicht>=1.0) {
		blatt=seitenansicht(uv,art*2.0+1.0);
	} else {
		blatt=mix(seitenansicht(uv,art*2.0),seitenansicht(uv,art*2.0+1.0),hochsicht);
	}
	ALPHA = blatt.a;
	ALPHA_SCISSOR_THRESHOLD = 0.34;
	vec3 laub = blatt.rgb*laubton;
	float luma = dot(laub,vec3(0.24,0.67,0.09));
	ALBEDO = mix(laub,vec3(luma),0.21)*mix(0.52,0.76,smoothstep(0.06,0.83,1.0-uv.y));
	NORMAL = normalize(mat3(VIEW_MATRIX)*vec3(0.10,1.0,-0.13));
	BACKLIGHT = ALBEDO*0.20;
	ROUGHNESS = 0.93;
	SPECULAR = 0.09;
}
