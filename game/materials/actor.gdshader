shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D paint : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D finish_map : filter_linear_mipmap,repeat_disable;
uniform float phase=0.;
uniform float effort=0.;
uniform float breathe=0.;
uniform float squash=0.;
uniform int form=0;
uniform float carried=0.;
uniform float rest_pose=0.;
uniform float eating=0.;
uniform float pop=0.;
varying float y;
void vertex(){
	// The supplied collection has no armature. Work in each actual mesh's standard 2.15-unit bind space.
	vec3 v=VERTEX;float side=smoothstep(-.105,.105,v.x)*2.-1.;
	float wave=sin(phase);
	float swing=wave*side;
	float foot=1.-smoothstep(.113,.614,v.y);
	if(form==1)foot*=.38;
	if(form==2)swing*=smoothstep(-.144,.144,v.z)*2.-1.;
	if(form==3)foot=0.;
	v.z+=effort*swing*foot*.22;
	v.y+=effort*max(0.,-cos(phase)*side*(form==2?sign(v.z):1.))*foot*.174;
	float arms=smoothstep(.31,.63,abs(v.x))*(1.-smoothstep(.413,.767,abs(v.y-.923)));
	if(form==2||form==3)arms*=.11;
	v.z-=swing*arms*effort*.129;
	v.y+=arms*(.029*breathe+.086*carried+.046*effort*cos(phase*2.));
	float chest=smoothstep(.09,1.12,v.y);
	v.xz*=1.+(.011*breathe+.046*squash)*chest;
	v.y*=1.-.069*squash+.006*breathe;
	v.x+=chest*(.012*breathe+.05*effort*wave);
	// Lean from the hips on a bench and tuck the back clear of the formed chair.
	float lower=rest_pose*(1.-smoothstep(.58,1.48,v.y));
	v.z*=1.-.41*lower;
	v.z+=foot*rest_pose*.28+lower*.043;
	v.y*=1.-.057*rest_pose;
	v.z+=eating*(chest*.07+arms*.085);
	v.y+=eating*arms*.137;
	y=v.y;VERTEX=v;
}
uniform float seated=0.;
void fragment(){
	vec3 col=texture(paint,UV).rgb;
	if(dot(NORMAL,VIEW)<0.)NORMAL=-NORMAL;
	vec3 mr=texture(finish_map,UV).rgb;
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO=col*vec3(1.01,.962,.846);
	ROUGHNESS=clamp(mr.g*.74,.31,.717);
	METALLIC=mr.b*.2;
	SPECULAR=.381;
	EMISSION=col*(.037+rim*.037+seated*.188)+vec3(.228,.36,.193)*pop*rim;
	AO=.787+.213*smoothstep(.02,.371,y);
}
