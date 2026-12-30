shader_type spatial;
render_mode blend_mix, unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler3D curl_atlas : repeat_enable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform int slices: hint_range(6,32,1)=17;
instance uniform vec4 event=vec4(.1,.3,1.,1.);
instance uniform vec4 incident=vec4(0.,1.,0.,0.);
varying vec3 center;
varying float radius;
float sat(float x){return clamp(x,0.,1.);}
float interleave(vec2 uv){return fract(52.982*fract(dot(uv,vec2(.06711056,.00583715))));}
void vertex(){
	center=MODEL_MATRIX[3].xyz;
	radius=length(MODEL_MATRIX[0].xyz)*.5;
}
void fragment(){
	// Reconstruct the visible ray in world space and stop it at the solid campus mesh.
	vec3 rd=-normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ro=(CAMERA_POSITION_WORLD-center)/radius;
	float projection=dot(ro,rd);
	float discr=projection*projection-dot(ro,ro)+1.;
	if(discr<=0.)discard;
	float t0=max(0.,-projection-sqrt(discr));
	float t1=-projection+sqrt(discr);
	float depth=textureLod(scene_depth,SCREEN_UV,0.).r;
	vec4 v=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	float wall=length(v.xyz)/max(v.w,.00001)/radius;
	t1=min(t1,wall);
	if(t1<t0+.002)discard;
	float age=event.x;
	vec3 seed=vec3(event.y,fract(event.y*6.31),fract(event.y*17.47));
	float heat=event.z;
	float env=event.w;
	float phase=1.-smoothstep(.0,.6,age);
	float density_life=1.-smoothstep(.271,.964,age);
	vec3 up=vec3(0.,1.,0.);
	vec3 lamp=normalize(vec3(-.489,.84,.47));
	vec3 normal=incident.xyz;
	float heavy=incident.w;
	float dt=(t1-t0)/float(slices);
	float t=t0+dt*interleave(FRAGCOORD.xy);
	vec3 sum=vec3(0.);
	float trans=1.;
	float adv=age*.648;
	for(int i=0;i<32;i++){
		if(i>=slices || trans<.034)break;
		vec3 p=ro+t*rd;
		float rr=length(p);
		vec3 q=p*(.435+.118*age)+seed-up*adv*.713-normal*age*.14;
		vec4 f=textureLod(curl_atlas,q,0.);
		vec3 warp=f.gba-.5;
		vec3 vorticity=vec3(warp.z-warp.y,warp.x-warp.z,warp.y-warp.x);
		vec3 loc=q+vorticity*(.133+.09*age);
		float billow=textureLod(curl_atlas,loc*1.639+vec3(.147,.596,.613)-up*adv*.196,0.).r;
		float detail=textureLod(curl_atlas,loc*4.271+up*adv*.28,0.).r;
		float erosion=f.r*.586+billow*.327+detail*.154;
		float lobes=length(p+.196*warp+.061*vorticity);
		float mass=.627-lobes+(erosion-.41)*.887;
		float cloud=smoothstep(-.092,.183,mass)*(1.-smoothstep(.826,.993,rr));
		float edge_fade=sat((wall-t)*7.71);
		float optical=cloud*(4.8+.95*heavy)*dt*density_life*edge_fade;
		float alpha=1.-exp(-optical);
		// The central flame cools into a soot cap. Uneven pockets stay hot in the outer rolls.
		float furnace=heat*(1.-smoothstep(.127,.694,age));
		float fire=sat(.008+furnace*(1.15-.899*rr+.58*(erosion-.43)+.841*(billow-.493)+.632*(detail-.49)-.269*p.y)-age*.21);
		float lum=sat(.472+.596*dot(p,lamp)-.264*(billow-.54)+.177*warp.y);
		vec3 body=mix(vec3(.025,.021,.02),vec3(.326,.294,.269),lum*lum);
		body*=env*(.77+age*.44);
		body+=vec3(.53,.121,.024)*furnace*max(.0,1.-rr);
		vec3 flame=mix(vec3(.35,.024,.002),vec3(2.44,.153,.005),smoothstep(.172,.59,fire));
		flame=mix(flame,vec3(4.57,1.54,.135),smoothstep(.541,.862,fire));
		flame=mix(flame,vec3(5.93,3.361,1.72),smoothstep(.798,.994,fire));
		vec3 rgb=mix(body,flame,smoothstep(.121,.365,fire));
		sum+=trans*alpha*rgb;
		trans*=1.-alpha;
		t+=dt;
	}
	float weight=1.-trans;
	if(weight<.004)discard;
	ALBEDO=sum/max(weight,.001);
	ALPHA=weight*mix(.703,.974,phase);
}
