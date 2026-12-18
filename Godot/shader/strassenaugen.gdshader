shader_type spatial;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 iris : source_color;
instance uniform vec2 blick = vec2(0.0);

// Bei geschlossenem Lid die Hornhaut hinter der Lidkante halten.
instance uniform float lidrand = 0.0;
void vertex() {
	VERTEX -= NORMAL*(0.0018*lidrand);
}

void fragment() {
	// Die beiden Augen belegen diagonal versetzte Inseln im MPFB-Atlas.
	vec2 mitte = UV.x > UV.y ? vec2(0.705,0.296) : vec2(0.295,0.704);
	vec2 p = UV - mitte;
	vec2 q = p - blick * (1.0-smoothstep(0.13,0.205,length(p)));
	float r = length(q);
	vec3 foto = texture(atlas,mitte+q).rgb;
	float hell = dot(foto,vec3(0.27,0.62,0.11));
	// Feine radiale Fasern nur in der Nahaufnahme. Der Lidschatten bleibt
	// beim Blickwechsel an der Augenhoehle, die Pupille bewegt sich mit.
	float nah = 1.0-smoothstep(1.2,3.5,length(VERTEX));
	float winkel = atan(q.y,q.x+0.000001);
	float fasern = sin(winkel*43.0+sin(winkel*17.0)+r*27.0)*0.12+sin(winkel*79.0-r*48.0)*0.09;
	vec3 gewebe = mix(foto,iris*(0.37+hell*2.9),0.82)*(1.0+nah*fasern);
	gewebe += vec3(0.052,0.024,0.007)*(1.0-smoothstep(0.044,0.083,r));
	gewebe *= 1.0-0.59*smoothstep(0.076,0.100,r);
	gewebe = mix(vec3(0.003,0.002,0.002),gewebe,smoothstep(0.039,0.045,r));
	float rand = smoothstep(0.102,0.223,abs(p.x));
	vec3 weiss = mix(vec3(0.42,0.40,0.37),vec3(0.39,0.274,0.24),rand);
	float lid = smoothstep(-0.068,0.053,p.y-1.25*p.x*p.x);
	ALBEDO = mix(gewebe,weiss,smoothstep(0.097,0.107,r))*(0.47+0.53*lid);
	ROUGHNESS = 0.21;
	SPECULAR = 0.35;
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float licht = smoothstep(0.18,0.67,ray.y);
	float glanz = 1.0-smoothstep(0.009,0.024,length(q-vec2(-0.033,-0.028)));
	EMISSION = vec3(0.84,0.93,1.0)*(0.022*licht+nah*glanz*(0.35+0.34*licht));
	ALBEDO *= 1.0-0.86*lidrand;
	EMISSION *= 1.0-lidrand;
	SPECULAR *= 1.0-lidrand;
}
