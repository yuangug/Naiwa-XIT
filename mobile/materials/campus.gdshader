shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://materials/filter.gdshaderinc"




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

uniform sampler2D cut_ground : filter_linear, repeat_disable;
uniform bool open_campus=false;
instance uniform float grade=0.;
instance uniform vec4 scorch_a=vec4(0.);
instance uniform vec4 scorch_b=vec4(0.);
uniform float damp=0.;
#include "res://materials/interior_light.gdshaderinc"
#include "res://materials/moving_walk.gdshaderinc"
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
#include "res://materials/sky_reflect.gdshaderinc"
// Forward+ consumes scene-linear albedo. Compatibility converts material output
// from sRGB. Encode Blender swatches once. Scanned and mixed textures
// already contain a display-referred contribution under Compatibility.
vec3 display_rgb(vec3 value){
	vec3 x=max(value,vec3(0.));
	return mix(x*12.92,1.055*pow(x,vec3(.416666667))-.055,step(vec3(.0031308),x));
}
// Coordinate system, scale, axes and volume edges match precinct_light.gd.
uniform sampler2D campus_view : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 view_origin = vec4(0.0);
uniform vec4 view_extent = vec4(0.0);
vec3 local_ibl(vec3 at,vec3 ray,vec3 sky,float roughness) {
	if(view_origin.w < .001) return sky;
	vec3 offset=at-view_origin.xyz;
	vec3 east=vec3(.822144041,0.,-.569279523);
	vec3 north=vec3(-.569279523,0.,-.822144041);
	vec3 box_pos=vec3(dot(offset,east),offset.y-view_extent.w,dot(offset,north));
	vec3 edge=view_extent.xyz-abs(box_pos);
	float blend=view_origin.w*smoothstep(-.8,4.5,min(edge.x,min(edge.y,edge.z)));
	if(blend<.001) return sky;
	vec3 d=vec3(dot(ray,east),ray.y,dot(ray,north));
	vec3 faces=(view_extent.xyz-sign(d)*box_pos)/max(abs(d),vec3(.00002));
	float depth=max(.0,min(faces.x,min(faces.y,faces.z)));
	vec3 corrected=normalize(offset+depth*ray+vec3(.000001));
	vec2 texcoord=vec2(.5+atan(corrected.z,corrected.x)/TAU,clamp(.5-asin(clamp(corrected.y,-1.,1.))/PI,.007,.993));
	vec3 hit=textureLod(campus_view,texcoord,clamp(roughness*7.-.32,0.,5.)).rgb;
	return mix(sky,hit*1.38,clamp(blend*1.10,0.,.955));
}

#include "res://materials/axis_finish.gdshaderinc"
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
		rgb*=.728+.632*web_sample(leaf_uv*.56,0.).g;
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
			float grit=web_sample(uv*.46,2.).r+web_sample(uv*.249,1.).r;
			float soot=smoothstep(-.41,2.27,near_cut+1.37*(grit-.43));
			rgb=mix(rgb,rgb*vec3(.231,.183,.126)+vec3(.031,.028,.023),soot*.784);
			em*=1.-soot;
			r=mix(r,.941,soot);
		}
	}
	// Indirect skylight is tinted by the same vertex AO and terrain contact used on PC.
	float sky_mask=clamp(COLOR.a*contact,.0,1.);
	if(finish!=8 && finish!=1 && finish!=14 && finish!=15){
		float fill=(1.-night*.867)*(.053+.045*overcast)*(1.-smoothstep(.32,.8,dot(rgb,vec3(.22,.71,.07))));
		em+=sqrt(max(rgb,vec3(.0)))*vec3(.891,.961,1.14)*sky_mask*fill;
	}
	AO=COLOR.a*contact;
	AO_LIGHT_AFFECT=.147;
	vec3 body_color=rgb*mix(1.,COLOR.a,.226);
	float converted=finish==28?1.:(finish==3?.746:(finish==27?.42:(finish==14?.266:(finish==1 || finish==15?.04:.313))));
	ALBEDO=mix(body_color,display_rgb(body_color),kind_n>0 && finish!=3?.90:converted);
	em=mix(em,display_rgb(em),finish==3?.82:.396);
	ROUGHNESS=specular_aa(r,NORMAL);METALLIC=metal;SPECULAR=spec;EMISSION=em;
}
