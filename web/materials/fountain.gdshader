shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
uniform float seconds=0.;
uniform float dark=0.;
varying float intensity;
varying float drop;
void vertex(){
	vec4 r=INSTANCE_CUSTOM;
	float theta=r.w*6.283185;
	float spray=step(.71,r.y);
	float t=fract(r.x+seconds*(1.17+spray*(r.z-.5)*.364));
	float h=4.*t*(1.-t);
	float side=(r.z-.5)*(.034+spray*(.095+.108*t));
	vec3 base=vec3(side+.012*sin(t*16.+seconds*5.3),h*(.993+side*1.71),.5-t+side*.83);
	vec3 tangent=normalize(vec3(.0,4.-8.*t,-1.));
	vec3 p=VERTEX;
	VERTEX=base+p.x*vec3(1.,0.,0.)*.014+cross(tangent,vec3(1.,0.,0.))*p.z*.014;
	VERTEX+=tangent*p.y*mix(.126,.042,spray);
	VERTEX+=vec3(cos(theta),sin(theta*2.12),sin(theta))*(.007+spray*.035);
	intensity=(.38+.57*r.y)*(.62+sin(29.23*t+theta)*.306);
	drop=spray;
}
void fragment(){
	vec3 liquid=mix(vec3(.396,.723,.758),vec3(.934,1.,1.),intensity);
	ALBEDO=liquid;
	EMISSION=liquid*(.127+.27*dark);
	ROUGHNESS=.066;SPECULAR=.857;
	ALPHA=clamp(.363+intensity*.519,.14,.81);
}
