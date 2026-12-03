shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D zweig : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 kronenmitte;
uniform float kronenhoehe;
uniform bool nadeln = false;
varying float hoehe;
varying float individueller_ton;
varying vec3 blattnormale;

void vertex() {
	hoehe = clamp((VERTEX.y - kronenmitte.y) / kronenhoehe + 0.52,0.0,1.0);
	vec3 stamm = MODEL_MATRIX[3].xyz;
	individueller_ton = fract(dot(fract(stamm.xz*vec2(0.1031,0.0973)),vec2(19.19,37.21)));
	vec3 arm = (VERTEX - kronenmitte) / kronenhoehe;
	arm.y = arm.y*0.60+0.26;
	vec3 radial = normalize(arm+vec3(0.0001));
	// Beidseitige Blattkarten behalten die weiche Außenrichtung auch auf der Rückseite.
	blattnormale = normalize(MODELVIEW_NORMAL_MATRIX * radial);
	float zeit = TIME*1.45+individueller_ton*6.283;
	float wind = sin(zeit+VERTEX.y*0.83)+0.34*sin(zeit*1.87+VERTEX.z*1.6);
	VERTEX.xz += vec2(0.020,0.011)*wind*hoehe*hoehe*(nadeln ? 0.54 : 1.0);
}

void fragment() {
	vec4 blatt = texture(zweig, UV);
	ALPHA = blatt.a;
	float breite = max(length(dFdx(UV)),length(dFdy(UV)))*512.0;
	ALPHA_SCISSOR_THRESHOLD = mix(0.49,0.32,smoothstep(2.0,12.0,breite));
	NORMAL = normalize(blattnormale);
	float hell = dot(blatt.rgb,vec3(0.22,0.70,0.08));
	vec3 motiv = mix(blatt.rgb,vec3(hell)*vec3(0.77,1.13,0.59),0.26);
	vec3 frisch = nadeln ? vec3(0.032,0.056,0.031) : vec3(0.040,0.072,0.019);
	ALBEDO = (motiv + frisch) * mix(0.71,1.11,hoehe)
		* mix(vec3(0.87,1.01,1.02),vec3(1.08,1.02,0.87),individueller_ton);
	BACKLIGHT = ALBEDO*vec3(0.35,0.44,0.19);
	ROUGHNESS = 0.92;
	SPECULAR = 0.13;
}
