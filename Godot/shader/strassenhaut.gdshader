shader_type spatial;
#include "res://shader/kopf.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 ton : source_color;
instance uniform vec4 wurzel = vec4(0.0);
instance uniform vec2 teint = vec2(0.0);

void vertex() {
	mat3 basis = ausrichtung();
	ort = lokal(VERTEX,basis);
	// Nase, Wangenknochen, Kiefer und Kinn in Metern. Augen und Mund aussparen.
	float x = abs(ort.x);
	float vorn = smoothstep(-0.061,-0.009,ort.z);
	float wange = smoothstep(0.018,0.043,x)*(1.0-smoothstep(0.052,0.083,x))
		*(1.0-smoothstep(0.002,0.029,abs(ort.y+0.023)));
	float kiefer = smoothstep(0.021,0.048,x)*(1.0-smoothstep(0.007,0.047,abs(ort.y+0.071)));
	float nase = (1.0-smoothstep(0.001,0.018,x))*(1.0-smoothstep(0.005,0.027,abs(ort.y+0.021)))
		*smoothstep(0.017,0.033,ort.z);
	float kinn = (1.0-smoothstep(0.006,0.028,abs(ort.y+0.093)))*(1.0-smoothstep(0.014,0.043,x));
	vec3 delta = vec3(sign(ort.x)*(profil.x*kiefer+profil.y*wange*0.6),-profil.w*kinn*0.6,
		profil.z*nase+profil.y*wange+profil.w*kinn);
	VERTEX += basis*(delta*vorn)*(1.0-smoothstep(9.0,11.9,length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz)));
}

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
	float x = abs(ort.x);
	float nah = 1.0-smoothstep(2.0,6.0,length(VERTEX));
	// Weicher Übergang zwischen Stirn und dichterem Deckhaar.
	if (wurzel.w>0.0 && nah>0.0 && ort.y>0.005) {
		float kante = wurzel.w-0.012*smoothstep(0.014,0.051,x)-0.055*smoothstep(0.047,0.077,x);
		float linie = ort.x+ort.y*0.12+0.0015*sin(ort.x*153.0+ort.y*66.0);
		float streifen = korn(vec2(floor(linie*1500.0),0.0));
		float faden = smoothstep(kante-0.005+0.003*streifen,kante+0.008,ort.y);
		float grenze = smoothstep(0.005,0.022,ort.y)*smoothstep(-0.045,-0.009,ort.z);
		ALBEDO = mix(ALBEDO,wurzel.rgb,nah*faden*grenze*(0.43+0.14*streifen));
	}
	float maske = nah*smoothstep(-0.056,-0.004,ort.z)*(1.0-smoothstep(0.064,0.082,x));
	if (maske>0.001) {
		float wangen = (1.0-smoothstep(0.008,0.031,length(vec2(x-0.042,ort.y+0.026))));
		float punkte = korn(floor(UV*1750.0));
		float sommersprossen = (1.0-smoothstep(0.002,0.016,abs(ort.y+0.019)))*smoothstep(0.94,0.986,punkte);
		float bart = smoothstep(0.047-0.021*smoothstep(0.028,0.057,x),0.067,-ort.y)
			*(1.0-smoothstep(0.098,0.121,-ort.y));
		bart *= smoothstep(0.008,0.015,length(vec2(ort.x*0.45,ort.y+0.059)));
		ALBEDO *= vec3(1.0)+maske*(vec3(0.055,-0.044,-0.038)*wangen
			-vec3(0.24,0.32,0.35)*sommersprossen*teint.x
			-vec3(0.49,0.42,0.37)*bart*teint.y*(0.55+0.63*punkte));
		ROUGHNESS += (punkte-0.5)*0.08*maske;
	}
}
