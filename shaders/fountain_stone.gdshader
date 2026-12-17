shader_type spatial;
render_mode cull_disabled;
varying vec3 stone_position;
varying vec3 stone_normal;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p,p.yzx + 33.33);
	return fract((p.x+p.y)*p.z);
}
float stone_noise(vec3 p) {
	vec3 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(
		mix(mix(hash31(i),hash31(i+vec3(1,0,0)),f.x),
		    mix(hash31(i+vec3(0,1,0)),hash31(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(hash31(i+vec3(0,0,1)),hash31(i+vec3(1,0,1)),f.x),
		    mix(hash31(i+vec3(0,1,1)),hash31(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex() {
	stone_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	stone_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	// Solid, neutral limestone. Ignore the broken imported UV/color/metallic maps.
	float grain=stone_noise(stone_position*24.0);
	float mottling=stone_noise(stone_position*4.5);
	float up=abs(normalize(stone_normal).y);
	vec3 base=mix(vec3(0.46,0.44,0.40),vec3(0.65,0.62,0.56),mottling*0.65+grain*0.35);
	base *= 0.96+up*0.07;
	ALBEDO=base;
	METALLIC=0.0;
	ROUGHNESS=0.86+grain*0.10;
	SPECULAR=0.22;
}
