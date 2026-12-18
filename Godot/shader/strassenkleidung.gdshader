shader_type spatial;

// Die Helligkeit der vorhandenen Stoffstruktur erhält Falten, Nähte und Drucke.
uniform sampler2D stoff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform vec3 oben : source_color;
uniform float staerke;
void fragment() {
	vec3 original = texture(stoff,UV).rgb;
	float hell = dot(original,vec3(0.213,0.715,0.072));
	// Färbung an der Textur festhalten, auch beim Sitzen und Beugen.
	vec3 gefaerbt = oben*(hell*2.06+0.019);
	ALBEDO = mix(original,gefaerbt,staerke*smoothstep(0.0,0.054,hell));
	NORMAL_MAP = texture(relief,UV).rgb;
	ROUGHNESS = 0.83;
}
