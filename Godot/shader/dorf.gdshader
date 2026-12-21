shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ziegel:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D putz:filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 p;
varying vec3 n;
void vertex(){p=VERTEX;n=NORMAL;}
void fragment(){
 float t=UV.x;
 vec2 q=vec2(dot(p.xz,normalize(n.zx*vec2(1.0,-1.0)+vec2(0.00001))),p.y-UV2.x);
 float k=texture(putz,q*0.37).r;
 vec3 c=mix(vec3(0.54,0.47,0.36),vec3(0.88,0.82,0.73),t)*(0.76+0.37*k);
 if(UV.y>0.5){
  vec3 d=texture(ziegel,p.xz/4.0).rgb;
  c=mix(vec3(0.26,0.053,0.025),vec3(0.49,0.16,0.056),t)*(0.63+d.r*1.65);
  if(abs(n.y)>0.986||t<0.12)c=vec3(0.19,0.18,0.17)*(0.72+0.5*k);
 }else{
  vec2 f=abs(fract((q-vec2(t,0.0))/vec2(2.64+t*0.45,2.95))-0.5);
  if(q.y<0.42)c*=0.52;
  if(f.x<0.235&&f.y<0.25&&q.y>0.5&&length(VERTEX)<245.0){
   c=vec3(0.26,0.22,0.16);
   if(f.x<0.215&&f.y<0.228)c=vec3(0.82,0.79,0.72);
   if(f.x>0.012&&f.x<0.196&&f.y<0.21&&abs(f.y-0.107)>0.009)c=vec3(0.049,0.093,0.12)*(1.0+f.y*2.35);
  }
 }
 ALBEDO=c;
 ROUGHNESS=0.81;
}
