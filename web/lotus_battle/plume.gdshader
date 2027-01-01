shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float clock;
uniform float power;
uniform float distance0=0.;
uniform float ink=0.;
varying vec3 local;
void vertex(){
	VERTEX.y+=.5;
	local=VERTEX;
	float y=local.y;
	float twist=y*5.6-clock*3.79+ink*3.14159265;
	float r=distance0*(1.07-.53*sin(3.14159*y))+.09*sin(11.*clock+y*15.);
	VERTEX.xz*=.915+.089*sin(clock*6.+y*21.);
	VERTEX.xz+=vec2(cos(twist),sin(twist))*r;
}
void fragment(){
	float y=local.y;
	float a=atan(local.x,local.z+.00001);
	float b=a+sin(y*13.+clock)*.25-clock*1.65;
	float flow=sin(b*10.+y*7.+sin(y*13.-clock*3.))*.3+.35*sin(b*17.-y*6.)+.1*sin(b*41.-y*23.+clock*7.);
	float streak=pow(clamp(.56+flow,.0,1.),2.);
	float hot=smoothstep(.23,.87,flow);
	float alpha=smoothstep(.0,.17,y)*(1.-smoothstep(.63,1.,y))*(.34+.67*streak);
	vec3 white=mix(vec3(.184,.677,.96),vec3(1.63,2.74,3.11),streak);
	vec3 black=mix(vec3(.002,.012,.036),vec3(.018,.053,.143),streak)+hot*vec3(1.51,.753,.143);
	ALBEDO=mix(white,black,ink);
	ALPHA=clamp(alpha*power*(1.+.47*ink),0.,1.);
}
