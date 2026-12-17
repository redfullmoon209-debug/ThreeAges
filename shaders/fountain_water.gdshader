shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled;
uniform bool cascade = false;
uniform vec4 water_deep : source_color = vec4(0.075,0.20,0.22,1.0);
uniform vec4 water_shallow : source_color = vec4(0.32,0.47,0.48,1.0);
uniform vec4 foam_color : source_color = vec4(0.83,0.90,0.91,1.0);
varying vec3 world_pos;
float hash21(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float noise2(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	if (!cascade) {
		float w=sin(p.x*12.0+p.z*6.7+TIME*3.0)*0.006+sin(p.z*15.0-p.x*3.0-TIME*2.8)*0.004;
		VERTEX+=NORMAL*w;
	}
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 n=normalize(NORMAL);
	float f=pow(1.0-clamp(abs(dot(n,normalize(VIEW))),0.0,1.0),4.0);
	vec2 p=world_pos.xz;
	float r=length(p);
	float t=TIME;
	if (cascade) {
		// Downward-moving clear ribbons and separated drops, instead of solid cyan tubes.
		float az=atan(p.y,p.x);
		float streak=noise2(vec2(az*19.0,(world_pos.y+t*2.5)*9.0));
		float beads=noise2(vec2(az*41.0,(world_pos.y+t*3.7)*20.0));
		float fine=0.5+0.5*sin(az*58.0+world_pos.y*8.0+noise2(p*12.0)*4.0);
		float foam=smoothstep(0.72,0.94,streak*0.65+beads*0.35);
		float broken=smoothstep(0.32,0.72,streak);
		ALBEDO=mix(vec3(0.53,0.65,0.66),foam_color.rgb,clamp(f*0.4+foam*0.6,0.0,1.0));
		ALPHA=clamp(0.13+broken*0.27+f*0.22+foam*0.24+fine*0.04,0.0,0.84);
		ROUGHNESS=0.14+foam*0.22;
		SPECULAR=0.85;
	} else {
		float a=sin(dot(p,vec2(13.0,6.1))+t*2.9+noise2(p*3.0)*1.6);
		float b=sin(dot(p,vec2(-5.7,16.0))-t*2.4);
		float c=sin(dot(p,vec2(21.0,-8.4))+t*4.1);
		float waves=(a+b+c)*0.333;
		float rings=sin(r*28.0-t*5.6+noise2(p*4.0)*0.65);
		float disturbed=smoothstep(0.68,0.96,rings)*0.12;
		float glint=pow(max(0.0,waves),12.0)*0.27;
		float edge=smoothstep(3.75,4.08,r);
		float white=clamp(glint+disturbed+edge*noise2(p*28.0)*0.17,0.0,0.38);
		ALBEDO=mix(water_deep.rgb,water_shallow.rgb,0.35+waves*0.12+f*0.32);
		ALBEDO=mix(ALBEDO,foam_color.rgb,white);
		vec3 perturb=(VIEW_MATRIX*vec4(a*0.13,0.0,b*0.13+c*0.05,0.0)).xyz;
		NORMAL=normalize(n+perturb);
		ALPHA=clamp(0.48+f*0.36+white*0.10,0.48,0.88);
		ROUGHNESS=0.13;
		SPECULAR=0.85;
	}
}
