shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
#include "res://shader/strassenspiegel.gdshaderinc"

// Gegenblick aus dem Spiel, von der jeweiligen Front nach draußen (16:9, 116° vertikal).
// Die Weltachsen des Fotos bleiben beim Wechsel zwischen benachbarten Scheiben gleich.
uniform sampler2D gegenblick : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 aufnahme;
uniform float entfernung = 21.0;
uniform float spiegelung = 0.18;
global uniform float nacht;
global uniform float naesse;
varying vec3 ort;
varying flat vec3 rechts;
varying flat vec3 aussen;

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	aussen = normalize(MODEL_MATRIX[2].xyz);
	rechts = normalize(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec3 blick = normalize(CAMERA_POSITION_WORLD - ort);
	vec3 ray = reflect(-blick, aussen);
	float cosinus = clamp(dot(blick, aussen), 0.0, 1.0);
	// Schnitt mit der gegenüberliegenden Häuserzeile statt an der Scheibe klebender UVs.
	vec3 delta = ort - aufnahme;
	vec3 ziel = delta + ray * ((entfernung - dot(delta, aussen)) / max(cosinus, 0.05));
	vec2 uv = vec2(0.5) - vec2(dot(ziel, rechts) * 0.5625, ziel.y) / (3.20067 * entfernung);
	vec2 grenze = abs(uv - 0.5);
	float rand = smoothstep(0.42, 0.5, max(grenze.x, grenze.y));
	vec3 umgebung = texture(gegenblick, uv, 0.65).rgb;
	vec3 himmel = mix(vec3(0.10,0.12,0.13), vec3(0.49,0.61,0.73), smoothstep(-0.15,0.4,ray.y));
	umgebung = mix(umgebung, himmel, rand);
	float fresnel = pow(1.0 - cosinus, 4.0);
	float saum = 1.0 - smoothstep(0.0, 0.014, min(min(UV.x, 1.0-UV.x), min(UV.y, 1.0-UV.y)));
	ALBEDO = vec3(0.014,0.033,0.037);
	float nah = strassenspiegel(ort);
	EMISSION = umgebung * vec3(0.82,0.93,1.0) * mix(0.83,0.045,nacht) * (1.0 - 0.6 * saum) * (1.0-0.90*nah);
	ROUGHNESS = mix(0.16-0.055*nah,0.085,naesse);
	SPECULAR = mix(0.48,1.0,nah);
	ALPHA = clamp(spiegelung + 0.64 * fresnel + 0.16 * saum + 0.035 * naesse, 0.0, 0.86);
}
