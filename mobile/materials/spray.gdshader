shader_type spatial;
render_mode cull_disabled, blend_mix, depth_prepass_alpha;
instance uniform float seconds=0.;
instance uniform float strength=1.;
void vertex(){
	vec4 p=INSTANCE_CUSTOM;
	float angle=6.283185*p.x;
	float t=max(0.,seconds-p.y*.16);
	float speed=(.53+4.6*p.z)*strength;
	vec2 offset=vec2(cos(angle),sin(angle))*(speed*t+p.w*.36);
	float lift=(1.76+6.3*p.w)*strength;
	float h=lift*t-5.72*t*t;
	float alpha=smoothstep(-.08,.19,h)*(1.-smoothstep(1.28,1.88,t));
	VERTEX*=alpha*(.63+.79*p.y);
	VERTEX.y*=.93+abs(lift-11.44*t)*.38;
	VERTEX+=vec3(offset.x,h,offset.y);
}
void fragment(){
	ALBEDO=vec3(.68,.839,.913);
	EMISSION=vec3(.069,.105,.131);
	ROUGHNESS=.12;
	ALPHA=.72;
}
