shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D bark_relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 key_dir=vec3(.69,.61,.38);
uniform float daylight=1.;
uniform sampler2D night_map : filter_linear,repeat_disable;
varying flat float whitewash;
varying flat float crown_tone;
uniform sampler2D canopy : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D bark : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform int mode = 0;
uniform float reach=105.;
uniform float wind=.075;
instance uniform float break_y=-1.;
instance uniform vec4 sight=vec4(0.);
varying vec3 scene_point;
varying vec3 local;
varying float dist;
varying float height;
varying flat float facing_weight;
#include "res://materials/nature.gdshaderinc"
void vertex(){
	nature_sample=CUSTOM0;
	local=VERTEX;
	vec3 home=MODEL_MATRIX[3].xyz;
	height=length(MODEL_MATRIX[1].xyz)*10.;
	vec2 delta=home.xz-vec2(-93.129,73.4);
	float x=dot(delta,vec2(.822144,-.5692795));
	float y=dot(delta,vec2(-.5692795,-.822144));
	bool library=x> -51. && x<52. && y> -39.4 && y< -37.52;
	bool shop=x> -122. && x< -93.3 && y>188.8 && y<199.87;
	bool shade=x> -239. && x< -93. && abs(y-79.534+.015952*(x+147.667))<6.183;
	bool east=x> -85.92 && x< -73.4 && y>88. && y<124.3;
	bool court=x>23.5 && x<57. && y> -48.62 && y< -47.16;
	whitewash=mode==0 && (library||shop||shade||east||court)?1.:0.;
	if(mode==0 && shade && abs(y-74.713+.015952*(x+147.667))<.212)whitewash=2.;
	crown_tone=fract(sin(dot(floor(home.xz*8.),vec2(.841,.263)))*156.371);
	// Use the player camera for both colour and depth passes. A light-space
	// camera used here used to cull the very trees that should cast the shadow.
	dist=distance(home,MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	// The trunk stays on the exact gameplay footprint. Open up the upper
	// branches of mature specimens and the cards on their leaf clusters together.
	float spread=smoothstep(2.85,6.4,local.y)*(.078+.089*crown_tone);
	VERTEX.xz*=1.+spread;
	facing_weight=1.;
	if(mode==2){
		// Cull the grazing planes before rasterisation, including the
		// horizontal slice through each canopy in a low drone view.
		vec3 to_eye=normalize(MAIN_CAM_INV_VIEW_MATRIX[3].xyz-home);
		int card=VERTEX_ID/4;
		vec3 axis=normalize(MODEL_MATRIX[card==0?2:card==1?0:1].xyz);
		float angle=abs(dot(to_eye,axis));
		facing_weight=smoothstep(card==2?.37:.23,card==2?.60:.51,angle);
		if(facing_weight<.004)VERTEX=vec3(0.);
	}
	float foliage_range=reach*clamp(height*.131,.42,1.21);
	if(break_y<0. && ((mode==2 && dist<foliage_range-.005) || (mode!=2 && dist>=foliage_range+.005))) VERTEX=vec3(0.);
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	scene_point=wp;
	if(mode==1){
		float sway=sin(home.z*.7+home.x*.57+TIME*.96)+.375*sin(wp.y*2.+TIME*2.7+wp.z);
		VERTEX.x+=wind*sway*clamp(local.y*.163,0.,1.);
		VERTEX.z+=wind*.44*cos(wp.z*.234+TIME*1.2);
	}
}
uniform vec4 reflection_clip=vec4(0.,-999.,0.,-999.);
uniform vec3 view_eye=vec3(0.,-2000.,0.);
uniform vec4 view_target=vec4(0.);
void fragment(){
	if(distance(CAMERA_POSITION_WORLD,view_eye)<.129){
		vec3 delta=scene_point-view_eye;
		vec3 aim=view_target.xyz-view_eye;
		float u=dot(delta,aim)/max(.08,dot(aim,aim));
		if(u>=0. && u<1.016){
			float radius=1.263*(1.-u)+view_target.w*u;
			radius+=sin(u*3.14)*.416;
			float inner=length(delta-aim*u)/radius;
			if(inner<1.024){
				float noise=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
				if(inner<.66+noise*.364)discard;
			}
		}
	}
	if((CAMERA_VISIBLE_LAYERS & 262144u)!=0u && abs(CAMERA_POSITION_WORLD.y-reflection_clip.y)<.024 && distance(CAMERA_POSITION_WORLD.xz,reflection_clip.xz)<.13 && scene_point.y<reflection_clip.w-.024)discard;
	float lod=reach*clamp(height*.131,.42,1.21);
	if(break_y>=0.){
		if(local.y<break_y) discard;
		vec3 ray=sight.xyz-CAMERA_POSITION_WORLD;
		float t=dot(scene_point-CAMERA_POSITION_WORLD,ray)/max(.004,dot(ray,ray));
		if(t>0. && t<.985){
			float d=distance(scene_point,CAMERA_POSITION_WORLD+ray*t);
			if (d<(.29+t*sight.w))discard;
		}
	}else if((mode==2 && dist<lod) || (mode!=2 && dist>=lod))discard;
	vec3 base=COLOR.rgb;
	int nk=mode==2?0:nature_kind();
	float leaf_r=mode==0?.862:.715;
	vec4 fresh=vec4(1.);
	vec4 detail_n=vec4(1.,.5,.7,.5);
	if(nk>0 && nk<20){
		fresh=nature_color(nk,UV2);
		detail_n=nature_relief(nk,UV2);
		leaf_r=clamp(detail_n.b,.451,.945);
	}
	float a=1.;
	if(mode==0){
		if(dot(NORMAL,VIEW)<0.)NORMAL=-NORMAL;
		vec2 u=vec2(local.x+.51*local.z,local.y)*vec2(1.37,.544);
		vec3 ref=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
		float side=abs(ref.x);
		u.x=mix(scene_point.x,scene_point.z,smoothstep(.49,.81,side))*1.255;
		u.x+=.067*sin(scene_point.y*1.71+crown_tone*2.443);
		vec3 wood=nk==13?fresh.rgb:texture(bark,u).rgb;
		vec3 cool=vec3(.104,.078,.055)*(.782+crown_tone*.234);
		vec3 pores=texture(bark,vec2(local.z*1.53-local.x,local.y)*vec2(2.223,1.716)).rgb;
		base=mix(mix(base,cool,.589),wood,.695);
		base*=.762+min(.433,pores.g*2.43);
		float bottom=local.y*height*.1;
		// Pale grey palm trunks have a fine smooth shaft above the white base.
		float paint=min(whitewash,1.)*(1.-smoothstep(1.086,1.104,bottom+wood.g*.232));
		if(whitewash>1.5){
			float bands=sin(local.y*35.2+wood.r*2.1+.27*sin(local.z*4.));
			vec3 stem=vec3(.457,.446,.401)*(.837+wood.g*.571+bands*.045);
			base=mix(base,stem,1.-smoothstep(7.41,8.17,local.y));
		}
		vec3 primed=vec3(.686,.691,.652)*(.704+min(wood.r*1.74,.453));
		base=mix(base,primed,paint*(.733+smoothstep(.013,.088,wood.r)*.267));
		vec3 vertical=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
		vec3 sideways=cross(vertical,NORMAL);
		vec2 bark_xy=nk>0?vec2(0.):texture(bark_relief,u).rg*2.-1.;
		NORMAL=normalize(NORMAL+(sideways*bark_xy.x+cross(NORMAL,sideways)*bark_xy.y)*.656);
		base*=.577+.423*smoothstep(-.062,.596,bottom);
		if(nk==13){
			base=mix(base,fresh.rgb*detail_n.r,.705*(1.-paint)*(whitewash>1.5?.182:1.));
		}else if(nk==15 || nk==18){
			base=fresh.rgb*mix(1.,detail_n.r,.69);
			BACKLIGHT=base*vec3(.81,.872,.4);
		}else if(COLOR.g>COLOR.r*1.302 && COLOR.g>COLOR.b*1.371){
			float rib=.5+sin(dot(local,vec3(97.1,39.3,53.2)))*.083;
			base=mix(base,COLOR.rgb*vec3(.86,.78,.72),.93)*(.654+rib*.545);
			BACKLIGHT=base*vec3(.81,.872,.4);
		}
	}else{
		vec4 tile=nk==16?fresh:texture(canopy,UV);
		if(COLOR.a<.5&&mode==1)tile.rgb=vec3(dot(tile.rgb,vec3(.212,.714,.074)));
		a=tile.a;
		if(mode==2)a*=mix(.136,1.,facing_weight);
		base=nk==16?tile.rgb*detail_n.r:(mode==1 ? base*tile.rgb : tile.rgb*.96);
		if(mode==2){
			// Estimate a crown normal from position, not from the three intersecting
			// proxy planes. Match the centre height of each species' orthographic bake.
			vec3 branch=vec3(local.x, max(.96,local.y-4.7), local.z);
			vec3 radial=normalize((MODEL_MATRIX*vec4(branch,0.)).xyz);
			float lightness=dot(base,vec3(.212,.716,.072));
			vec3 varied=normalize(radial*.78+vec3(.02,.54+1.71*lightness,.04));
			NORMAL=normalize(mat3(VIEW_MATRIX)*varied);
			base*=mix(vec3(.54,.566,.54),vec3(1.019,1.014,.923),smoothstep(.09,.76,local.y*.10));
			base*=.824+.257*smoothstep(.035,.142,lightness);
		}
		else {
			if(dot(NORMAL,VIEW)<0.)NORMAL=-NORMAL;
			NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(.0,.38,.0));
		}
		float lum=dot(base,vec3(.214,.715,.071));
		float warmth=smoothstep(.016,1.,crown_tone);
		base=mix(base,vec3(lum),.086)*mix(vec3(.696,.868,.851),vec3(1.183,1.142,.888),warmth);
		float inside=1.-smoothstep(.4,4.3,length(local.xz));
		float cover=inside*(1.-smoothstep(6.1,9.6,local.y))*step(2.5,local.y);
		base*=1.-.316*cover;
		AO=1.-.45*cover;
		AO_LIGHT_AFFECT=.31;
		if(mode==1){
			float skyward=smoothstep(.218,.955,local.y*.1);
			base*=mix(vec3(.561,.716,.634),vec3(1.166,1.141,.962),skyward);
			vec3 ridge=normalize((MODEL_MATRIX*vec4(local.x,.15+max(.0,local.y-6.)*.82,local.z,.0)).xyz);
			NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*ridge*.364);
			BACKLIGHT=base*vec3(1.39,1.15,.51)*.575;
		}
		float vein=max(0.,dot(-NORMAL,mat3(VIEW_MATRIX)*key_dir));
		float through=pow(max(0.,dot(mat3(VIEW_MATRIX)*key_dir,-VIEW)),3.);
		float rim=(.037+.156*vein+.197*through)*(mode==1?1.:.54);
		EMISSION=base*mix(.034,rim,daylight)*vec3(1.108,1.,.69);
	}
	if (daylight<.41 && scene_point.y<12.){
		vec3 bounce=textureLod(night_map,(scene_point.xz+vec2(640.,416.))/vec2(1280.,800.),0.).rgb;
		EMISSION+=base*bounce*bounce*(1.-smoothstep(.0,.41,daylight))*(1.-smoothstep(3.7,11.,scene_point.y))*1.33;
	}
	if(nk>0){
		NORMAL=relief_normal(VERTEX,UV2,NORMAL,detail_n,(nk==13?.785:.487)*(1.-smoothstep(15.,69.,dist)));
	}
	ALBEDO=base;
	ALPHA=a;
	ALPHA_SCISSOR_THRESHOLD=mode==2?.292:.384;
	ROUGHNESS=leaf_r;
	SPECULAR=mode==0?.187:.212;
}
