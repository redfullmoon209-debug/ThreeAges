shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, shadows_disabled;
uniform bool cascade = false;
uniform vec4 water_deep : source_color = vec4(0.035,0.28,0.34,1.0);
uniform vec4 water_shallow : source_color = vec4(0.16,0.62,0.65,1.0);
uniform vec4 foam_color : source_color = vec4(0.79,0.95,0.96,1.0);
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
		float wave=sin(p.x*5.0+p.z*2.7+TIME*2.0)*0.008+sin(p.z*8.0-p.x*2.0-TIME*2.7)*0.005;
		VERTEX+=NORMAL*wave;
	}
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	float t=TIME;
	float fresnel=pow(1.0-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0),3.0);
	if (cascade) {
		// Constant-phase bands move down in world Y, across every bowl's overflow mesh.
		float axis=(world_pos.x+world_pos.z*0.81);
		vec2 q=vec2(axis*12.0,(world_pos.y+t*1.65)*3.8);
		float n=noise2(q)+0.35*noise2(q*2.3);
		float flow=smoothstep(0.57,1.01,n);
		float threads=pow(0.5+0.5*sin(axis*38.0+noise2(q*0.5)*6.0),4.0);
		float foam=clamp(flow*0.75+threads*0.35+fresnel*0.35,0.0,1.0);
		ALBEDO=mix(water_shallow.rgb,foam_color.rgb,foam);
		EMISSION=foam_color.rgb*foam*0.075;
		ALPHA=0.66+0.31*foam;
		ROUGHNESS=0.22+foam*0.29;
		SPECULAR=0.65;
	} else {
		vec2 p=world_pos.xz;
		float a=sin(dot(p,vec2(8.1,4.2))+t*2.2+noise2(p*2.0)*2.4);
		float b=sin(dot(p,vec2(-3.2,9.6))-t*1.8);
		float wave=a*0.5+b*0.5;
		float sparkle=pow(max(0.0,wave),10.0)*0.32;
		float ripples=sin(length(p)*13.0-t*3.1+noise2(p)*1.1);
		float crest=smoothstep(0.90,1.0,ripples)*0.12;
		ALBEDO=mix(water_deep.rgb,water_shallow.rgb,0.34+wave*0.19+fresnel*0.25);
		ALBEDO=mix(ALBEDO,foam_color.rgb,clamp(sparkle+crest,0.0,0.45));
		NORMAL=normalize(NORMAL+vec3(a*0.07,b*0.06,0.0));
		EMISSION=water_shallow.rgb*0.035;
		ALPHA=0.83+fresnel*0.15;
		ROUGHNESS=0.16;
		SPECULAR=0.72;
	}
}
