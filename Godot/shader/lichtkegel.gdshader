shader_type spatial;
// Sichtbarer Lichtkegel (Suchscheinwerfer im Dunst): additiv, ohne Licht und Schatten. Am
// Scheinwerfer hell, zum Boden hin schwaecher; an den Raendern des Kegels weich ausgeblendet,
// damit man keine harte Kante sieht. UV.y = 0 am Scheinwerfer (CylinderMesh: oben).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 farbe : source_color = vec3(0.85, 0.9, 1.0);
uniform float staerke = 0.2;

void fragment() {
	float laenge = pow(1.0 - UV.y, 1.6) * 0.85 + 0.15;
	// Blick quer zum Kegelmantel: Mitte dicht, Rand durchsichtig.
	float mantel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	// Leichtes Flimmern im Dunst.
	float dunst = 0.85 + 0.15 * sin(TIME * 1.7 + UV.y * 9.0);
	ALBEDO = farbe * staerke * laenge * mantel * dunst;
}
