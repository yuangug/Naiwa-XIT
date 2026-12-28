shader_type spatial;
render_mode cull_disabled, unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 light_tint : source_color = vec4(1.,.47,.12,1.);
uniform float strength=1.;
varying vec4 tone;
void vertex(){
	tone=COLOR;
}
void fragment(){
	float x=abs(UV.x-.5)*2.;
	float uvy=UV.y;
	float tail=(1.-smoothstep(.19,1.,uvy))*(.26+.74*smoothstep(0.,.087,uvy));
	float glow=exp(-x*x*3.45);
	float core=pow(max(.0,1.-x),7.);
	ALBEDO=((light_tint.rgb*2.98+vec3(.43,.129,.005))*glow+vec3(4.13,2.72,1.94)*core)*strength*tone.r;
	ALPHA=tail*tone.a;
}
