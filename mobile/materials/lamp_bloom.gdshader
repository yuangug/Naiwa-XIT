shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,shadows_disabled,depth_draw_never,specular_disabled;
uniform float level=0.;
varying float fade;
void vertex(){
	vec3 home=MODEL_MATRIX[3].xyz;
	vec3 side=CAMERA_POSITION_WORLD-home;
	float r=length(side);
	fade=smoothstep(12.,48.,r)*(1.-smoothstep(235.,593.,r));
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(home+normalize(side)*.18+mat3(INV_VIEW_MATRIX)*VERTEX*(1.61+min(6.,r*.019)),1.);
}
void fragment(){
	vec2 du=UV-.5;
	float rr=dot(du,du);
	float glow=exp(-22.*rr)*.092+exp(-97.*rr)*.36+exp(-401.*rr)*1.6;
	ALBEDO=vec3(1.,.686,.364)*glow;
	ALPHA=level*fade;
}
