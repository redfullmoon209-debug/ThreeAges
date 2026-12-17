shader_type spatial;
render_mode cull_disabled;
varying vec3 wp;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=wp.xz;
 float plaza=1.0-smoothstep(16.8,17.5,max(abs(p.x),abs(p.y)));
 float path=(1.0-smoothstep(4.0,4.5,min(abs(p.x),abs(p.y))))*(1.0-smoothstep(67.0,71.0,max(abs(p.x),abs(p.y))));
 float paving=max(plaza,path);
 float fine=noise2(p*24.0), broad=noise2(p*0.19);
 vec3 grass=mix(vec3(0.14,0.23,0.075),vec3(0.30,0.38,0.15),broad)*(0.84+fine*0.29);
 vec2 tile=p/0.92;
 vec2 edge=min(fract(tile),1.0-fract(tile));
 float seam=min(edge.x,edge.y);
 float aa=max(fwidth(seam),0.002);
 float mortar=1.0-smoothstep(0.015-aa,0.025+aa,seam);
 vec3 stone=mix(vec3(0.46,0.43,0.36),vec3(0.67,0.63,0.54),hash21(floor(tile)));
 stone*=0.91+fine*0.17;
 stone=mix(stone,vec3(0.26,0.25,0.22),mortar*0.72);
 ALBEDO=mix(grass,stone,paving);
 ROUGHNESS=0.90;
 SPECULAR=0.18;
}
