shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
instance uniform float seconds = 0.;
instance uniform vec4 burst = vec4(0.,0.,0.,1.);
varying vec3 tint;
mat2 turn(float a){
	float c=cos(a),s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}
void vertex(){
	vec4 r=INSTANCE_CUSTOM;
	float u=r.w*6.28;
	float t=max(0.,seconds-.12*r.x);
	float spin=t*(4.+r.z*8.)+u;
	vec3 p=VERTEX*(.35+r.z)*smoothstep(0.,.28,t+.085)*(1.-smoothstep(1.7,3.1,t+r.w*.87));
	p.yz=turn(spin*.84)*p.yz;
	p.xy=turn(spin+u)*p.xy;
	NORMAL.yz=turn(spin*.84)*NORMAL.yz;
	NORMAL.xy=turn(spin+u)*NORMAL.xy;
	vec3 v=vec3(r.x-.5,r.y*.47,r.z-.5)*burst.w+burst.xyz;
	vec3 offset=v*(1.-exp(-2.63*t))*.39;
	offset.xz+=vec2(sin(spin),cos(spin*.64))*.19*t;
	float drop=t*t*4.23/(1.+1.16*t);
	offset.y=max(-6.3,offset.y-drop);
	VERTEX=p+offset;
	tint=COLOR.rgb*(.71+r.y*.39);
}
void fragment(){
	if(dot(NORMAL,VIEW)<0.)NORMAL=-NORMAL;
	ALBEDO=tint;ROUGHNESS=.93;EMISSION=tint*.124;
}
