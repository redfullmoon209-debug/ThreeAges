shader_type spatial;
render_mode blend_mix,cull_disabled,shadows_disabled;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=wp.xz;
 float a=sin(dot(p,vec2(12.2,6.7))+TIME*3.0);
 float b=sin(dot(p,vec2(-8.6,14.2))-TIME*2.4);
 float r=length(p);
 float ripple=sin(r*25.0-TIME*5.2);
 float glint=pow(max(0.0,(a+b)*0.5),12.0);
 float f=pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),4.0);
 ALBEDO=mix(vec3(0.045,0.23,0.33),vec3(0.17,0.42,0.49),0.32+f*0.32+glint*0.09);
 ALBEDO+=vec3(0.045,0.065,0.07)*smoothstep(0.90,1.0,ripple);
 NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(a*0.08,0,b*0.08,0)).xyz);
 ALPHA=0.84+f*0.12;
 ROUGHNESS=0.40;
 SPECULAR=0.25;
}
