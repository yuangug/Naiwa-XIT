// Blender material UVs are carried independently from the gameplay surface ID and baked light.
// The DXT array mixes display colour with data, so only the even layers need linearisation.
uniform sampler2DArray nature_pack:filter_linear_mipmap_anisotropic,repeat_enable;
varying flat vec4 nature_sample;
int nature_kind(){
	int k=int(nature_sample.r*255.+.5);
	return k>20?0:k;
}
vec3 nature_tint(){
	return nature_sample.gba*nature_sample.gba*3.;
}
vec4 nature_color(int k,vec2 coord){
	vec4 al=texture(nature_pack,vec3(coord,float(2*k-2)));
	vec3 decoded=al.rgb*(al.rgb*(al.rgb*.305306+.682171)+.012523);
	return vec4(decoded*nature_tint(),al.a);
}
vec4 nature_relief(int k,vec2 coord){
	return texture(nature_pack,vec3(coord,float(2*k-1)));
}
vec3 relief_normal(vec3 eye_pos,vec2 su,vec3 surf_n,vec4 maps,float power){
	vec3 dp1=dFdx(eye_pos),dp2=dFdy(eye_pos);
	vec2 du1=dFdx(su),du2=dFdy(su);
	vec3 dp2p=cross(dp2,surf_n);
	vec3 dp1p=cross(surf_n,dp1);
	vec3 axis_u=dp2p*du1.x+dp1p*du2.x;
	vec3 axis_v=dp2p*du1.y+dp1p*du2.y;
	float mag=inversesqrt(max(1.e-16,max(dot(axis_u,axis_u),dot(axis_v,axis_v))));
	vec2 slopes=(maps.ag*2.-1.)*power;
	return normalize(surf_n+(axis_u*slopes.x-axis_v*slopes.y)*mag);
}
