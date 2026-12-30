shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
varying vec3 param;
varying vec3 norm;
void vertex(){
	param=VERTEX;
	norm=NORMAL;
}
void fragment(){
	vec3 axis=abs(norm);
	vec2 p=axis.x>axis.z && axis.x>axis.y?param.zy:(axis.y>axis.z?param.zx:param.xy);
	float f=UV.x;
	vec2 grain=p*2800.;
	float noise=fract(52.9822*fract(dot(floor(grain),vec2(.06711056,.00583715))));
	float soft=sin(262.*p.x+sin(194.*p.y)*2.9)*.5+sin(107.*p.y-31.*p.x)*.5;
	float d=min(1.,1./max(.01,length(fwidth(grain))*.94));
	float threads=sin(grain.x*1.92+grain.y*1.62)*sin(grain.y*1.47-grain.x*2.5);
	float detail=(noise-.5)*.22+threads*.112;
	float edge=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	vec3 albedo=pow(COLOR.rgb,vec3(2.15));
	ALBEDO=albedo*(1.+detail*d+soft*.088);
	ROUGHNESS=.751+(noise-.5)*.073;
	METALLIC=.01;
	if(f<.5){
		ROUGHNESS=.538+.08*noise;
		SPECULAR=.37;
		EMISSION=albedo*edge*.31;
	}else if(f>1.5){
		ROUGHNESS=.452;
		METALLIC=.31;
	}
	NORMAL=normalize(NORMAL+vec3(threads*.038,(noise-.5)*.086,detail*.16)*d);
}
