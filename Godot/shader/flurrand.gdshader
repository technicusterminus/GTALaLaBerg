shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
	vec2 v = p.xz;
	// Nur im nachgeladenen Nahbereich ersetzt der begehbare Bahndamm den
	// alten Kulissenhang. Weiter entfernte Felder behalten ihren Horizont.
	if (v.x >= -1355.0 && v.x <= -495.0 && v.y >= 2180.0 && v.y <= 7812.0
			&& distance(p, CAMERA_POSITION_WORLD) < 910.0) {
		discard;
	}
	float haenge = sin(v.x*0.013 + sin(v.y*0.018)) + sin(v.y*0.026+sin(v.x*0.007));
	float wald = smoothstep(-0.2,0.6,haenge+0.34*sin(v.y*0.071+v.x*0.017));
	vec3 c = mix(vec3(0.143,0.194,0.079),vec3(0.038,0.074,0.043),wald);
	ALBEDO=mix(c,vec3(0.136,0.178,0.179),smoothstep(1000.0,3000.0,length(VERTEX))*0.72);
	ROUGHNESS=0.94;
}
