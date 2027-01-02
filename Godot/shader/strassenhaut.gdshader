shader_type spatial;
#include "res://shader/kopf.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 ton : source_color;
instance uniform vec3 wurzel = vec3(0.0);
instance uniform vec4 kontur = vec4(0.0);
instance uniform float kranz = 0.0;
instance uniform vec2 teint = vec2(0.0);

void vertex() {
	// Bei abgeschalteter Kopfkorrektur sind alle drei Achsen null.
	// Die alte Rechnung ergab dann ort = 0 und keinen Versatz.
	if (dot(kopf_x.xyz, kopf_x.xyz) == 0.0) {
		ort = vec3(0.0);
	} else {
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
		float unterkiefer = smoothstep(0.066,0.099,-ort.y)*(1.0-smoothstep(0.1,0.14,-ort.y));
		float fluegel = nase*smoothstep(0.0,0.009,x);
		float seite = smoothstep(0.02,0.046,x);
		float breite = 0.74*profil.x*kiefer+profil.y*wange*0.44+0.48*kontur.x*unterkiefer*seite;
		vec3 delta = vec3(sign(ort.x)*(breite+kontur.y*fluegel),
			-profil.w*unterkiefer*0.81+kontur.y*nase,
			profil.z*nase+profil.y*wange+profil.w*kinn*0.7);
		VERTEX += basis*(delta*vorn)*(1.0-smoothstep(9.0,11.9,length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz)));
	}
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
	// Weicher Ãœbergang zwischen Stirn und dichterem Deckhaar.
	if (saum.x>0.0 && nah>0.0 && ort.y>0.0) {
		vec2 rand = haaransatz(ort);
		float flaum = smoothstep(-0.011,0.006,rand.x);
		float grenze = smoothstep(0.0,0.022,ort.y)*smoothstep(-0.055,-0.018,ort.z);
		ALBEDO = mix(ALBEDO,wurzel,nah*flaum*grenze*(0.52+0.22*rand.y));
	}
	// Kurzes Unterhaar zwischen den grauen Straehnen unter dem Hut.
	if (kranz>0.0 && ort.z<0.0) {
		float hinten = smoothstep(0.028,0.065,-ort.z);
		float band = smoothstep(0.014,0.022,ort.y+0.013*hinten);
		float faser = korn(vec2(floor((ort.y-ort.z*0.4)*1850.0),0.0));
		vec3 grau = vec3(0.98,0.97,1.0)*(0.055+kranz*(0.12+0.06*faser));
		ALBEDO = mix(ALBEDO,grau,band*hinten*nah);
	}
	float maske = nah*smoothstep(-0.056,-0.004,ort.z)*(1.0-smoothstep(0.064,0.082,x));
	maske *= 1.0-smoothstep(0.098,0.13,abs(ort.y));
	if (maske>0.001) {
		float wangen = (1.0-smoothstep(0.008,0.031,length(vec2(x-0.042,ort.y+0.026))));
		vec2 hautpunkt = UV*1750.0;
		float punkte = korn(floor(hautpunkt));
		float pore = (punkte-0.5)*(1.0-smoothstep(0.20,0.5,length(fract(hautpunkt)-0.5)));
		float falte = ort.y-0.006+0.004*pow(min(abs(x-0.031)*64.0,1.0),2.0);
		float lid = (1.0-smoothstep(0.0004,0.0028,abs(falte)))*(1.0-smoothstep(0.009,0.017,abs(x-0.031)));
		float nase = (1.0-smoothstep(0.004,0.017,x))*(1.0-smoothstep(0.006,0.032,abs(ort.y+0.021)));
		ALBEDO *= vec3(1.0)+maske*(0.17*pore-0.32*lid+vec3(0.033,-0.038,-0.05)*nase);
		ROUGHNESS += maske*(0.11*pore-0.092*nase);
		float sommersprossen = (1.0-smoothstep(0.002,0.016,abs(ort.y+0.019)))*smoothstep(0.94,0.986,punkte);
		float bart = smoothstep(0.055-0.033*smoothstep(0.028,0.057,x),0.069,-ort.y)
			*(1.0-smoothstep(0.098,0.121,-ort.y));
		bart *= smoothstep(0.008,0.015,length(vec2(ort.x*0.45,ort.y+0.059)));
		ALBEDO *= vec3(1.0)+maske*(vec3(0.064,-0.059,-0.052)*wangen
			-vec3(0.42,0.51,0.54)*sommersprossen*teint.x
			-vec3(0.65,0.61,0.58)*bart*teint.y*(0.72+0.54*pore));
		float lippe = 1.0-smoothstep(0.006,0.012,length(vec2(x*0.42,ort.y+0.057)));
		float mulde = 1.0-smoothstep(0.004,0.021,length(vec2(x-0.031,(ort.y+0.012)*1.65)));
		ALBEDO *= vec3(1.0)+maske*(lippe*kontur.z*vec3(0.1,-0.29,-0.17)-0.22*mulde*kontur.w);
		ROUGHNESS += (punkte-0.5)*0.08*maske;
	}
}
