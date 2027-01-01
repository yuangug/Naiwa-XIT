shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://materials/filter.gdshaderinc"
uniform sampler2D shores : filter_linear,repeat_disable;
uniform sampler2D shimmer : filter_linear_mipmap,repeat_enable;
uniform vec4 coast0;
uniform vec4 coast1;
uniform vec4 coast2;
uniform vec4 bed0;
uniform vec4 bed1;
uniform vec4 bed2;





uniform sampler2DArray surfs : repeat_enable,filter_linear_mipmap_anisotropic;
vec4 web_sample(vec2 q,float layer){
	vec4 rgba=texture(surfs,vec3(q,layer));
	if(layer<2.5) rgba.rgb=pow(max(rgba.rgb,vec3(0.)),vec3(2.2));
	return rgba;
}
uniform float night=0.;
uniform sampler2D ground_cover:filter_linear,repeat_disable;
uniform sampler2D buried : filter_linear,repeat_disable;
uniform sampler2D cut_ground : filter_linear, repeat_disable;
uniform bool open_campus=false;
instance uniform float grade=0.;
instance uniform vec4 scorch_a=vec4(0.);
instance uniform vec4 scorch_b=vec4(0.);
uniform float damp=0.;


#include "res://materials/windows_web.gdshaderinc"
#include "res://materials/spill_web.gdshaderinc"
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

// The long and short sides of Huai De and the main library use the same axes.
// Do the projection here rather than projecting stone courses down a global axis.
vec2 lib_plane(vec2 v) {
	return vec2(dot(v,vec2(.822144,-.5692795)),dot(v,vec2(-.5692795,-.822144)));
}
vec2 local_clad(vec3 w,vec3 n) {
	vec2 q=lib_plane(w.xz-vec2(-93.129,73.4));
	vec2 a=abs(lib_plane(n.xz));
	return abs(n.y)>.625?q:vec2(a.x>a.y?q.y:q.x,w.y);
}
// Opaque curtain walls use their actual reflection probe and specular lobe.
// In the sky fallback, tint the transom by its reflected altitude and light.

#include "res://materials/surface_map.gdshaderinc"
#include "res://materials/field_finish.gdshaderinc"
#include "res://materials/puddles_web.gdshaderinc"
#include "res://materials/nature.gdshaderinc"
void vertex(){
	nature_sample=CUSTOM0;
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	finish=int(UV.x+.5);
}
uniform vec4 reflection_clip=vec4(0.,-999.,0.,-999.);
// Forward+ consumes scene-linear albedo. Compatibility converts material output
// from sRGB. Encode Blender swatches once. Scanned and mixed textures
// already contain a display-referred contribution under Compatibility.
vec3 display_rgb(vec3 value){
	vec3 x=max(value,vec3(0.));
	return mix(x*12.92,1.055*pow(x,vec3(.416666667))-.055,step(vec3(.0031308),x));
}

void fragment(){
	if(abs(CAMERA_POSITION_WORLD.y-reflection_clip.y)<.024 && distance(CAMERA_POSITION_WORLD.xz,reflection_clip.xz)<.13 && p.y<reflection_clip.w-.024)discard;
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
		vec3 tile=web_sample(uv*.191,0.).rgb;
		vec3 tile2=web_sample(uv*mat2(vec2(.074,.045),vec2(.045,-.074))+.461,0.).rgb;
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
				cover=textureLod(shores,coast2.xy+((p.xz-bed2.xy)/bed2.zw)*coast2.zw,0.).r;level=.932;
			}else if(p.y< -6.72 && p.x>bed1.x && p.x<bed1.x+bed1.z && p.z>bed1.y && p.z<bed1.y+bed1.w){
				cover=textureLod(shores,coast1.xy+((p.xz-bed1.xy)/bed1.zw)*coast1.zw,0.).r;level=-6.864;
			}else if(p.y< -10.12 && p.x>bed0.x && p.x<bed0.x+bed0.z && p.z>bed0.y && p.z<bed0.y+bed0.w){
				cover=textureLod(shores,coast0.xy+((p.xz-bed0.xy)/bed0.zw)*coast0.zw,0.).r;level=-10.114;
			}
			if(cover>.007){
				vec2 st=p.xz*.356;
				vec4 f=texture(shimmer,st*.397+TIME*.0063);
				vec4 f2=texture(shimmer,st.yx*.317-TIME*.0049+f.yx*.022);
				float light=smoothstep(.315,.892,f.a*f2.a*2.347);
				float gr=web_sample(st,1.).r;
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
				float grit=web_sample(p.xz*.32,1.).r;
				vec3 concrete=vec3(.192,.173,.149)*(.721+.633*grit+.179*slab_tint);
				rgb=mix(rgb,concrete*(1.-.18*gap),mask);
				NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*n,mask*.892));
			}
			float strike=textureLod(cut_ground,(p.xz+vec2(704.,448.))/vec2(1536.,864.),0.).r;
			if(strike>.01){
				vec2 st=p.xz*vec2(1.07,.923);
				float debris=web_sample(st*.59,1.).r;
				float grit=web_sample(st*.135,2.).g;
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
				vec2 rock=web_sample(st*.4,3.).rg-.5;
				NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*(n+vec3(rock.x,0.,rock.y)*.85),edge));
				r=mix(r,.911,edge);
			}
		}
	}else{
		vec3 rn=sample_surface(finish,p,n,d,rgb,r,spec,metal);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*rn);
	}
	// UV.y is zero on legacy geometry. Lit interiors retain a diffuse bounce at night.
	if(UV.y>.001 && finish!=8){
		em+=rgb*vec3(1.,.937,.841)*(.238+.073*night)*clamp(UV.y,0.,1.)*COLOR.a;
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
			float grit=web_sample(uv*.46,2.).r+web_sample(uv*.249,1.).r;
			float soot=smoothstep(-.41,2.27,near_cut+1.37*(grit-.43));
			rgb=mix(rgb,rgb*vec3(.231,.183,.126)+vec3(.031,.028,.023),soot*.784);
			em*=1.-soot;
			r=mix(r,.941,soot);
		}
	}
	AO=COLOR.a*contact;
	AO_LIGHT_AFFECT=.147;
	vec3 ground_color=rgb*mix(1.,COLOR.a,.226);
	ALBEDO=mix(ground_color,display_rgb(ground_color),kind_n>0?.89:finish==1 || finish==15 || finish==14?.06:.297);
	ROUGHNESS=specular_aa(r,NORMAL);METALLIC=metal;SPECULAR=spec;EMISSION=em;
}
