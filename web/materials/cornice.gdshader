shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_add,shadows_disabled,specular_disabled;
uniform float level=0.;
varying float attenuation;
void vertex(){
	vec3 to_eye=CAMERA_POSITION_WORLD-VERTEX;
	float dist=length(to_eye);
	vec3 lateral=cross(to_eye/max(.01,dist),NORMAL);
	float ang=length(lateral);
	attenuation=(1.-smoothstep(240.,720.,dist))*(.4+.6*smoothstep(.06,.62,ang));
	VERTEX+=lateral/max(.001,ang)*UV.x*(.128+min(.85,dist*.00231));
}
void fragment(){
	float x=abs(UV.x);
	float ribbon=1.-smoothstep(.095,.31,x);
	float rim=exp(-x*x*4.5);
	ALBEDO=vec3(1.,.361,.094)*(ribbon*1.33+rim*.27);
	ALPHA=level*UV.y*attenuation;
}
