shader_type spatial;
render_mode cull_disabled, blend_mix,depth_draw_never;
instance uniform float seconds=0.;
instance uniform float strength=1.;
varying vec3 foam;
void vertex(){
	float t=clamp(seconds/(.44+.48*strength),0.,1.);
	float a=UV.x*6.283185;
	float h=UV.y;
	float spikes=.32+.241*sin(13.*a+.63)+.171*sin(7.*a-2.75)+.132*sin(23.*a-.284);
	float v=3.36*pow(t,.74)*(1.-t);
	float r=strength*(.137+t*2.531+h*h*(.223+spikes*.286)*v);
	VERTEX=vec3(cos(a)*r,(1.1+spikes)*v*strength*h-.021,sin(a)*r);
	foam=vec3(spikes,t,h);
}
void fragment(){
	float k=smoothstep(0.,.131,foam.y)*(1.-smoothstep(.36,1.,foam.y));
	float spray=clamp(foam.x*2.34+.94-foam.z*1.23,.0,1.);
	ALBEDO=mix(vec3(.103,.361,.406),vec3(.79,.956,.995),foam.z*.781+.211*foam.x);
	ROUGHNESS=.125;SPECULAR=.87;
	EMISSION=ALBEDO*.149;
	ALPHA=k*spray*.66;
}
