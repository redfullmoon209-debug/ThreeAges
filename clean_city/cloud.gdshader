shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never,shadows_disabled;
uniform float seed=0.0;
void vertex(){
 MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
float puff(vec2 p,vec2 center,vec2 size){return 1.0-smoothstep(0.78,1.0,length((p-center)/size));}
void fragment(){
 vec2 p=UV;
 float a=0.0;
 a=max(a,puff(p,vec2(0.24,0.62),vec2(0.23,0.22)));
 a=max(a,puff(p,vec2(0.43,0.46+0.08*sin(seed)),vec2(0.22,0.34)));
 a=max(a,puff(p,vec2(0.60,0.52),vec2(0.24,0.29)));
 a=max(a,puff(p,vec2(0.77,0.66),vec2(0.20,0.20)));
 ALBEDO=mix(vec3(0.61,0.73,0.82),vec3(0.88,0.91,0.94),1.0-UV.y);
 ALPHA=a*0.93;
}
