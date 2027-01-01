shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://materials/filter.gdshaderinc"
uniform sampler2D turf : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D surf : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bumps : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 reflection_clip=vec4(0.,-999.,0.,-999.);
uniform float night=0.;
uniform float damp=0.;
varying vec3 world;
varying vec3 wn;
varying flat int kind;
float hash2(vec2 q){
	vec3 v=fract(q.xyx*vec3(.1511,.1227,.1821));
	v+=dot(v,v.yzx+33.44);
	return fract((v.x+v.y)*v.z);
}
float layer(vec2 q){
	vec2 i=floor(q),f=fract(q);
	f=f*f*(3.-2.*f);
	return mix(mix(hash2(i),hash2(i+vec2(1.,.0)),f.x),mix(hash2(i+vec2(.0,1.)),hash2(i+1.),f.x),f.y);
}
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	kind=int(UV.x+.5);
}
void fragment(){
	if((CAMERA_VISIBLE_LAYERS & 262144u)!=0u && abs(CAMERA_POSITION_WORLD.y-reflection_clip.y)<.037 && distance(CAMERA_POSITION_WORLD.xz,reflection_clip.xz)<.141 && world.y<reflection_clip.w-.029)discard;
	vec2 p=world.xz;
	float d=length(VERTEX);
	float fade=smoothstep(580.,4130.,d);
	if (dot(NORMAL,VIEW)<0.)NORMAL=-NORMAL;
	vec3 base=vec3(.37,.38,.37);
	vec3 lamps=vec3(0.);
	float shine=.85;
	float metal=.0;
	if(kind==0){
		float large=layer(p*.0087);
		float grove=layer(p*.072+large*.281);
		float leaf=layer(p*.224+grove*.413);
		float strand=layer(p*.593+grove*2.41);
		float wild=clamp(1.79*(large-.29)+.54*grove,.0,1.);
		float plant=smoothstep(.338,.782,wild+.233*grove+.13*leaf);
		vec3 grass=texture(turf,p*.136).rgb;
		vec3 rock=texture(surf,p*.079).rgb;
		vec3 thin=mix(vec3(.152,.15,.091),vec3(.086,.151,.061),large);
		vec3 thick=mix(vec3(.021,.041,.026),vec3(.033,.089,.042),.65*grove+.35*leaf);
		vec3 meadow=mix(thin,thick,plant);
		meadow*=.504+.658*grove+.391*leaf+.197*strand;
		meadow*=mix(vec3(.74,.86,.84)+rock*1.27,vec3(.779,.843,.753)+grass*.97,.62);
		vec3 t=mix(vec3(.136,.163,.081),grass*vec3(.664,1.03,.534),.69)*(.896+.21*grass.g);
		base=mix(meadow,t,(1.-smoothstep(20.,280.,d))*.87);
		base=mix(base,vec3(.023,.069,.066)*(.56+.59*large+.38*grove),smoothstep(27.,139.,world.y)*.93);
		base=mix(vec3(.152,.138,.104)*(.61+grove+rock*.69),base,smoothstep(.36,.84,abs(wn.y)));
	}else if(kind==1){
		vec2 tex=p*.156;
		vec3 asphalt=texture(surf,tex).rgb;
		vec3 grain=texture(surf,p*.427).rgb;
		float det=layer(p*.104);
		base=mix(asphalt,grain,.238)*vec3(.68,.71,.756)*(.812+.29*det+.18*layer(p*.025));
		base=mix(base,vec3(.071,.078,.086),.17);
		base*=1.-.23*damp;
		vec2 chips=texture(bumps,tex).xy-.5;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(chips.x,.0,chips.y)*.32);
		shine=.829-.38*damp+.081*det;
		lamps+=night*base*.285;
	}else if(kind==2||kind==3||kind==19){
		base=(kind==2?vec3(.807,.829,.795):kind==3?vec3(.972,.557,.036):vec3(.643,.123,.056))*(.76+.29*layer(p*.867));
		lamps+=base*.22*night;
		shine=.606;
	}else if(kind==4 || kind==5 || kind==6 || kind==10 || kind==17 || kind==23){
		vec2 side=mix(p,vec2(dot(p,abs(wn.zx)),world.y),1.-abs(wn.y));
		vec3 stone=texture(surf,side*.185).rgb;
		base=(kind==23?vec3(.219,.189,.151):kind==10?vec3(.276,.264,.244):kind==6?vec3(.452,.474,.468):vec3(.391,.386,.361))*(.799+.19*layer(side*.857)+.71*stone.r);
		if(kind==10)lamps+=vec3(.041,.037,.028);
	}else if(kind==7||kind==8 ||kind==15){
		base=kind==15?vec3(.041,.061,.071):kind==7?vec3(.278,.341,.336):vec3(.368,.415,.435);
		metal=.56;shine=.52;
	}else if(kind==9||kind==24||kind==25){
		base=kind==9?vec3(1.,.94,.81):vec3(1.,.52,.053);
		lamps=base*(kind==9?.24+night*4.6:.042+night*1.79);
	}else if(kind==11||kind==12||kind==13){
		float side=dot(vec2(wn.z,-wn.x),p);
		vec2 cells=vec2(side*.358,world.y*(kind==13?.213:.301));
		vec2 footprint=fwidth(cells);
		float lift=band_aa(cells.x/14.,0.,1.1/14.,footprint.x/14.);
		float lit=.046+.32*lift+.251*mix(.16667,step(4.6,mod(floor(cells.y)+floor(cells.x/7.),6.)),key_aa(cells));
		float frame=band_aa(cells.x,.162,.672,footprint.x)*band_aa(cells.y,.25,.592,footprint.y)*(1.-step(.66,abs(wn.y)));
		float band=band_aa(cells.y,0.,.069,footprint.y);
		base=kind==11?vec3(.527,.489,.425):kind==12?vec3(.342,.315,.287):vec3(.246,.322,.372);
		base*=.782+.21*layer(p*.018)+band*.213;
		base=mix(base,vec3(.049,.09,.125)*(.82+lit*.32),frame);
		base=mix(base,vec3(.281,.304,.313),step(.64,abs(wn.y))*.79);
		lamps+=mix(vec3(.982,.658,.307),vec3(.694,.868,.931),lift)*night*frame*lit;
		shine=.82-frame*.45;
	}else if(kind==14){
		vec2 slab=p*vec2(1.31,2.62);
		base=vec3(.372,.351,.321)*(.728+.29*layer(p*.85)+.88*texture(surf,p*.229).r);
		base*=1.-.21*grid_aa(slab,vec2(.04))*(1.-smoothstep(8.,49.,d));
	}else if(kind==16){base=vec3(.38,.156,.088);
	}else if(kind==18){
		base=mix(vec3(.037,.099,.118),vec3(.132,.257,.292),layer(p*.06+sin(TIME*.36)*.53));
		shine=.17;
	}else if(kind==20||kind==22){
		base=kind==20?vec3(.009,.178,.129):vec3(.016,.116,.31);
	}else if(kind==21){base=vec3(.077,.144,.047)*(.75+.41*layer(p));}
	base=mix(base,vec3(.073,.107,.137),fade*.763);
	ALBEDO=base;
	ROUGHNESS=shine;
	METALLIC=metal;
	EMISSION=lamps+mix(vec3(.087,.125,.159),vec3(.002,.004,.009),night)*fade*.79;
}
