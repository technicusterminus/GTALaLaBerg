// Orthogonale Hausgrenzen im Wohnhof. Der Grundton bleibt mit dem Relief
// der vorhandenen Dacheindeckung und ihrer Bewitterung verbunden.
uniform bool hat_wohndach = false;
uniform sampler2D wohndachkarte : source_color, filter_linear_mipmap, repeat_disable;
vec3 deckung_im_wohnhof(vec3 grund, vec2 ort) {
	// Roter Ziegel am geknickten Wohnblock, ohne die Flachdächer im Innenhof.
	if (ort.x > -1063.1 && ort.x < -1027.2 && ort.y > 863.1 && ort.y < 920.6) {
		float licht = clamp(dot(grund,vec3(0.28,0.59,0.13))*2.5,0.48,1.55);
		return vec3(0.34,0.095,0.048)*licht;
	}
	vec2 uv = (ort - vec2(-1712.0,-56.0))/128.0;
	if (hat_wohndach && all(greaterThan(uv,vec2(0.0))) && all(lessThan(uv,vec2(1.0)))) {
		vec4 ton = texture(wohndachkarte,uv);
		float struktur = clamp(dot(grund,vec3(0.28,0.59,0.13))*3.0,0.38,1.55);
		grund = mix(grund,ton.rgb*(0.56+0.59*struktur),ton.a*0.68);
	}
	return grund;
}
