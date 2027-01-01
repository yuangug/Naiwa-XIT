shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
instance uniform vec4 timing;
void fragment(){
	vec2 q=UV-.5;
	float p=abs(q.x)*2.;
	float w=max(.001,fwidth(p));
	float side=(1.-smoothstep(.011,.027+w,abs(p-.96)));
	float tip=smoothstep(.0,.105,.5-abs(q.y));
	float chevron=abs(fract(14.*UV.y-.36*p+timing.w*1.85)-.5);
	float runner=1.-smoothstep(.04,.14,chevron);
	float c=smoothstep(.0,.5,1.-p);
	float center=1.-smoothstep(.0,.051+w,p);
	ALBEDO=mix(vec3(.4,.006,.002),vec3(2.79,.413,.036),max(side,.61*center))+vec3(.39,.09,.0)*runner;
	ALPHA=clamp(.18+side+.17*runner+.37*timing.y*c+.23*center,.0,.99)*tip*timing.x;
}
