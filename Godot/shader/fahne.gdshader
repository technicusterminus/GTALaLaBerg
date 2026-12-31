shader_type spatial;
render_mode cull_disabled;
// Fahnentuch: UV.x vom Mast weg, UV.y nach unten. Drei Bahnen in den Stadtfarben.
void vertex() {
	float w = UV.x*UV.x*0.24+UV.x*0.05;
	vec2 ort = (MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xz;
	float phase = TIME*3.1-UV.x*7.0-UV.y*1.4+ort.y;
	VERTEX.z += sin(phase)*w;
	VERTEX.y -= UV.x*UV.x*(0.34+0.06*sin(TIME*1.3+ort.x));
	NORMAL = normalize(vec3(cos(phase)*7.0*w,0.0,1.0));
}
void fragment() {
	vec3 c = UV.x<0.333 ? vec3(0.026,0.22,0.075) : (UV.x<0.667 ? vec3(0.50,0.016,0.024) : vec3(0.74,0.73,0.70));
	ALBEDO = c*(0.94+0.06*sin(UV.y*420.0));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.88;
	BACKLIGHT = c*0.35;
}
