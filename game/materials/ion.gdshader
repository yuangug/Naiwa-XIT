shader_type spatial;
render_mode blend_add,cull_disabled,depth_draw_never,unshaded,shadows_disabled,fog_disabled;
instance uniform float drive=.0;
instance uniform float pulse=.0;
instance uniform float clock_time=.0;
varying vec2 path;
void vertex(){
	path=UV;
	float n=smoothstep(.0,.94,UV.y);
	float ripple=.039*cos(UV.x*43.9823+UV.y*11.-clock_time*28.)+.026*sin(UV.y*14.-clock_time*35.);
	VERTEX.xy*=(1.+n*ripple)*(.96+.13*drive);
	VERTEX.z*=.818+drive*1.765+pulse*1.373;
}
void fragment(){
	float t=path.y;
	float s=clock_time;
	float fibre=sin(62.83185*path.x+11.*path.y-s*39.5)*.5+.5;
	float bands=pow(.5+.5*sin(24.*t-8.7*s+fibre*.186),2.);
	float core=1.-smoothstep(.025,.5,t);
	float density=(1.-smoothstep(.02,.98,t))*(.28+.096*bands+.17*core+.076*fibre);
	vec3 cold=mix(vec3(.009,.077,1.5),vec3(.056,1.6,2.4),.83*(1.-t));
	vec3 hot=mix(vec3(.09,.478,1.2),vec3(.43,1.811,2.85),1.-t);
	ALBEDO=mix(mix(cold,hot,pulse),vec3(2.172,2.837,3.372),core*.71);
	ALPHA=clamp(density*(.73+.261*drive),.0,.92);
}
