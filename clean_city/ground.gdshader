shader_type spatial;
render_mode cull_disabled,diffuse_lambert,specular_disabled;
varying vec3 wp;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=wp.xz;
 float road_x=2.2*sin(p.y*0.085);
 float main_path=abs(p.x-road_x);
 float side_path=abs(p.y-7.0-0.065*p.x);
 float north_path=abs(p.y+28.0+0.08*p.x);
 float dist=min(main_path,min(side_path,north_path));
 float broad=noise2(p*0.13), detail=noise2(p*2.7), grain=noise2(p*22.0);
 float dirt=1.0-smoothstep(2.8,4.9,dist+(detail-0.5)*1.2);
 float plaza=1.0-smoothstep(4.8,6.9,length(p));
 dirt=max(dirt,plaza*0.90);
 vec3 grass=mix(vec3(0.19,0.32,0.11),vec3(0.32,0.45,0.19),broad);
 grass*=0.88+detail*0.17+grain*0.035;
 vec3 earth=mix(vec3(0.39,0.25,0.13),vec3(0.57,0.41,0.23),broad*0.72+detail*0.28);
 earth*=0.91+grain*0.08;
 float rx=26.0+4.0*sin(p.y*0.045)+2.0*sin(p.y*0.11);
 float bank=1.0-smoothstep(3.0,4.8,abs(p.x-rx));
 ALBEDO=mix(mix(grass,earth,dirt),vec3(0.42,0.35,0.23)*(0.9+detail*0.15),bank);
 ROUGHNESS=1.0;SPECULAR=0.0;
}
