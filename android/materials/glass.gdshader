shader_type spatial;
render_mode cull_disabled,blend_mix,depth_draw_never,specular_schlick_ggx;
#include "res://materials/filter.gdshaderinc"
varying vec3 surface_xyz;
varying vec3 normal_ws;
uniform vec3 key_dir=vec3(.69,.61,.38);
uniform vec3 horizon_rgb:source_color=vec3(.77,.857,.965);
uniform vec3 overhead_rgb:source_color=vec3(.284,.544,.823);
uniform float overcast=0.;
uniform float night=0.;
uniform vec4 reflection_clip=vec4(0.,-999.,0.,-999.);
#include "res://materials/sky_reflect.gdshaderinc"
// Forward+ consumes scene-linear albedo. Compatibility converts material output
// from sRGB. Encode Blender swatches once. Scanned and mixed textures
// already contain a display-referred contribution under Compatibility.
vec3 display_rgb(vec3 value){
	vec3 x=max(value,vec3(0.));
	return mix(x*12.92,1.055*pow(x,vec3(.416666667))-.055,step(vec3(.0031308),x));
}
// Coordinate system, scale, axes and volume edges match precinct_light.gd.
uniform sampler2D campus_view : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 view_origin = vec4(0.0);
uniform vec4 view_extent = vec4(0.0);
vec3 local_ibl(vec3 at,vec3 ray,vec3 sky,float roughness) {
	if(view_origin.w < .001) return sky;
	vec3 offset=at-view_origin.xyz;
	vec3 east=vec3(.822144041,0.,-.569279523);
	vec3 north=vec3(-.569279523,0.,-.822144041);
	vec3 box_pos=vec3(dot(offset,east),offset.y-view_extent.w,dot(offset,north));
	vec3 edge=view_extent.xyz-abs(box_pos);
	float blend=view_origin.w*smoothstep(-.8,4.5,min(edge.x,min(edge.y,edge.z)));
	if(blend<.001) return sky;
	vec3 d=vec3(dot(ray,east),ray.y,dot(ray,north));
	vec3 faces=(view_extent.xyz-sign(d)*box_pos)/max(abs(d),vec3(.00002));
	float depth=max(.0,min(faces.x,min(faces.y,faces.z)));
	vec3 corrected=normalize(offset+depth*ray+vec3(.000001));
	vec2 texcoord=vec2(.5+atan(corrected.z,corrected.x)/TAU,clamp(.5-asin(clamp(corrected.y,-1.,1.))/PI,.007,.993));
	vec3 hit=textureLod(campus_view,texcoord,clamp(roughness*7.-.32,0.,5.)).rgb;
	return mix(sky,hit*1.38,clamp(blend*1.10,0.,.955));
}

#include "res://materials/windows.gdshaderinc"
#include "res://materials/nature.gdshaderinc"
void vertex(){
	nature_sample=CUSTOM0;
	surface_xyz=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_ws=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	if(abs(CAMERA_POSITION_WORLD.y-reflection_clip.y)<.024 && distance(CAMERA_POSITION_WORLD.xz,reflection_clip.xz)<.13 && surface_xyz.y<reflection_clip.w-.024)discard;
	if(dot(NORMAL,VIEW)<0.)NORMAL=-NORMAL;
	float nrough=.5;
	if(nature_kind()==12){
		vec4 gl=nature_relief(12,UV2);
		NORMAL=relief_normal(VERTEX,UV2,NORMAL,gl,.18);
		nrough=gl.b;
	}
	vec3 dir=normalize(surface_xyz-CAMERA_POSITION_WORLD);
	float facing=clamp(abs(dot(NORMAL,VIEW)),0.,1.);
	float fres=pow(1.-facing,3.37);
	bool indoor=UV.x>.5;
	vec3 ray=reflect(dir,normalize(normal_ws));
	float h=clamp(ray.y+.006*surface_xyz.y,.0,1.);
	vec3 sky=mix(horizon_rgb,overhead_rgb,sqrt(h));
	if(!indoor)sky=glazing_sky(ray,sky,.003*surface_xyz.y);
	if(!indoor)sky=local_ibl(surface_xyz,ray,sky,.084+overcast*.043);
	float sheen=.027+.092*smoothstep(-.104,.01,ray.y);
	float glint=pow(max(dot(ray,key_dir),0.),157.)*.072;
	vec3 transmittance=mix(vec3(.031,.079,.088),vec3(.096,.151,.168),overcast*.536+.218*h);
	vec3 tint=mix(COLOR.rgb*.265,transmittance,.758);
	ALBEDO=mix(tint,display_rgb(tint),.65);
	EMISSION=sky*(sheen+glint)*(indoor?.265:.632)*(1.-night*.863);
	EMISSION=mix(EMISSION,display_rgb(EMISSION),.67);
	if(!indoor && night>.001 && abs(normal_ws.y)<.51)EMISSION+=interior383(surface_xyz,normalize(normal_ws),dir,facing,night)*1.29;
	ROUGHNESS=specular_aa((indoor?.106:.083+overcast*.032)+(nrough-.5)*.067,NORMAL);
	METALLIC=indoor?.035:.193;
	SPECULAR=indoor?.588:.815;
	ALPHA=(indoor?.154:.366+.041*h-.11*night)+fres*(indoor?.23:.441);
}
