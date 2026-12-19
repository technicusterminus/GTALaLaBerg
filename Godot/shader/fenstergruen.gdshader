shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

global uniform vec4 sonnenwind;
global uniform float naesse;
uniform sampler2D struktur : repeat_enable, filter_linear_mipmap;
varying vec3 lokal;
varying flat float sorte;
varying float wandabstand;

void vertex() {
	lokal = VERTEX;
	vec3 p = MODEL_MATRIX[3].xyz;
	sorte = fract(dot(fract(p*vec3(0.127,0.191,0.163)),vec3(13.7,29.9,7.1)));
	if (UV.x>0.5) {
		float ranke = max(0.0,-VERTEX.y);
		float wind = sin(dot(p.xz,vec2(0.19,0.11))-TIME*1.15+VERTEX.x*2.3)*sonnenwind.w;
		VERTEX.y += ranke*(0.31-0.52*sorte+0.19*sin(sorte*7.2+VERTEX.x*9.6));
		VERTEX.x += ranke*(sorte-0.5)*0.42;
		VERTEX.x += (ranke*0.042+0.026*max(0.0,VERTEX.y-0.15))*wind;
	}
	wandabstand = VERTEX.z;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float korn = texture(struktur,lokal.xy*vec2(2.7,3.7)+sorte).r;
	if (UV.x>1.5) {
		vec3 bluete = sorte<0.32 ? vec3(0.74,0.64,0.43) :
				(sorte<0.68 ? vec3(0.55,0.029,0.019) : vec3(0.57,0.078,0.18));
		c *= bluete;
	} else if (UV.x<0.5 && c.r>0.18) {
		c = mix(c,vec3(0.11,0.135,0.123),smoothstep(0.68,0.72,sorte));
	}
	if (UV.x>0.5) {
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(korn-0.5,0.38,0.0));
		BACKLIGHT = c*0.41;
	}
	ALBEDO = c*(0.64+0.69*korn)*(1.0-0.24*naesse)*mix(0.56,1.0,smoothstep(0.0,0.22,wandabstand));
	ROUGHNESS = (UV.x>0.5 ? 0.65 : 0.84)-0.22*naesse;
	SPECULAR = 0.24;
}
