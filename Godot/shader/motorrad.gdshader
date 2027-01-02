shader_type spatial;
// Alle Verkleidungsteile liegen in einer Fläche. Ihre Werkstoffe stehen in UV.x.
uniform vec3 lack;
uniform bool instanziert = false;
instance uniform float bremse = 0.0;
instance uniform float blinker = 0.0;
instance uniform float licht = 0.0;
varying vec3 farbe;

void vertex() {
	farbe = instanziert ? COLOR.rgb : lack;
}

void fragment() {
	int teil = int(UV.x + 0.5);
	vec3 ton = farbe;
	float metall = 0.34;
	float rau = 0.28;
	vec3 glanz = vec3(0.0);
	if (teil == 1) {
		ton = vec3(0.52,0.54,0.56);
		metall = 0.82;
		rau = 0.26;
	} else if (teil == 2) {
		ton = vec3(0.040,0.046,0.054);
		metall = 0.63;
		rau = 0.48;
	} else if (teil == 3) {
		ton = vec3(0.018,0.021,0.026);
		metall = 0.0;
		rau = 0.77;
	} else if (teil == 4) {
		ton = vec3(0.58,0.33,0.074);
		metall = 0.74;
	} else if (teil == 5) {
		ton = vec3(0.055,0.12,0.16);
		metall = 0.52;
		rau = 0.09;
	} else if (teil == 6) {
		ton = vec3(0.71,0.81,0.88);
		glanz = vec3(1.0,0.95,0.84) * (0.13 + licht * 3.4);
		rau = 0.12;
	} else if (teil == 7) {
		ton = vec3(0.45,0.009,0.003);
		glanz = vec3(1.0,0.041,0.008) * (0.11 + licht * 0.37 + bremse * 2.4);
	} else if (teil == 8 || teil == 9) {
		ton = vec3(0.84,0.25,0.015);
		glanz = ton * max(0.0, blinker * (teil == 8 ? -1.0 : 1.0)) * 2.6;
	} else if (teil == 10) {
		ton = vec3(0.89,0.85,0.72);
		metall = 0.1;
	} else if (teil == 11) {
		ton = vec3(0.16,0.064,0.027);
		metall = 0.0;
		rau = 0.64;
	}
	ALBEDO = ton;
	ROUGHNESS = rau;
	METALLIC = metall;
	EMISSION = glanz;
}
