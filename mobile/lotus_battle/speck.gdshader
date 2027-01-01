shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment(){
	vec2 q=2.*UV-1.;
	float d=length(q);
	float strength=pow(max(0.,1.-d),3.);
	float axis=min(abs(q.x),abs(q.y));
	float ray=exp(-42.*axis)*pow(max(0.,1.-d),1.76);
	float t=exp(-d*d*42.);
	ALBEDO=COLOR.rgb*(2.2+3.25*t)+vec3(.4,.25,.04)*t;
	ALPHA=clamp((.45*ray+strength*.42+t*.62)*COLOR.a,0.,1.);
}
