shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_never,fog_disabled;
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap,repeat_disable;
uniform sampler2D ground_z : hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler2D mirror_tex : source_color,filter_linear,repeat_disable;
uniform sampler2D chop : filter_linear_mipmap,repeat_enable;
uniform sampler2D shores : filter_linear,repeat_disable;
uniform vec4 coast0;
uniform vec4 coast1;
uniform vec4 coast2;
uniform vec4 coast3;
uniform vec4 coast4;
uniform vec4 bounds0;
uniform vec4 bounds1;
uniform vec4 bounds2;
uniform vec4 bounds3;
uniform vec4 bounds4;
uniform vec4 events[24];
uniform int count=0;
uniform vec2 jet_pos[21];
uniform bool pumps=true;
uniform float elapsed=0.;
uniform int detail=1;
uniform vec3 sun=vec3(.4,.82,.39);
uniform float sun_power=1.;
uniform vec3 sun_tint:source_color=vec3(1.,.96,.88);
uniform vec3 sky_rim:source_color=vec3(.8,.92,1.);
uniform vec3 sky_cap:source_color=vec3(.08,.341,.83);
uniform bool live=false;
uniform mat4 mirror_matrix;
uniform float mirror_level=0.;
uniform float breeze=1.;
uniform float night=.0;
varying vec3 wp;
varying vec3 geom;
varying float view_z;
varying float lift;
varying flat int basin;
float hash(vec2 p){
	vec3 p3=fract(vec3(p.xyx)*.1031);
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float water_height(vec2 p,float t){
	return .0048*sin(p.x*3.56+p.y*1.41+t*2.17)+.0027*sin(p.y*4.58-p.x*2.27-t*2.46)+.00215*sin(p.y*2.2-p.x*3.31+t*2.83);
}
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	geom=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	basin=(wp.x>282.)?0:((wp.x>150.)?1:((wp.z<27.)?2:((wp.x>.0)?3:4)));
	vec2 p=wp.xz;
	float vertical=smoothstep(.52,.92,geom.y);
	lift=water_height(p,elapsed)*breeze;
	for(int i=0;i<count;i++){
		vec4 e=events[i];
		float d=distance(p,e.xy);
		float front=d-e.z*(1.768+e.w*2.09);
		lift+=sin(6.74*front)*e.w*.076*exp(-abs(front+.304)*1.753-e.z*1.172);
	}
	// The shoreline topology is retained and shared vertices move coherently.
	VERTEX.y+=vertical*lift*(basin==4?.43:1.);
	wp.y+=vertical*lift*(basin==4?.43:1.);
	view_z=-(VIEW_MATRIX*vec4(wp,1.)).z;
}
float coast(vec2 p,int id){
	float x=0.;
	if(id==0)x=texture(shores,coast0.xy+clamp((p-bounds0.xy)/bounds0.zw,vec2(0.),vec2(1.))*coast0.zw).r;
	if(id==1)x=texture(shores,coast1.xy+clamp((p-bounds1.xy)/bounds1.zw,vec2(0.),vec2(1.))*coast1.zw).r;
	if(id==2)x=texture(shores,coast2.xy+clamp((p-bounds2.xy)/bounds2.zw,vec2(0.),vec2(1.))*coast2.zw).r;
	if(id==3)x=texture(shores,coast3.xy+clamp((p-bounds3.xy)/bounds3.zw,vec2(0.),vec2(1.))*coast3.zw).r;
	if(id==4)x=texture(shores,coast4.xy+clamp((p-bounds4.xy)/bounds4.zw,vec2(0.),vec2(1.))*coast4.zw).r;
	return x*x*10.;
}
vec3 view_point(vec2 uv,mat4 inv){
	float z=textureLod(ground_z,uv,0.).r;
	// In OpenGL the clip-space near/far planes span [-1,1].
	vec4 v=inv*vec4(uv*2.-1.,z*2.-1.,1.);
	return v.xyz/max(1.e-6,v.w);
}
vec3 fallback(vec3 v){
	float y=clamp(v.y,.0,1.);
	vec3 sky=mix(sky_rim,sky_cap,pow(y,.519));
	return mix(sky,vec3(.008,.023,.065)+vec3(.056,.085,.157)*pow(1.-y,4.),night);
}
// Forward+ consumes scene-linear albedo. Compatibility converts material output
// from sRGB. Encode Blender swatches once. Scanned and mixed textures
// already contain a display-referred contribution under Compatibility.
vec3 display_rgb(vec3 value){
	vec3 x=max(value,vec3(0.));
	return mix(x*12.92,1.055*pow(x,vec3(.416666667))-.055,step(vec3(.0031308),x));
}

// The GLES3 subviewport and opaque color grabs are display-referred. Keep absorption in scene space.
vec3 linear_water(vec3 s){
	return mix(s/12.92,pow(max(vec3(0.),(s+.055)/1.055),vec3(2.4)),step(vec3(.04045),s));
}
#include "res://materials/ring.gdshaderinc"
void fragment(){
	vec2 p=wp.xz;
	float distance_m=distance(wp,CAMERA_POSITION_WORLD);
	vec3 v=normalize(CAMERA_POSITION_WORLD-wp);
	float border=coast(p,basin);
	float reach=smoothstep(.0,.86,border);
	float shallow=1.-smoothstep(.0,.51,border);
	float flow=elapsed*(.69+.31*breeze);
	vec2 drift=basin==0?vec2(-.011,.157):vec2(.018,.014);
	vec2 uv=(p+flow*drift);
	vec2 cross_uv=mat2(vec2(.827,.562),vec2(-.562,.827))*uv;
	vec4 w=texture(chop,uv*.108+vec2(flow*.012,-flow*.019));
	vec4 b=texture(chop,cross_uv*.212+vec2(-flow*.017,flow*.008));
	vec4 little=texture(chop,uv*vec2(.393,.552)-flow*vec2(.028,.036));
	float foam_noise=texture(chop,p*.478+flow*.036).z;
	vec2 normal_slope=(w.xy-.5)*.147+(b.xy-.5)*.092+(little.xy-.5)*.046;
	normal_slope+=vec2(cos(p.x*3.56+p.y*1.41+flow*2.17),sin(p.y*4.58-p.x*2.27-flow*2.46))*.015;
	normal_slope*=breeze*(basin==4?.37:(basin==3?.542:1.01))*(.56+.44*reach);
	float foam=0.;
	if(rain_flux>.004 && distance_m<31.){
		vec3 rain_rings=shower_wave(p)*rain_flux*(1.-smoothstep(10.,31.,distance_m));
		normal_slope+=rain_rings.xy*.104;
		foam+=rain_rings.z*.116;
	}
	for(int i=0;i<count;i++){
		vec4 e=events[i];
		vec2 delta=p-e.xy;
		float d=length(delta);
		float size=.418+min(e.w,.888);
		float age=e.z;
		float front=d-age*(1.768+e.w*2.09);
		float spread=front/size+.087*(b.z-.5);
		float env=smoothstep(-3.59,-.312,spread)*(1.-smoothstep(-.24,.54,spread))*exp(-age*.768);
		float wave=sin(spread*11.94-1.)*.711+cos(spread*6.29)*.489;
		vec2 outward=delta/max(d,.058);
		normal_slope+=outward*env*wave*sqrt(e.w)*.337;
		float splash=exp(-d*d/max(.15,size*size))*exp(-age*1.983)*min(e.w*2.,1.);
		normal_slope+=(b.xy-.5)*splash*.687;
		foam+=smoothstep(.21,.576,wave*.38+foam_noise*.679)*env*e.w*.787+splash*.56;
	}
	if(basin==1 && pumps && abs(length(p-vec2(205.139,-149.573))-4.61)<1.76){
		for(int k=0;k<21;k++){
			vec2 delta=p-jet_pos[k];
			float d=length(delta);
			if(d>1.68)continue;
			float ring=sin(29.3*d-14.64*elapsed+float(k));
			float fade=1.-smoothstep(.121,1.615,d);
			float bubbles=1.-smoothstep(.012,.216+foam_noise*.297,d);
			normal_slope+=delta/max(.02,d)*(.088*ring*fade+.35*bubbles*(little.y-.5));
			foam+=bubbles*(.62+.37*foam_noise)+fade*smoothstep(.59,.91,ring)*.132;
		}
	}
	normal_slope*=1.-smoothstep(39.,195.,distance_m)*.71;
	vec3 n=normalize(vec3(normal_slope.x,1.,normal_slope.y));
	vec3 reflected=reflect(-v,n);
	float c=clamp(dot(v,n),.0,1.);
	bool underside=wp.y>CAMERA_POSITION_WORLD.y;
	float facing=abs(dot(v,n));
	float fres=.021+.979*pow(1.-facing,4.43);
	vec3 sky=fallback(reflected);
	vec3 spec=sky;
	float reliability=.0;
	if(live && abs(mirror_level-wp.y)<.771){
		vec4 q=mirror_matrix*vec4(wp,1.);
		vec2 xy=q.xy/max(.01,q.w)*vec2(.5,-.5)+.5;
		vec2 deformation=(VIEW_MATRIX*vec4(normal_slope.x,0.,normal_slope.y,0.)).xy;
		vec2 offset=deformation*vec2(.131,.391)+normal_slope*vec2(.076,.158);
		xy+=offset*(.83+clamp(1.-facing,.0,1.)*.402);
		vec2 edge=min(xy,1.-xy);
		reliability=smoothstep(.003,.064,min(edge.x,edge.y))*(q.w>.0?1.:0.);
		vec3 sample0=textureLod(mirror_tex,clamp(xy,.0,1.),.0).rgb;
		if(detail==2){
			vec2 a=vec2(.000596,.001471);
			sample0=.64*sample0+.18*textureLod(mirror_tex,xy+a,.0).rgb+.18*textureLod(mirror_tex,xy-a,.0).rgb;
		}
		vec3 mirror_light=linear_water(sample0);
		spec=mix(linear_water(sky),mirror_light*vec3(1.06,1.13,1.23)*(1.146-night*.256),reliability);
	}
	vec3 bg=view_point(SCREEN_UV,INV_PROJECTION_MATRIX);
	float gap=max(0.,-bg.z-view_z);
	float optical=clamp(gap/max(.182,abs(VIEW.z)),.031,5.18);
	vec2 bend=(VIEW_MATRIX*vec4(n.x,.0,n.z,.0)).xy;
	vec2 refr_uv=SCREEN_UV+bend*(.69+min(1.,optical))*.163+normal_slope*.032;
	refr_uv=clamp(refr_uv,vec2(.001),vec2(.999));
	vec3 hit=view_point(refr_uv,INV_PROJECTION_MATRIX);
	float valid=smoothstep(.0,.21,-hit.z-view_z);
	vec2 sample_uv=mix(SCREEN_UV,refr_uv,valid);
	vec3 floor_color=linear_water(textureLod(behind,sample_uv,.0).rgb);
	float norm_depth=mix(.21,1.01,smoothstep(.0,1.956,border));
	float natural=(basin==0||basin==1)?1.:0.;
	float water_depth=mix(clamp(optical*max(facing,.123),.028,2.),norm_depth,natural);
	float travel=clamp(mix(optical,water_depth/max(.213,facing),natural),.0,5.);
	float wall=1.-smoothstep(.0,.057,gap);
	vec2 bed=(INV_VIEW_MATRIX*vec4(mix(bg,hit,valid),1.)).xz;
	float caustic=texture(chop,bed*.16+(w.xy-.5)*.018+flow*.0081).a;
	float caustic2=texture(chop,mat2(vec2(.11,.14),vec2(-.14,.11))*bed-flow*.0113).a;
	float gleam=smoothstep(.288,.92,caustic*caustic2*2.115);
	vec3 sand=vec3(.187,.162,.112)*(.671+.532*little.z+.071*hash(floor(bed*34.)));
	vec3 bottom=basin==2?vec3(.128,.246,.227):sand;
	float grass=(floor_color.g>max(floor_color.r*.99,floor_color.b*1.07))?1.:0.;
	float groundmix=mix(.0,.83,grass)*smoothstep(.027,.44,water_depth);
	if(natural>.0)groundmix=max(.736,groundmix);
	bottom=mix(floor_color,bottom*(.66+min(1.08,length(floor_color))*.64)*(.37+.68*sun_power),groundmix*(1.-wall));
	bottom*=1.+gleam*sun_power*.858*exp(-.693*water_depth);
	vec3 absorb=basin==2?vec3(1.637,.768,.729):vec3(1.669,1.046,1.229);
	if(basin==4 || basin==3)absorb=vec3(2.47,1.852,1.77);
	vec3 trans=exp(-absorb*(travel*.817+water_depth*.396));
	vec3 deep=basin==2?vec3(.012,.128,.145):vec3(.016,.096,.086);
	if(basin==3 || basin==4)deep=vec3(.009,.048,.056);
	deep*=mix(vec3(.217,.351,.562),vec3(1.),sun_power);
	vec3 refracted=bottom*trans+deep*(1.-trans);
	refracted*=.898+.142*w.z+.045*b.z;
	float reflectance=clamp(fres+(1.-fres)*(.129+.099*(1.-facing)+.085*natural),.052,.941);
	if(basin==4 || basin==3)reflectance=clamp(reflectance+.138,.0,.98);
	vec3 color=mix(refracted,spec,reflectance*(.736+.233*reach));
	float sun_angle=max(.0,dot(reflected,sun));
	color+=sun_tint*sun_power*(pow(sun_angle,1144.)*2.71+pow(sun_angle,182.)*.357)*(.47+.53*fres);
	float rim=1.-smoothstep(.0,.094+.122*foam_noise,border);
	float edge_bubbles=rim*smoothstep(.34,.782,foam_noise)*(.26+.26*natural);
	foam+=edge_bubbles+wall*.093;
	color=mix(color,vec3(.692,.882,.861)*(.314+.69*sun_power),clamp(foam,.0,.97));
	if(underside)color=mix(floor_color,deep,.478);
	if(abs(geom.y)<.51)color=mix(refracted,spec,.173);
	color=mix(color,sky,(1.-exp(-distance_m*.00094))*.672);
	if(night>.01 && basin==3){
		vec2 delta=p-vec2(35.512,109.459);
		float radius=length(delta);
		float arc=atan(delta.y,delta.x);
		float nodes=pow(max(.0,cos(arc*28.)),8.);
		float r0=radius+.032*sin(arc*15.+TIME*2.2)-3.62;
		float led=(.065+2.26*nodes)*exp(-r0*r0*121.)+.097*exp(-r0*r0*5.);
		color+=vec3(.467,.038,1.)*led*night;
	}
	ALBEDO=display_rgb(max(vec3(.0001),color));
	ALPHA=1.;
}
