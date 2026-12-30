shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D landcover : filter_linear_mipmap,repeat_disable;
uniform sampler2D turf : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D surf : source_color,filter_linear_mipmap,repeat_enable;
uniform vec4 reflection_clip=vec4(0.,-999.,0.,-999.);
uniform float night=.0;
instance uniform float urban=.0;
varying vec3 point;
varying vec3 wn;
float lattice(vec2 q){
	vec3 v=fract(q.xyx*vec3(.1531,.1227,.1821));
	v+=dot(v,v.yzx+33.44);
	return fract((v.x+v.y)*v.z);
}
float layer(vec2 q){
	vec2 i=floor(q),f=fract(q);
	f=f*f*(3.-2.*f);
	return mix(mix(lattice(i),lattice(i+vec2(1.,.0)),f.x),mix(lattice(i+vec2(.0,1.)),lattice(i+1.),f.x),f.y);
}
void vertex(){
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	if((CAMERA_VISIBLE_LAYERS & 262144u)!=0u && abs(CAMERA_POSITION_WORLD.y-reflection_clip.y)<.037 && distance(CAMERA_POSITION_WORLD.xz,reflection_clip.xz)<.141 && point.y<reflection_clip.w-.029)discard;
	vec2 p=point.xz;
	float d=length(VERTEX);
	float fade=smoothstep(440.,3860.,d);
	if (dot(NORMAL,VIEW)<0.)NORMAL=-NORMAL;
	vec3 base;
	vec3 lamps=vec3(.0);
	if(urban>.5){
		vec2 cell=UV*vec2(.246,.319);
		vec2 f=abs(fract(cell)-.5);
		float window=(1.-smoothstep(.267,.329,f.x))*(1.-smoothstep(.149,.27,f.y))*(1.-smoothstep(.61,.9,wn.y));
		base=mix(vec3(.276,.279,.254),vec3(.118,.146,.17),layer(floor(vec2(point.y*.032+p.x*.007,p.y*.021))));
		base=mix(base,vec3(.051,.087,.114),window*.854);
		lamps+=window*vec3(.494,.311,.147)*night*smoothstep(.47,.74,lattice(floor(cell)+floor(p*.023)));
	}else{
		vec2 crd=p/2048.+.5;
		vec4 area=texture(landcover,crd);
		float border=smoothstep(.39,.5,max(abs(crd.x-.5),abs(crd.y-.5)));
		float large=layer(p*.0087);
		float grove=layer(p*.096+large*.281);
		float leaf=layer(p*.294+grove*.413);
		float strand=layer(p*.493+grove*2.41);
		float road=smoothstep(.19,.296,area.r)*(1.-border);
		float wild=clamp(1.72*(large-.29)+.54*grove,.0,1.);
		float patch=mix(area.g+.78*(area.b-.5),wild,border);
		float plant=smoothstep(.338,.782,patch+.233*grove+.13*leaf);
		vec3 grass=texture(turf,p*.136).rgb;
		vec3 rock=texture(surf,p*.079).rgb;
		float near_ground=1.-smoothstep(.0,14.,max(.0,UV.x));
		vec3 thin=mix(vec3(.146,.152,.094),vec3(.083,.142,.049),large);
		vec3 thick=mix(vec3(.018,.036,.028),vec3(.026,.076,.038),.65*grove+.35*leaf);
		vec3 meadow=mix(thin,thick,plant);
		meadow*=.474+.628*grove+.321*leaf+.217*strand;
		meadow*=mix(vec3(.74,.86,.84)+rock*1.27,vec3(.779,.843,.753)+grass*.97,.72);
		vec3 t=mix(vec3(.156,.208,.077),grass*vec3(.613,1.038,.439),.704)*(.965+.22*grass.g);
		base=mix(meadow,t,near_ground*.894);
		float paint=smoothstep(.664,.774,area.r);
		vec3 asphalt=mix(vec3(.127,.126,.113),vec3(.051,.061,.072),smoothstep(.274,.516,area.r));
		asphalt*=.744+.363*leaf+rock.x*1.27;
		base=mix(base,mix(asphalt,vec3(.459,.427,.382),paint),road);
		lamps+=area.a*night*vec3(4.5,2.63,.981)*(1.-border);
		lamps+=night*road*vec3(.077,.039,.016)*layer(p*.038)*.71;
		float hills=smoothstep(27.,139.,point.y);
		base=mix(base,vec3(.023,.069,.066)*(.56+.59*large+.38*grove),hills*.93);
	}
	base=mix(base,vec3(.073,.107,.137),fade*.763);
	vec3 tint=mix(vec3(.087,.125,.159),vec3(.002,.004,.009),night);
	ALBEDO=base;ROUGHNESS=.91;
	EMISSION=lamps+tint*fade*.79;
}
