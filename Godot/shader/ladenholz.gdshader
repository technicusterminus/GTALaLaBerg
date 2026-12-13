shader_type spatial;
uniform vec3 lasur : source_color;
varying vec2 holz;

void vertex() {
	// Faser in Längsrichtung der einzelnen Rahmen und Querhölzer.
	vec2 abmessung = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec2 p = VERTEX.xy * abmessung;
	holz = (abmessung.x > abmessung.y ? p.yx : p) + MODEL_MATRIX[3].xy;
}

void fragment() {
	float u = holz.x + 0.002 * sin(holz.y * 8.0 + holz.x * 29.0);
	float ader = sin(u * 237.0 + 1.5 * sin(u * 61.0)) * exp(-85.0 * fwidth(u));
	float faser = sin(u * 680.0 + ader) * exp(-280.0 * fwidth(u));
	ALBEDO = lasur * (1.0 + 0.16 * ader + 0.08 * faser + 0.07 * sin(47.0 * u));
	ROUGHNESS = 0.49 + 0.07 * ader;
	SPECULAR = 0.39;
}
