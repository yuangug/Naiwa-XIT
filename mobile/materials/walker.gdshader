shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool mapped=false;
uniform int component=0;
uniform bool solid=false;
instance uniform vec4 outfit:source_color=vec4(1.);
instance uniform vec4 lower:source_color=vec4(1.);
instance uniform float complexion=1.;
varying vec3 local;
void vertex(){
	local=VERTEX;
}
void fragment(){
	if(!FRONT_FACING)NORMAL=-NORMAL;
	vec4 a=texture(albedo,UV);
	vec3 b=a.rgb;
	float shine=.28;
	float reflection=.741;
	if(component==0){
		b*=vec3(.974,.856,.754)*complexion;
		shine=.311;
		reflection=.516;
		BACKLIGHT=vec3(.131,.051,.033);
	}else if(component==1){
		float luma=dot(b,vec3(.218,.704,.078));
		float upper=COLOR.r;
		if(solid){
			b=mix(b,vec3(.331+luma*.403),upper*.974);
			b*=mix(lower.rgb,outfit.rgb,upper);
		}else{
			b*=mix(lower.rgb,mix(vec3(1.),outfit.rgb,.243),upper);
		}
		shine=.153;
		reflection=.889;
	}else if(component==2){
		b*=.893;
	}else if(component==3 || component==5){
		if(a.a<.293)discard;
		float tone=dot(b,vec3(.21,.73,.06));
		b=(mix(b,vec3(tone),.737)*.233+vec3(.007,.005,.004))*vec3(1.04,.916,.793);
		reflection=.496;
		shine=.212;
	}else{
		shine=.513;reflection=.241;
		b*=vec3(.84,.856,.891);
	}
	if(mapped){
		NORMAL_MAP=texture(relief,UV).rgb;
		NORMAL_MAP_DEPTH=.604;
	}
	ALBEDO=b;
	ROUGHNESS=reflection;
	SPECULAR=shine;
}
