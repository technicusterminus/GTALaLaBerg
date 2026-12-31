shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled;
void fragment(){
	vec2 k=abs(UV*2.-1.);
	float d=length(max((k-vec2(.36,.56))*vec2(1.63,2.52),vec2(0.)));
	ALBEDO=vec3(.012,.017,.024);
	ALPHA=.77*(1.-smoothstep(.0,1.0,d));
}
