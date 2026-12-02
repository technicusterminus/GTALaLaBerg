shader_type spatial;
render_mode cull_disabled;
varying vec2 meter;

void vertex() {
	meter = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float zufall(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void fragment() {
	vec2 p = vec2(meter.x + meter.y * 0.34, meter.y - meter.x * 0.34);
	vec2 zelle = floor(p * 32.0);
	vec2 innen = fract(p * 32.0) - 0.5;
	float samen = zufall(zelle);
	innen -= (vec2(samen, zufall(zelle.yx)) - 0.5) * 0.30;
	float aa = clamp(length(fwidth(p)) * 16.0, 0.025, 0.5);
	float korn = 1.0 - smoothstep(0.33-aa, 0.33+aa, length(innen * vec2(0.82,1.13)));
	float detail = clamp(1.0 - length(fwidth(p))*16.0, 0.0, 1.0);
	vec3 erde = mix(vec3(0.12,0.079,0.050), vec3(0.21,0.142,0.082), 0.27 + (korn * samen - 0.18)*detail);
	vec3 kies = mix(vec3(0.27,0.24,0.19),vec3(0.53,0.49,0.40), 0.35 + (korn*(0.6+samen*0.4)-0.30)*detail);
	ALBEDO = mix(erde,kies,COLOR.r);
	if (COLOR.b > 0.75 && COLOR.r < 0.1) {
		// Ausgeblichener Feinasphalt vor der weißen Garagenzeile.
		float poren = (korn*samen-0.21)*detail;
		ALBEDO = vec3(0.254,0.237,0.211)*(0.95+0.07*zufall(floor(p*0.8))+0.14*poren);
	}
	if (COLOR.g > 0.25 && COLOR.b < 0.2) {
		vec2 raster = UV / (COLOR.g < 0.5 ? vec2(0.22,0.11) : vec2(0.40,0.32));
		float reihe = floor(raster.y);
		vec2 pixel = clamp(fwidth(raster),vec2(0.002),vec2(0.45));
		if (COLOR.g < 0.75) { raster.x += mod(reihe,2.0)*0.5; }
		vec2 z = fract(raster)-0.5;
		vec2 fug = smoothstep(vec2(0.481)-pixel*0.5,vec2(0.481)+pixel*0.5,abs(z));
		float fugen = max(fug.x,fug.y);
		float ton = zufall(floor(raster));
		vec3 kern = mix(vec3(0.30,0.18,0.12),vec3(0.44,0.30,0.22),ton);
		if (COLOR.g >= 0.5) { kern = mix(vec3(0.29,0.28,0.24),vec3(0.38,0.37,0.33),ton); }
		vec3 belag = mix(kern,vec3(0.15,0.14,0.12),0.65*fugen);
		if (COLOR.g > 0.75) {
			vec2 loch = abs(fract(raster*2.0)-0.5);
			float gras = 1.0-smoothstep(0.22-max(pixel.x,pixel.y),0.26+max(pixel.x,pixel.y),max(loch.x,loch.y));
			belag = mix(belag,vec3(0.12,0.16,0.072),gras);
		}
		ALBEDO = belag * (0.94+0.12*korn);
	}
	ROUGHNESS = 0.94;
}
