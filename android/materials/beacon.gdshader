shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled;
uniform float intensity=1.;
varying float power;
void vertex(){
	vec3 view_pos=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.)).xyz;
	float d=max(0.,-view_pos.z);
	power=intensity*(1.-smoothstep(405.,1880.,d));
	float width=min(12.,.621+.012*d);
	VERTEX=vec3(VERTEX.xy*width,0.);
	MODELVIEW_MATRIX=mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),vec4(0.,0.,1.,0.),vec4(view_pos,1.));
}
void fragment(){
	float r=distance(UV,vec2(.5))*2.;
	float core=1.-smoothstep(.063,.317,r);
	float halo=pow(1.-clamp(r,0.,1.),3.);
	vec3 tone=COLOR.rgb;
	ALBEDO=tone*(2.72*core+.696*halo)*power;
	ALPHA=1.;
}
