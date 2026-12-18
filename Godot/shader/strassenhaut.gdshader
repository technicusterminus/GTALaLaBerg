shader_type spatial;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 ton : source_color;
void fragment() {
	vec4 haut = texture(atlas,UV);
	ALPHA = haut.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 basis = haut.rgb*ton;
	float hell = dot(basis,vec3(0.25,0.65,0.1));
	float waerme = 1.0-smoothstep(0.06,0.55,hell);
	ALBEDO = basis * mix(vec3(0.96,0.91,0.91),vec3(1.06,0.985,0.955),waerme);
	ROUGHNESS = mix(0.695,0.56,smoothstep(0.09,0.58,hell));
	SPECULAR = 0.28;
	BACKLIGHT = basis * vec3(0.105,0.043,0.023);
}
