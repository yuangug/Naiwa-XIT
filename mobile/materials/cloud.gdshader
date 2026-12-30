shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
instance uniform vec4 shade : source_color = vec4(.84,.78,.7,1.);
instance uniform vec4 flow = vec4(0.,0.,0.,0.);
uniform sampler3D field : repeat_enable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying float world_size;
void vertex(){
	world_size=length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*world_size,INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz),INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float age=flow.x;
	float angle=flow.y+age*mix(-.62,.49,fract(flow.y*3.089));
	float c=cos(angle),s=sin(angle);
	vec3 q=vec3(mat2(vec2(c,s),vec2(-s,c))*p*.328+flow.y,fract(flow.y*.413)+age*.224);
	vec4 turb=texture(field,q);
	vec3 w=turb.gba-.5;
	float large=texture(field,q*1.34+w*.155).r;
	float detail=texture(field,q*3.58+w*.33).r;
	float density=large*.485+turb.r*.38+detail*.175;
	float r=length(p)+(density-.489)*.78;
	float alpha=(1.-smoothstep(.196,.981,r))*(1.-smoothstep(.086,1.,age))*(1.-smoothstep(.858,.989,length(p)));
	float heat=flow.z*pow(max(0.,1.-age*3.3),1.4);
	vec3 fire=mix(vec3(2.916,.215,.016),vec3(5.13,2.02,.38),1.-smoothstep(.098,.62,r));
	float depth=textureLod(depth_tex,SCREEN_UV,0.).r;
	vec4 v=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	float diff=VERTEX.z-v.z/max(.00001,v.w);
	float fade=smoothstep(.0,min(.72,world_size*.184),diff);
	fade*=smoothstep(.0,max(.611,world_size*.24),-VERTEX.z);
	ALBEDO=shade.rgb*clamp(.98+(density-.521)*.83-p.y*.211,.31,1.24)*flow.w;
	ALBEDO+=fire*heat;
	ALPHA=clamp(alpha*shade.a*1.37,0.,.958)*fade;
}
