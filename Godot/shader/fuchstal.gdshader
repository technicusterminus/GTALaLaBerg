shader_type spatial;
render_mode cull_disabled;
uniform sampler2D flurstueck:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D wiese:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D korn:filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
 vec3 c=texture(flurstueck,UV).rgb;
 vec2 v=p.xz;
 float kies=texture(korn,v*0.62).r;
 float saat=texture(wiese,v*0.21).g;
 float fleck=texture(wiese,v*0.021).r;
 float asphalt=1.0-smoothstep(0.012,0.04,abs(c.r-c.b)+abs(c.g-c.r));
 float spur=sin(dot(v,vec2(2.42,0.71)));
 float feld=smoothstep(0.012,0.055,c.r-c.g);
 float furche=feld*0.11*spur*(1.0-smoothstep(20.0,170.0,length(VERTEX)));
 c*=mix(0.61+0.65*saat+0.55*fleck+furche,0.69+0.58*kies,asphalt);
 ALBEDO=c;
 ROUGHNESS=0.93-0.18*asphalt;
}
