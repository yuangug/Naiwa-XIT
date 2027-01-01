shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never, fog_disabled;
instance uniform float seconds=0.;
instance uniform float strength=1.;
varying float amount;
varying float hue;
varying vec2 shine;
void vertex(){
	vec4 rand4=INSTANCE_CUSTOM;
	float a=6.2831853*rand4.x;
	float t=max(0.,seconds-rand4.y*.16);
	float speed=(.53+4.6*rand4.z)*strength;
	vec2 dir=vec2(cos(a),sin(a));
	vec2 offset=dir*(speed*t+rand4.w*.36);
	float v=(1.76+6.3*rand4.w)*strength;
	float h=v*t-5.72*t*t;
	vec3 center=(MODELVIEW_MATRIX*vec4(offset.x,h,offset.y,1.)).xyz;
	vec3 motion=mat3(MODELVIEW_MATRIX)*vec3(dir.x*speed,v-11.44*t,dir.y*speed);
	vec2 along=normalize(motion.xy+vec2(.0003,.0002));
	vec2 side=vec2(along.y,-along.x);
	float wet=smoothstep(-.08,.19,h)*(1.-smoothstep(1.28,1.88,t));
	float radius=(.0147+.0245*rand4.y*rand4.y)*smoothstep(.06,1.1,-center.z);
	float trail=.0026*min(10.,length(motion.xy));
	vec2 offset_view=side*VERTEX.x*radius+along*VERTEX.y*(radius+trail);
	center.xy+=offset_view*wet;
	POSITION=PROJECTION_MATRIX*vec4(center,1.);
	amount=wet*(.63+.35*rand4.z)*smoothstep(.09,1.39,-center.z);
	hue=rand4.y;
	shine=vec2(dot(side,vec2(-.4,.82)),dot(along,vec2(-.4,.82)));
}
void fragment(){
	vec2 p=vec2(UV.x,1.-UV.y)*2.-1.;
	p.x*=1.-p.y*.094;
	float rr=dot(p,p);
	float aa=clamp(fwidth(rr)*.52,.04,.57);
	float mask=1.-smoothstep(.908-aa,.908+aa,rr);
	float edge=smoothstep(.14,.99,rr);
	float high=1.-smoothstep(.0,.16,dot(p-shine*.583,p-shine*.583));
	float glint=1.-smoothstep(.0,.09,dot(p+shine*.692,p+shine*.692));
	vec3 water=mix(vec3(.113,.281,.378),vec3(.51,.89,1.173),edge);
	ALBEDO=water+vec3(1.789,1.914,2.343)*high+vec3(1.32,.864,.463)*glint;
	ALPHA=mask*clamp((.226+.484*edge+.742*high+.47*glint+.076*hue)*amount,.0,.961);
}
