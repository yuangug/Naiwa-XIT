shader_type spatial;
render_mode blend_mix, unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler3D flow : repeat_enable, filter_linear;
instance uniform vec4 front=vec4(0.,.8,.5,0.);
varying vec3 center;
varying float extent;
void vertex(){
	center=MODEL_MATRIX[3].xyz;
	extent=.5*length(MODEL_MATRIX[0].xyz);
}
void fragment(){
	// Limit the refracted area to the part of the wave in front of opaque geometry.
	vec3 ray=-normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ro=(CAMERA_POSITION_WORLD-center)/extent;
	float axial=dot(ro,ray);
	float r=sqrt(max(.0,dot(ro,ro)-axial*axial));
	if(axial>-.001 || r>=1.)discard;
	vec3 middle=ro-ray*axial;
	float near_t=-axial-sqrt(1.-r*r);
	float depth=textureLod(depth_tex,SCREEN_UV,0.).r;
	vec4 unprojected=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	float wall=length(unprojected.xyz)/max(.00001,unprojected.w)/extent;
	if(wall<=near_t)discard;
	float time=front.x;
	float echo=front.w;
	vec3 curl=textureLod(flow,middle*.49+vec3(front.z,time*.468,front.z*.44),.0).yzw-.5;
	float envelope=1.-smoothstep(.18,1.,time);
	float rim=smoothstep(.531,.901,r)*(1.-smoothstep(.881,1.,r));
	float pulse=mix(.0,rim,echo);
	vec2 radial=(mat3(VIEW_MATRIX)*middle).xy;
	vec2 warp=radial*rim*(1.-2.2*smoothstep(.862,.985,r)) + curl.xy*.53*(1.-r);
	vec2 offset=warp*front.y*envelope*(VIEWPORT_SIZE.y/VIEWPORT_SIZE)*min(.008,.025/max(2.,-axial));
	vec3 base=textureLod(scene,clamp(SCREEN_UV-offset,vec2(.001),vec2(.999)),.0).rgb;
	float mask=smoothstep(.0,.19,wall-near_t)*smoothstep(1.01,1.6,-axial)*(1.-smoothstep(.969,1.,r));
	ALBEDO=base + pulse*vec3(.172,.791,.893)*(.537+.463*curl.z);
	ALPHA=mask*envelope*(.246+.535*rim);
}
