shader_type spatial;
uniform bool ziegel = false;
varying vec2 flaeche;

float streu(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	flaeche = VERTEX.xz;
}

void fragment() {
	vec2 grob = flaeche * 61.0;
	float stein = streu(floor(grob));
	vec2 zelle = floor(grob);
	vec2 mitte = vec2(0.3) + 0.4 * vec2(streu(zelle + vec2(9,4)), streu(zelle + vec2(17,3)));
	vec2 korn = fract(grob) - mitte;
	float rand = 1.0 - smoothstep(0.22,0.54,length(korn));
	vec3 kies = mix(vec3(0.21,0.172,0.122),vec3(0.52,0.445,0.32),stein * rand + 0.2 * rand);
	// Subpixel-Körner in ihren mittleren Ton ausblenden. Das verhindert
	// wandernde Ringmuster im schrägen Blick über den Hof.
	float pixel = max(length(dFdx(grob)), length(dFdy(grob)));
	vec3 kiesfern = vec3(0.342,0.284,0.206) * (0.95 + 0.10 * streu(floor(flaeche * 1.5)));
	kies = mix(kies, kiesfern, smoothstep(0.38, 1.35, pixel));
	vec2 raster = flaeche / vec2(0.22,0.105);
	raster.x += mod(floor(raster.y),2.0) * 0.5;
	vec2 e = min(fract(raster), 1.0 - fract(raster));
	float fuge = smoothstep(0.034,0.090,min(e.x,e.y));
	vec3 rot = mix(vec3(0.26,0.086,0.044),vec3(0.43,0.158,0.075),streu(floor(raster)));
	ALBEDO = ziegel ? mix(vec3(0.28,0.23,0.18),rot * (0.91 + 0.18 * stein),fuge) : kies;
	ROUGHNESS = 0.88;
}
