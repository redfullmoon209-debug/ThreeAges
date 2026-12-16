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
    vec3 grass=mix(vec3(0.105,0.235,0.035),vec3(0.29,0.43,0.085),broad);
    grass*=0.83+0.25*detail+0.13*fine;
    float rocky=smoothstep(0.22,0.70,1.0-abs(world_normal.y));
    vec3 rock=mix(vec3(0.24,0.20,0.15),vec3(0.43,0.37,0.29),detail);
    grass=mix(grass,rock,rocky);
    // Approximate central paved square and four radial paths only if source masks were lost.
    float plaza=1.0-smoothstep(13.0,16.0,d);
    float road=(1.0-smoothstep(2.6,3.5,min(abs(p.x),abs(p.y))))*(1.0-smoothstep(62.0,70.0,d));
    float paved=max(plaza,road)*(1.0-rocky);
    vec2 tile=p/0.92;
    vec2 cell=floor(tile);
    vec2 edge=min(fract(tile),1.0-fract(tile));
    float grout=1.0-smoothstep(0.012,0.035,min(edge.x,edge.y));
    float tint=hash21(cell);
    vec3 stone=mix(vec3(0.43,0.40,0.35),vec3(0.65,0.61,0.54),tint);
    stone*=0.92+0.12*noise2(p*9.0);
    stone=mix(stone,vec3(0.25,0.23,0.20),grout*0.78);
    ALBEDO=mix(grass,stone,paved);
    ROUGHNESS=mix(0.94,0.82,paved);
    SPECULAR=0.18;
}
