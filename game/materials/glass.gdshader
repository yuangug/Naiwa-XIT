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
#include "res://materials/windows.gdshaderinc"
#include "res://materials/nature.gdshaderinc"
void vertex(){
	nature_sample=CUSTOM0;
	surface_xyz=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_ws=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	if((CAMERA_VISIBLE_LAYERS & 262144u)!=0u && abs(CAMERA_POSITION_WORLD.y-reflection_clip.y)<.024 && distance(CAMERA_POSITION_WORLD.xz,reflection_clip.xz)<.13 && surface_xyz.y<reflection_clip.w-.024)discard;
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
	float sheen=.027+.092*smoothstep(-.104,.01,ray.y);
	float glint=pow(max(dot(ray,key_dir),0.),157.)*.072;
	vec3 transmittance=mix(vec3(.031,.079,.088),vec3(.096,.151,.168),overcast*.536+.218*h);
	vec3 tint=mix(COLOR.rgb*.265,transmittance,.758);
	ALBEDO=tint;
	EMISSION=sky*(sheen+glint)*(indoor?.265:.51)*(1.-night*.863);
	if(!indoor && night>.001 && abs(normal_ws.y)<.51)EMISSION+=interior383(surface_xyz,normalize(normal_ws),dir,facing,night)*1.29;
	ROUGHNESS=specular_aa((indoor?.106:.083+overcast*.032)+(nrough-.5)*.067,NORMAL);
	METALLIC=indoor?.035:.193;
	SPECULAR=indoor?.588:.815;
	ALPHA=(indoor?.154:.366+.041*h-.11*night)+fres*(indoor?.23:.441);
}
