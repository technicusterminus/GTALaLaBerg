shader_type spatial;
render_mode cull_disabled;
varying vec3 farbe;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	float wind = sin(1.66*TIME+p.x*1.2+p.z) + 0.42*sin(TIME*3.74+p.z*2.8);
	VERTEX.x += 0.022*wind*UV.y;
	VERTEX.z += 0.012*wind*UV.y;
	farbe = COLOR.rgb;
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = farbe;
	BACKLIGHT = farbe * 0.45;
	ROUGHNESS = 0.84;
}
