shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://materials/filter.gdshaderinc"
uniform sampler2D shimmer : filter_linear_mipmap,repeat_enable;
uniform sampler2D basin0 : filter_linear,repeat_disable;
uniform sampler2D basin1 : filter_linear,repeat_disable;
uniform sampler2D basin2 : filter_linear,repeat_disable;
uniform vec4 bed0;
uniform vec4 bed1;
uniform vec4 bed2;
uniform sampler2D grass : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grassn : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D roadn : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grain : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform float night=0.;
uniform sampler2D ground_cover:filter_linear,repeat_disable;
uniform sampler2D buried : filter_linear,repeat_disable;
uniform sampler2D cut_ground : filter_linear, repeat_disable;
uniform bool open_campus=false;
instance uniform float grade=0.;
instance uniform vec4 scorch_a=vec4(0.);
instance uniform vec4 scorch_b=vec4(0.);
uniform float damp=0.;
#include "res://materials/interior_light.gdshaderinc"
#include "res://materials/moving_walk.gdshaderinc"
#include "res://materials/windows.gdshaderinc"
#include "res://materials/spill.gdshaderinc"
varying vec3 p;
varying vec3 wn;
varying flat int finish;
float hash(vec2 uv){
	vec3 v=fract(vec3(uv.xyx)*.1031);v+=dot(v,v.yzx+33.33);return fract((v.x+v.y)*v.z);
}
uniform vec3 key_dir=vec3(.69,.61,.38);
uniform vec3 horizon_rgb:source_color=vec3(.77,.857,.965);
uniform vec3 overhead_rgb:source_color=vec3(.284,.544,.823);
uniform float overcast=0.;
#include "res://materials/sky_reflect.gdshaderinc"
#include "res://materials/axis_finish.gdshaderinc"
#include "res://materials/surface_map.gdshaderinc"
#include "res://materials/field_finish.gdshaderinc"
#include "res://materials/puddles.gdshaderinc"
#include "res://materials/nature.gdshaderinc"
void vertex(){
	nature_sample=CUSTOM0;
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	finish=int(UV.x+.5);
}
uniform vec4 reflection_clip=vec4(0.,-999.,0.,-999.);
uniform vec4 puddle_clip=vec4(0.,-999.,0.,-999.);
void fragment(){
	if((CAMERA_VISIBLE_LAYERS & 262144u)!=0u && abs(CAMERA_POSITION_WORLD.y-puddle_clip.y)<.024 && distance(CAMERA_POSITION_WORLD.xz,puddle_clip.xz)<.13 && p.y<puddle_clip.w)discard;
	if((CAMERA_VISIBLE_LAYERS & 262144u)!=0u && abs(CAMERA_POSITION_WORLD.y-reflection_clip.y)<.024 && distance(CAMERA_POSITION_WORLD.xz,reflection_clip.xz)<.13 && p.y<reflection_clip.w-.024)discard;
	vec3 rgb=COLOR.rgb;
	vec3 n=normalize(wn);
	if(dot(NORMAL,VIEW)<0.)NORMAL=-NORMAL;
	vec2 uv=abs(n.y)>.614 ? p.xz : (abs(n.x)>abs(n.z)?p.zy:p.xy);
	float r=.77; float spec=.29;
	vec3 em=vec3(0.);
	float metal=0.;
	float d=length(VERTEX);
	int kind_n=nature_kind();
	if(kind_n==20){
		rgb=nature_tint();r=.923;spec=.16;
	}else if(kind_n>0 && finish!=1 && finish!=3 && finish!=8 && finish!=25 && finish!=30){
		vec4 pigment=nature_color(kind_n,UV2);
		bool green=kind_n>=15 && kind_n<=18;
		if(kind_n==16 && pigment.a<.376) discard;
		vec4 grain_n=nature_relief(kind_n,UV2);
		float fall=1.-smoothstep(24.,93.,d);
		float strength=kind_n==10?.286:(green?.482:(kind_n==4?.88:.65));
		NORMAL=relief_normal(VERTEX,UV2,NORMAL,grain_n,strength*fall);
		rgb=pigment.rgb*mix(1.,grain_n.r,.68);
		r=clamp(grain_n.b,.24,.97);
		spec=green?.205:.326;
		if(kind_n==10){
			metal=.60;spec=.48;r=clamp(r*.82,.224,.73);
		}else if(kind_n==12){
			spec=.61;metal=.08;r=.224;
		}else if(green){
			r=max(.521,r);
			float back=max(0.,dot(-n,key_dir));
			em+=rgb*back*(1.-night)*.183;
		}else if(kind_n<=9){
			float wet=damp*(.32+.64*max(n.y,0.));
			r=mix(r,.307,wet);rgb*=1.-wet*.086;
		}
	}else
	if(finish==1){
		vec3 tile=texture(grass,uv*.191).rgb;
		vec3 tile2=texture(grass,uv*mat2(vec2(.074,.045),vec2(.045,-.074))+.461).rgb;
		vec3 blade=mix(tile,tile2,.31);
		vec3 dirt=texture(fabric_color,vec3(uv*.314,10.)).rgb;
		vec3 grass_hue=mix(vec3(.031,.081,.023),vec3(.129,.185,.053),smoothstep(.069,.238,dirt.g));
		rgb=mix(rgb*.427,grass_hue,.75)*(.685+blade.g*1.313);
		rgb*=.961+.276*tile2.g;
		vec2 bump=texture(fabric_bump,vec3(uv*.314,10.)).rg*2.-1.;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.,bump.y)*.29);
		r=.95;spec=.12;
		if(kind_n==17){
			vec4 turf=nature_color(17,UV2);
			vec4 root_map=nature_relief(17,UV2);
			float soft=1.-smoothstep(27.,97.,d);
			rgb=mix(rgb,turf.rgb*(.75+.25*root_map.r),.66+.19*soft);
			r=mix(.926,root_map.b,.46);
			NORMAL=relief_normal(VERTEX,UV2,NORMAL,root_map,.514*soft);
		}
		if(grade>0. && n.y>.34 && d<146.) {
			float cover=0.;
			float level=-15.;
			if(p.y<.94 && p.x>bed2.x && p.x<bed2.x+bed2.z && p.z>bed2.y && p.z<bed2.y+bed2.w){
				cover=textureLod(basin2,(p.xz-bed2.xy)/bed2.zw,0.).r;level=.932;
			}else if(p.y< -6.72 && p.x>bed1.x && p.x<bed1.x+bed1.z && p.z>bed1.y && p.z<bed1.y+bed1.w){
				cover=textureLod(basin1,(p.xz-bed1.xy)/bed1.zw,0.).r;level=-6.864;
			}else if(p.y< -10.12 && p.x>bed0.x && p.x<bed0.x+bed0.z && p.z>bed0.y && p.z<bed0.y+bed0.w){
				cover=textureLod(basin0,(p.xz-bed0.xy)/bed0.zw,0.).r;level=-10.114;
			}
			if(cover>.007){
				vec2 st=p.xz*.356;
				vec4 f=texture(shimmer,st*.397+TIME*.0063);
				vec4 f2=texture(shimmer,st.yx*.317-TIME*.0049+f.yx*.022);
				float light=smoothstep(.315,.892,f.a*f2.a*2.347);
				float gr=texture(asphalt,st).r;
				vec3 bottom=level>.0?vec3(.115,.158,.144):vec3(.117,.107,.073);
				vec2 pool_grid=p.xz*mat2(vec2(3.288,2.276),vec2(-2.276,3.288));
				float seam=level>.0?grid_aa(pool_grid,vec2(.035)):.0;
				float depth=max(.01,level-p.y);
				bottom*=.716+gr*1.187+f.b*.187-seam*.387;
				bottom*=vec3(.724,.922,.954)+(.63+1.04*light)*(.761-night*.69);
				bottom*=exp(-depth*vec3(.674,.331,.19));
				rgb=mix(rgb,bottom,smoothstep(.002,.101,cover));
				NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*(n+vec3(f.x-.5,.0,f.y-.5)*.142),.862));
				r=.844;spec=.094;
			}
		}
		if(open_campus&&grade>0. && n.y>.51) {
			float footprint=textureLod(buried,(p.xz+vec2(640.,416.))*5./vec2(7168.,3584.),.0).r;
			float mask=smoothstep(.179,.849,footprint);
			if(mask>.0){
				vec2 slab=p.xz*mat2(vec2(.82215,.56928),vec2(-.56928,.82215))*.493;
				float slab_tint=mix(.5,hash(floor(slab)),key_aa(slab));
				float gap=grid_aa(slab,vec2(.012));
				float grit=texture(asphalt,p.xz*.32).r;
				vec3 concrete=vec3(.192,.173,.149)*(.721+.633*grit+.179*slab_tint);
				rgb=mix(rgb,concrete*(1.-.18*gap),mask);
				NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*n,mask*.892));
			}
			float strike=textureLod(cut_ground,(p.xz+vec2(704.,448.))/vec2(1536.,864.),0.).r;
			if(strike>.01){
				vec2 st=p.xz*vec2(1.07,.923);
				float debris=texture(asphalt,st*.59).r;
				float grit=texture(grain,st*.135).g;
				float edge=smoothstep(.028,.346,strike+(grit-.24)*.27+(debris-.307)*.39);
				float charred=smoothstep(.641,1.,strike+grit*.192-debris*.32);
				vec2 cell=(st+vec2(grit,debris)*.086)*mat2(vec2(7.6,3.92),vec2(-5.672,8.717));
				float rim=20.;
				float stone=0.;
				for(int sy=-1;sy<=1;sy++){
					for(int sx=-1;sx<=1;sx++){
						vec2 q=floor(cell)+vec2(float(sx),float(sy));
						vec2 delta=q+mix(vec2(.07),vec2(.93),vec2(hash(q),hash(q+21.)))-cell;
						float value=dot(delta,delta);
						if(value<rim){rim=value;stone=hash(q+39.);}
					}
				}
				float chip=1.-smoothstep(.011,.084+stone*.091,rim+grit*.063-debris*.103);
				vec3 bed=mix(vec3(.153,.108,.069),vec3(.251,.204,.158),grit*.8);
				bed=mix(bed,vec3(.142,.134,.122)*(.19+stone*1.17),chip*.661);
				bed*=.49+debris*1.86+grit*.48;
				bed=mix(bed,bed*vec3(.31,.261,.22),charred*.862);
				rgb=mix(rgb,bed,edge);
				vec2 rock=texture(roadn,st*.4).rg-.5;
				NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*(n+vec3(rock.x,0.,rock.y)*.85),edge));
				r=mix(r,.911,edge);
			}
		}
	}else if(finish==27){
		// Inlaid paving is already tessellated by stone. Do not project a competing tile grid.
		vec3 tile_sample=texture(fabric_color,vec3(uv*.72,13.)).rgb;
		float value=dot(tile_sample,vec3(.24,.62,.14));
		float fleck=clamp(value-.275,-.215,.322);
		rgb*=1.+fleck*.39;
		r=mix(.616+fleck*.281,.283,damp);spec=.326;
		vec3 tg=fabric_tangent(n);
		vec2 micro=texture(fabric_bump,vec3(uv*.72,13.)).rg*2.-1.;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*(tg*micro.x+cross(n,tg)*micro.y)*(.167*(1.-smoothstep(14.,46.,d))));
	}else if(finish==28){
		r=.314;spec=.462;
		float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),4.);
		rgb=mix(rgb,vec3(.79,.416,.355),.053*edge);
	}else if(finish==29){
		// Match the three packed stone scans by the original linear swatch.
		float layer=rgb.r<.34?18.:(rgb.r-rgb.g<.054?17.:16.);
		vec3 rock=texture(fabric_color,vec3(uv/.642,layer)).rgb;
		rgb=mix(rgb,rock,.964);
		r=.785;spec=.271;
		vec3 tg=fabric_tangent(n);
		vec2 tooth=texture(fabric_bump,vec3(uv/.642,13.)).rg*2.-1.;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*(tg*tooth.x+cross(n,tg)*tooth.y)*(.35*(1.-smoothstep(8.,32.,d))));
	}else if(finish==30){
		float glint=.5+.5*sin(dot(p,vec3(1.17,2.84,.61))*7.+TIME*3.2);
		rgb*=.84+.20*glint;
		r=.166+.12*glint;spec=.53;
		em+=rgb*(.042+.06*glint);
	}else if(finish==3){
		vec2 loc=lib_plane(p.xz-vec2(-93.129,73.4));
		if(kind_n==12){
			vec4 gl=nature_relief(12,UV2);
			NORMAL=relief_normal(VERTEX,UV2,NORMAL,gl,.154);
			rgb=mix(rgb,nature_color(12,UV2).rgb,.32);
		}
		float facing=clamp(abs(dot(NORMAL,VIEW)),0.,1.);
		bool focus=(abs(loc.x)<67. && abs(loc.y)<37.) || (abs(loc.x-153.636)<36. && abs(loc.y-105.86)<17.);
		campus_pane(normalize(p-CAMERA_POSITION_WORLD),p,n,facing,focus,rgb,em,r,metal,spec);
	}else if(finish==25){
		// Local display glass retains a cool dark anti-reflective coating.
		float facing=clamp(abs(dot(NORMAL,VIEW)),.0,1.);
		rgb=vec3(.008,.018,.024)+rgb*.073;
		spec=.355;r=.213;metal=.088;
		em=vec3(.005,.012,.017)*(.491+.5*facing);
	}else if(finish==14) {
		vec2 leaf_uv=local_clad(p,n);
		rgb*=.728+.632*texture(grass,leaf_uv*.56).g;
		r=.648;spec=.293;
		em+=rgb*max(0.,dot(-n,key_dir))*(1.-night)*.124;
	}else if(finish==8){
		r=.352;em+=mix(rgb,vec3(1.,.79,.527),.255)*(.623+night*2.256);
	}else{
		vec3 rn=sample_surface(finish,p,n,d,rgb,r,spec,metal);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*rn);
	}
	// UV.y is zero on legacy geometry. Lit interiors retain a diffuse bounce at night.
	if(UV.y>.001 && finish!=8){
		em+=rgb*vec3(1.,.937,.841)*(.238+.073*night)*clamp(UV.y,0.,1.)*COLOR.a;
	}
	if(d<36. && abs(n.y)>.91 && abs(p.x-walk_place.x)<44. && abs(p.z-walk_place.y)<39. && p.y<10.2 && p.y>3.1)walk_finish(p,d,rgb,r,metal);
	// Dynamic destruction can change the local occluder set. In that mode use real-time SSAO only.
	if(!open_campus && d<92. && p.y<21. && p.x<32. && p.x> -456. && abs(p.z)<208. && abs(n.y)>.978 && (finish==10||finish==7||finish==11||finish==0||finish==9)){
		vec2 diffuse=interior_shade(p,d);
		float mix_in=1.-smoothstep(62.,92.,d);
		float shade=mix(1.,pow(diffuse.x,1.392),mix_in);
		float pool=diffuse.y*mix_in;
		vec3 bounce=vec3(1.0,.964,.911)*(.105+night*.114)*pool;
		em=(em+rgb*bounce)*shade;
		rgb*=shade*(1.+.16*pool);
		r=mix(r,.347,.59*pool);
	}
	// The old roofs and the stepped courts share a terrain mesh. Match height
	// before shading so a building shadow does not stamp through to a lower floor.
	float contact=1.;
	if(p.y<8. && d<172. && abs(n.y)>.582){
		vec2 ground_uv=(p.xz+vec2(640.,416.))*5./vec2(7168.,3712.);
		vec4 sample_p=textureLod(ground_cover,ground_uv,0.);
		float height=dot(sample_p.rg,vec2(65.28,.255))-27.;
		float exposed=1.-smoothstep(.184,1.03,abs(p.y-height));
		float falloff=1.-smoothstep(121.,172.,d);
		if(!open_campus)contact=1.-(1.-sample_p.b)*exposed*falloff;
		float worn=1.-sample_p.a;
		if((finish==15 || finish==1) && p.y<1.61 && n.y>.685){
			float wide=texture(fabric_color,vec3(p.xz*.071,8.)).g;
			float sward=texture(fabric_color,vec3(p.xz*.379+vec2(.29,.14),10.)).g;
			float sheen=smoothstep(.056,.219,sward);
			vec3 loam=mix(vec3(.043,.087,.032),vec3(.091,.16,.047),sheen);
			loam*=clamp(.633+1.275*wide+.965*sward,.661,1.463);
			float active=exposed*falloff*(finish==1?.52:.82)*(1.-night*.278);
			if(open_campus){
				active*=1.-smoothstep(.071,.235,textureLod(cut_ground,(p.xz+vec2(704.,448.))/vec2(1536.,864.),0.).r);
			}
			rgb=mix(rgb,loam,active);
			rgb*=1.-worn*active*.258;
			spec=mix(spec,.115,active);
		}
		rgb*=mix(1.,contact,.607);
	}
	settle(finish,p,n,d,rgb,r,spec);
	if(night>.001)campus_lamps(p,n,finish,rgb,em);
	if(rainfall>.0001 && d<196. && abs(n.y)>.94 && finish!=8 && finish!=3 && UV.y<.015){
		wet_surface(p,n,CAMERA_POSITION_WORLD,mat3(VIEW_MATRIX),finish,d,rgb,r,spec,NORMAL,em);
	}
	if(scorch_a.w>0.){
		float near_cut=max(scorch_a.w-distance(p,scorch_a.xyz),scorch_b.w-distance(p,scorch_b.xyz));
		if(near_cut>-.68){
			float grit=texture(grain,uv*.46).r+texture(asphalt,uv*.249).r;
			float soot=smoothstep(-.41,2.27,near_cut+1.37*(grit-.43));
			rgb=mix(rgb,rgb*vec3(.231,.183,.126)+vec3(.031,.028,.023),soot*.784);
			em*=1.-soot;
			r=mix(r,.941,soot);
		}
	}
	AO=COLOR.a*contact;
	AO_LIGHT_AFFECT=.147;
	ALBEDO=rgb*mix(1.,COLOR.a,.226);
	ROUGHNESS=specular_aa(r,NORMAL);METALLIC=metal;SPECULAR=spec;EMISSION=em;
}
