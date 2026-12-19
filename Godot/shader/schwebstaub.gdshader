// Einzelne Staubkoerner: nur im Sonnenlicht sichtbar, am hellsten gegen die Sonne.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, ambient_light_disabled, specular_disabled, fog_disabled;

uniform float menge = 1.0;

void vertex() {
	// Zur Kamera gedreht, Groesse aus dem Teilchen.
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s,
			INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float weit = -VERTEX.z;
	// Direkt vor der Linse und in der Ferne ausgeblendet.
	ALPHA = COLOR.a * menge * (1.0 - smoothstep(0.2, 1.0, r))
			* smoothstep(0.5, 1.4, weit) * (1.0 - smoothstep(8.0, 13.0, weit));
	ALBEDO = vec3(1.0);
}

void light() {
	float gegen = max(dot(-LIGHT, VIEW), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.05 + 0.55 * pow(gegen, 5.0));
}
