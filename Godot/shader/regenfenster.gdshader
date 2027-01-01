shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Auch bei großer Strecke zwischen zwei Partikelschritten gilt der
// Wagenraum des aktuellen Bilds. Der Regen vor dem Fenster bleibt sichtbar.
uniform mat4 welt_in_wagen;
uniform vec3 halbe_groesse;
uniform vec4 farbe : source_color = vec4(0.70, 0.74, 0.80, 0.13);

void vertex() {
	vec3 ort = (welt_in_wagen * MODEL_MATRIX[3]).xyz;
	// Ein Tropfen ist 38 cm lang. Auch seine Enden müssen außerhalb bleiben.
	if (all(lessThanEqual(abs(ort), halbe_groesse + vec3(0.01, 0.19, 0.01)))) {
		VERTEX = vec3(0.0);
	}
	vec3 rechts = normalize(cross(vec3(0.,1.,0.), INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(rechts,0.), vec4(0.,1.,0.,0.),
			vec4(-rechts.z,0.,rechts.x,0.), MODEL_MATRIX[3]);
}

void fragment() {
	ALBEDO = farbe.rgb;
	ALPHA = farbe.a;
}
