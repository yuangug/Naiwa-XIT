shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment(){
	float x=abs(2.*UV.x-1.);
	float aa=max(fwidth(x)*.45,.006);
	float center=1.-smoothstep(.0,.123+aa,x);
	float halo=exp(-3.7*x);
	float fading=smoothstep(.0,.53,UV.y);
	float a=(center*.9+halo*.77)*(1.-smoothstep(.64,1.,x))*fading;
	ALBEDO=COLOR.rgb*(1.31+.82*center)+center*.22;
	ALPHA=COLOR.a*a;
}
