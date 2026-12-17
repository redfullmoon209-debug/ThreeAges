shader_type spatial;
render_mode blend_mix,cull_disabled,shadows_disabled;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=wp.xz;
 float rx=26.0+4.0*sin(p.y*0.045)+2.0*sin(p.y*0.11);
 float edge=smoothstep(2.3,3.0,abs(p.x-rx));
 float a=sin(p.x*9.0+p.y*1.7+TIME*2.2);
 float b=sin(p.y*6.0-p.x*3.0+TIME*1.8);
 float ripple=pow(max(0.0,a*b),8.0);
 vec3 deep=vec3(0.045,0.24,0.36);
 vec3 shallow=vec3(0.16,0.42,0.48);
 ALBEDO=mix(deep,shallow,edge*0.65+0.15)+vec3(0.065,0.09,0.10)*ripple;
 ALPHA=0.91;
 NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(a*0.06,0,b*0.06,0)).xyz);
 ROUGHNESS=0.42;SPECULAR=0.25;
}
