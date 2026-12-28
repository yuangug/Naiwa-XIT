shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_disabled;
uniform sampler2D ground_cover:filter_linear,repeat_disable;
uniform sampler2D grass:source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D cut:filter_linear,repeat_disable;
uniform bool disturbed=false;
uniform float pitch=.143;
uniform float extent=14.99;
varying vec3 tint;
varying float thickness;
vec3 lawn_rand(vec2 q) {
	vec3 p=fract(q.xyx*vec3(.09731,.10311,.11753));
	p+=dot(p,p.yzx+33.3);
	return fract((p.xxy+p.yzz)*p.zyx);
}
void vertex(){
	vec2 key=round(MODEL_MATRIX[3].xz/pitch);
	vec3 rnd=lawn_rand(key);
	vec2 shift=(rnd.xy-.5)*pitch*.976;
	vec2 base=key*pitch+shift;
	vec4 sample_point=textureLod(ground_cover,(base+vec2(640.,416.))*5./vec2(7168.,3712.),0.);
	float height=dot(sample_point.rg,vec2(65.28,.255))-27.;
	float dist=length(CAMERA_POSITION_WORLD-vec3(base.x,height,base.y));
	float show=sample_point.a*smoothstep(.497,.919,sample_point.a)*(1.-smoothstep(extent*.64,extent,dist));
	if(disturbed)show*=1.-smoothstep(.026,.235,textureLod(cut,(base+vec2(704.,448.))/vec2(1536.,864.),0.).r);
	if(show<.014){
		VERTEX=vec3(0.,-32.,0.);
		tint=vec3(0.);
		thickness=.0;
	}else{
		float patch=textureLod(grass,base*.169,1.41).g;
		float wind=sin(TIME*1.53+base.x*1.2+base.y*.73)+.37*sin(TIME*2.37+base.y*2.7);
		float phase=6.283185*rnd.z;
		float c=cos(phase),s=sin(phase);
		float a=COLOR.b;
		VERTEX.xz=mat2(vec2(c,-s),vec2(s,c))*VERTEX.xz+shift;
		VERTEX.xz+=vec2(.011,.003)*wind*a*a;
		float lift=(.51+.687*rnd.y+.276*patch);
		VERTEX.y=height+VERTEX.y*lift*show;
		vec3 young=vec3(.111,.19,.053);
		vec3 sunburn=vec3(.216,.19,.067);
		vec3 wet=vec3(.049,.101,.034);
		vec3 tone=mix(wet,young,smoothstep(.124,.891,patch*1.25+.514*rnd.y+.163*COLOR.r));
		tone=mix(tone,sunburn,smoothstep(.911,1.,.767*rnd.x+.249*COLOR.r));
		tint=tone*(.544+.576*a)*mix(.73,1.141,rnd.z)*mix(sample_point.b,1.,disturbed?.8:.0);
		thickness=a;
	}
	NORMAL=vec3(rnd.x*.57-.285,1.,rnd.y*.57-.285);
}
void fragment(){
	vec3 sky=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	if(dot(NORMAL,sky)<.0)NORMAL=-NORMAL;
	ALBEDO=tint*1.067;
	AO=.57+.43*thickness;
	BACKLIGHT=tint*thickness*.35;
	ROUGHNESS=.907;
}
