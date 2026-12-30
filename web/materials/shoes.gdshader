shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_never,blend_mix;
void fragment(){
	vec2 p=(UV-.5)*2.;
	float distance2=dot(p,p);
	float contact=exp(-distance2*3.8)*.248;
	float foot=exp(-dot(abs(p)-vec2(.286,.06),abs(p)-vec2(.286,.06))*18.)*.164;
	ALBEDO=vec3(.018,.015,.014);
	ALPHA=(contact+foot)*(1.-smoothstep(.6,.91,distance2));
}
