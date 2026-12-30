shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
instance uniform float break_y=-1.;
instance uniform vec4 sight=vec4(0.);
uniform vec3 key_dir=vec3(.69,.61,.38);
uniform float daylight=1.;
uniform sampler2D bark_relief: hint_normal, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local_p;
varying vec3 scene_point;
void vertex(){
	local_p=VERTEX;
	scene_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(UV.x>1.5){
		float breeze=.046*sin(TIME*1.137+scene_point.x*.692+scene_point.z*.244)+.024*sin(TIME*2.36+scene_point.x*.267);
		float load_factor=min(1.,length(local_p.xz)*.398);
		VERTEX.x+=load_factor*breeze;
		VERTEX.z+=load_factor*breeze*.715;
		VERTEX.y+=.029*UV.y*load_factor*sin(scene_point.z*2.06+TIME*3.15);
	}else if(COLOR.g>COLOR.r*1.06){
		float wind=sin(scene_point.z*.78+scene_point.x*.51+TIME*1.24);
		VERTEX.x+=.035*wind*smoothstep(3.,10.,VERTEX.y);
		VERTEX.z+=.021*cos(scene_point.y*.76+TIME*1.11);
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
	if(break_y>=0.){
		if(local_p.y<break_y)discard;
		vec3 ray=sight.xyz-CAMERA_POSITION_WORLD;
		float t=dot(scene_point-CAMERA_POSITION_WORLD,ray)/max(.004,dot(ray,ray));
		if(t>0. && t<.985 && distance(scene_point,CAMERA_POSITION_WORLD+ray*t)<(.29+t*sight.w)) discard;
	}
	vec3 b=COLOR.rgb;
	if(dot(NORMAL,VIEW)<0.)NORMAL=-NORMAL;
	if(UV.x>1.5){
		float edge=abs(UV.x-2.5)*2.;
		float rib=1.-smoothstep(.018,.073,edge);
		vec3 ray=mat3(VIEW_MATRIX)*key_dir;
		float through=pow(max(.0,dot(-VIEW,ray)),3.);
		b*=vec3(.648,.691,.557)*(.91+.09*UV.y+.23*rib);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(.0,.214,.0));
		BACKLIGHT=b*vec3(1.121,1.089,.623)*.63;
		EMISSION=b*vec3(1.14,1.016,.671)*mix(.031,.099+.31*through,daylight);
	}else if(b.g>b.r*1.06){
		float fill=texture(bark,local_p.xz*.592+local_p.y*.18).r;
		float dried=sin(6.31*local_p.y+length(local_p.xz)*2.38)*.073;
		b*=mix(vec3(.374,.352,.285),vec3(.793,.64,.483),smoothstep(3.,10.9,local_p.y))*(.823+.82*clamp(fill,.0,.414)+dried);
		BACKLIGHT=b*.337;
		float back=pow(max(0.,dot(mat3(VIEW_MATRIX)*key_dir,-VIEW)),2.);
		EMISSION=b*vec3(1.086,1.,.718)*mix(.026,.118+.271*back,daylight);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(0.,.2,0.));
	}else{
		vec2 u=(local_p.xy+local_p.zy)*vec2(.981,.173);
		vec3 texture_color=texture(bark,u).rgb;
		float ridge=fract(local_p.y*6.77+texture_color.g*.58);
		float light_band=smoothstep(.0,.036,ridge)*(1.-smoothstep(.109,.247,ridge));
		b=mix(b,texture_color,.509)*(.933-.289*light_band);
		vec3 up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
		vec2 grooves=texture(bark_relief,u).rg*2.-1.;
		NORMAL=normalize(NORMAL+.452*(cross(up,NORMAL)*grooves.x+up*grooves.y)+up*light_band*.224);
	}
	AO=COLOR.a;ALBEDO=b*mix(1.,COLOR.a,.36);ROUGHNESS=.895;
}
