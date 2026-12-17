shader_type spatial;
render_mode cull_back;
varying vec3 world_pos;
varying vec3 world_normal;
float hash21(vec2 p) {
    return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float noise2(vec2 p) {
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
    vec2 p=world_pos.xz;
    float d=length(p);
    float broad=noise2(p*0.085);
    float detail=noise2(p*4.8);
    float fine=noise2(p*30.0);
    float grain=noise2(p*53.0);
    vec3 grass=mix(vec3(0.12,0.20,0.065),vec3(0.27,0.37,0.12),broad);
    grass*=0.77+0.26*detail+0.19*fine+0.07*grain;
    float worn=smoothstep(0.58,0.79,broad*0.7+detail*0.3);
    grass=mix(grass,vec3(0.30,0.25,0.15)*(0.85+detail*0.2),worn*0.48);
    float rocky=smoothstep(0.22,0.70,1.0-abs(world_normal.y));
    vec3 rock=mix(vec3(0.24,0.20,0.15),vec3(0.43,0.37,0.29),detail);
    grass=mix(grass,rock,rocky);
    // Approximate central paved square and four radial paths only if source masks were lost.
    float plaza=1.0-smoothstep(13.0,16.0,d);
    float road=(1.0-smoothstep(2.6,3.5,min(abs(p.x),abs(p.y))))*(1.0-smoothstep(62.0,70.0,d));
    float paved=max(plaza,road)*(1.0-rocky);
    paved=clamp(paved+(detail-0.5)*0.18*paved*(1.0-paved)*4.0,0.0,1.0);
    vec2 tile=p/0.92;
    vec2 cell=floor(tile);
    vec2 edge=min(fract(tile),1.0-fract(tile));
    float seam=min(edge.x,edge.y);
    float aa=max(fwidth(seam),0.003);
    float grout=1.0-smoothstep(0.013-aa,0.025+aa,seam);
    float bevel=smoothstep(0.023,0.050,seam);
    float tint=hash21(cell);
    vec3 stone=mix(vec3(0.38,0.36,0.31),vec3(0.58,0.55,0.48),tint);
    stone*=0.86+0.15*detail+0.13*fine+0.05*grain;
    stone*=0.87+0.13*bevel;
    stone=mix(stone,vec3(0.22,0.21,0.18),grout*0.68);
    ALBEDO=mix(grass,stone,paved);
    ROUGHNESS=mix(0.94,0.82,paved);
    SPECULAR=0.18;
}
