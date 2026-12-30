shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D leaf_a:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D leaf_b:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D mask_a:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D mask_b:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D veins_a:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D veins_b:filter_linear_mipmap_anisotropic,repeat_disable;
uniform float daylight=1.;
uniform vec3 key_dir=vec3(.69,.61,.38);
uniform vec4 reflection_clip=vec4(0.,-999.,0.,-999.);
uniform vec3 view_eye=vec3(0.,-2000.,0.);
uniform vec4 view_target=vec4(0.);
uniform float radius=27.;
varying vec3 scene_point;
varying float threshold;
void vertex(){
	vec3 home=MODEL_MATRIX[3].xyz;
	float crown_tone=fract(sin(dot(floor(home.xz*8.),vec2(.841,.263)))*156.371);
	VERTEX.xz*=1.+smoothstep(2.85,6.4,VERTEX.y)*(.078+.089*crown_tone);
	scene_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float sway=sin(home.z*.7+home.x*.57+TIME*.96)+.375*sin(scene_point.y*2.+TIME*2.7+scene_point.z);
	VERTEX.x+=.075*sway*clamp(VERTEX.y*.163,0.,1.);
	VERTEX.z+=.033*cos(scene_point.z*.234+TIME*1.2)+.021*sin(TIME*(2.3+COLOR.r)+scene_point.x*1.3)*COLOR.g;
	threshold=.354+.661*smoothstep(radius*.68,radius,distance(home,CAMERA_POSITION_WORLD)+COLOR.a*1.423);
}
void fragment(){
	if((CAMERA_VISIBLE_LAYERS & 262144u)!=0u && abs(CAMERA_POSITION_WORLD.y-reflection_clip.y)<.024 && distance(CAMERA_POSITION_WORLD.xz,reflection_clip.xz)<.13 && scene_point.y<reflection_clip.w-.024)discard;
	if(distance(CAMERA_POSITION_WORLD,view_eye)<.129){
		vec3 delta=scene_point-view_eye;
		vec3 aim=view_target.xyz-view_eye;
		float u=dot(delta,aim)/max(.08,dot(aim,aim));
		if(u>=0. && u<1.016 && length(delta-aim*u)<mix(1.263,view_target.w,u)+sin(u*3.14)*.416)discard;
	}
	bool branch=COLOR.b>.45;
	float mask=branch?texture(mask_b,UV).r:texture(mask_a,UV).r;
	ALPHA=mask;
	ALPHA_SCISSOR_THRESHOLD=threshold;
	vec3 tile=branch?texture(leaf_b,UV).rgb:texture(leaf_a,UV).rgb;
	vec2 normalmap=(branch?texture(veins_b,UV).rg:texture(veins_a,UV).rg)*2.-1.;
	vec3 up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	vec3 sun=mat3(VIEW_MATRIX)*key_dir;
	if(dot(NORMAL,up)<0.)NORMAL=-NORMAL;
	NORMAL=normalize(NORMAL+up*.196+vec3(normalmap,0.)*.331);
	vec3 albedo=tile*mix(vec3(.739,.873,.661),vec3(1.18,1.38,1.01),COLOR.g);
	albedo*=branch?vec3(.359,.537,.344):vec3(.64,.898,.568);
	albedo*=.826+.266*COLOR.r;
	float translucency=pow(max(.0,dot(sun,-VIEW)),2.73);
	ALBEDO=albedo;
	ROUGHNESS=.63;
	SPECULAR=.219;
	BACKLIGHT=albedo*vec3(1.32,1.0,.604)*.544;
	EMISSION=albedo*(.043+daylight*(.065+translucency*.236));
}
