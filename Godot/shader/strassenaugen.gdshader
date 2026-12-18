shader_type spatial;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 iris : source_color;
instance uniform vec2 blick = vec2(0.0);

void fragment() {
	// Die beiden Augen belegen diagonal versetzte Inseln im MPFB-Atlas.
	vec2 mitte = UV.x > UV.y ? vec2(0.705,0.296) : vec2(0.295,0.704);
	vec2 p = UV - mitte;
	vec2 q = p - blick * (1.0-smoothstep(0.13,0.205,length(p)));
	float r = length(q);
	vec3 foto = texture(atlas,mitte+q).rgb;
	float hell = dot(foto,vec3(0.27,0.62,0.11));
	vec3 gewebe = mix(foto,iris*(0.26+hell*3.2),0.72);
	gewebe *= 1.0-0.48*smoothstep(0.083,0.109,r);
	gewebe = mix(vec3(0.005,0.004,0.004),gewebe,smoothstep(0.038,0.046,r));
	vec3 weiss = mix(foto,vec3(0.52,0.495,0.472),0.32);
	ALBEDO = mix(gewebe,weiss,smoothstep(0.109,0.12,r));
	ROUGHNESS = 0.19;
	SPECULAR = 0.42;
	// Kleine Spiegelung eines hellen Himmelsausschnitts auf der Hornhaut.
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float licht = smoothstep(0.18,0.67,ray.y);
	float glanz = 1.0-smoothstep(0.008,0.025,length(q-vec2(-0.032,-0.042)));
	EMISSION = vec3(0.84,0.93,1.0)*(0.035*licht+glanz*(0.27+0.43*licht));
}
