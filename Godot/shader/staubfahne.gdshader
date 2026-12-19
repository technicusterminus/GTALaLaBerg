// Staub- und Gischtballen hinter Fahrzeugen: weiche, zerrissene Wolke, vom Licht durchschienen,
// ohne harte Schnittkante an Strasse und Blech.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

uniform sampler2D tiefe : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 farbe = vec4(0.4, 0.36, 0.3, 0.08);
varying float dreh;

float w2(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5);
}

float rausch(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(w2(i), w2(i + vec2(1, 0)), f.x), mix(w2(i + vec2(0, 1)), w2(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	dreh = float(INSTANCE_ID) * 2.399;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s,
			INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	p = mat2(vec2(cos(dreh), sin(dreh)), vec2(-sin(dreh), cos(dreh))) * p;
	float fetzen = rausch(p * 2.1 + dreh) * 0.65 + rausch(p * 5.3 - dreh) * 0.35;
	float form = smoothstep(1.0, 0.1, r + (fetzen - 0.5) * 0.7);
	float z = textureLod(tiefe, SCREEN_UV, 0.0).r;
	vec4 hinten = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float luft = VERTEX.z - hinten.z / hinten.w;
	ALBEDO = farbe.rgb;
	ALPHA = COLOR.a * farbe.a * form * clamp(luft / 0.8, 0.0, 1.0) * smoothstep(0.4, 1.6, -VERTEX.z);
	ROUGHNESS = 1.0;
}

void light() {
	float gegen = pow(max(dot(-LIGHT, VIEW), 0.0), 3.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.30 + 0.55 * gegen);
}
