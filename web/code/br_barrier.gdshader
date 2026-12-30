shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
void fragment(){
	float y=UV.y;
	float beam=pow(max(0.,sin(UV.x*376.99+sin(y*70.+TIME*1.7)*.7)),18.);
	float line=pow(max(0.,cos(y*367.-TIME*2.)),48.);
	ALBEDO=mix(vec3(.155,.51,.77),vec3(.41,1.,.943),beam*.44+line*.46);
	ALPHA=(.155+.064*beam+.127*line)*smoothstep(.1,.66,y);
}
