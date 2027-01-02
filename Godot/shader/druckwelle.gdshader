shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Die Front einer Druckwelle: am Rand der Kugel schaut man längs durch die verdichtete Luft, dort bricht sie das Bild.
uniform sampler2D bild : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D tiefe : hint_depth_texture, filter_nearest, repeat_disable;
uniform float kraft = 1.0;

void fragment() {
	float schraeg = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rand = smoothstep(0.50, 0.86, schraeg) * (1.0 - smoothstep(0.86, 1.0, schraeg));
	vec3 licht = texture(bild, SCREEN_UV + NORMAL.xy * vec2(-1.0, 1.0) * 0.026 * rand * rand * kraft).rgb;
	// Kurz vor dem Boden ausblenden, sonst bliebe dort ein harter Schnitt.
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(tiefe, SCREEN_UV).r, 1.0);
	float luft = smoothstep(0.0, 0.5, VERTEX.z - p.z / p.w);
	// Hinter der Front kondensiert kurz die Luftfeuchte zu einem hauchdünnen Schleier.
	ALBEDO = licht * (1.0 + 0.10 * rand * kraft) + licht.b * vec3(0.20, 0.21, 0.22) * rand * rand * kraft;
	ALPHA = smoothstep(0.0, 0.45, rand) * luft * smoothstep(0.0, 0.15, kraft);
}
