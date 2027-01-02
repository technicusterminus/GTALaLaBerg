shader_type spatial;
render_mode depth_draw_never, cull_disabled;
instance uniform float bremse = 0.0;
instance uniform float blinker = 0.0;
instance uniform float licht = 0.0;
instance uniform int glasbruch = 0;
void fragment() {
	// Nur die Scheibe dieses Wagens fehlt. Nummer 0 gehört den Leuchten.
	int scheibe = int(round(UV.x));
	if (scheibe > 0 && (glasbruch & (1 << scheibe)) != 0) { discard; }
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	float sky = smoothstep(-0.06,0.68,ray.y);
	float grazing = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	ALBEDO = vec3(0.024,0.051,0.069);
	ROUGHNESS = 0.045;
	SPECULAR = 0.35;
	METALLIC = 0.0;
	EMISSION = mix(vec3(0.011,0.033,0.039),vec3(0.135,0.228,0.31),sky)*(1.0-0.87*licht);
	ALPHA = 0.26 + 0.16*sky + 0.47*grazing;
}
