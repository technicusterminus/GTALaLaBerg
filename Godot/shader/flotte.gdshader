shader_type spatial;
render_mode cull_disabled;
instance uniform float bremse = 0.0;
instance uniform float blinker = 0.0;
instance uniform float licht = 0.0;

// UV.x bezeichnet die Oberfläche, UV.y die Fahrzeugseite.
varying vec3 lokal;
void vertex() {
	lokal = VERTEX;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	if (!FRONT_FACING) { ALBEDO *= 0.11; }
	ROUGHNESS = 0.32;
	METALLIC = 0.22;
	int art = int(round(UV.x));
	if (art == 1) {
		vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
		float himmel = smoothstep(-0.45,0.5,r.y);
		float streif = sin(lokal.x*2.9+lokal.z*3.1+lokal.y*4.0+r.x*3.0);
		himmel += 0.08*smoothstep(0.82,0.97,streif);
		himmel += 0.13*clamp(lokal.y-0.7,0.0,2.0);
		ALBEDO *= 0.55;
		EMISSION = vec3(0.079,0.134,0.187)*himmel*(1.0-licht*0.9);
		ROUGHNESS = 0.116;
		METALLIC = 0.46;
	} else if (art == 2) {
		EMISSION = vec3(1.0,0.015,0.004)*(licht*0.28+1.8*bremse);
	} else if (art == 3) {
		float an = blinker>1.5 ? 1.0 : step(0.5,blinker*UV.y);
		EMISSION = vec3(3.0,1.05,0.03)*an*step(0.5,fract(TIME*1.45));
	} else if (art == 4) {
		EMISSION = vec3(0.79,0.92,1.0)*(0.14+licht*2.7);
	} else if (art == 5) {
		ROUGHNESS = 0.59;
		METALLIC = 0.0;
	}
}
