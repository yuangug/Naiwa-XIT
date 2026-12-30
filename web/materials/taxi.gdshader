shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D surf : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float night=.0;
varying vec2 p;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz-vec2(55.,2720.);
}
float paint(float fw,float x,float l){
	return 1.-smoothstep(l-fw,l+fw,abs(x));
}
void fragment(){
	float fw=clamp(.5*max(fwidth(p.x),fwidth(p.y)),.02,.79);
	float u=abs(p.x);
	float d=min(abs(u-86.),min(abs(u-323.),abs(u-494.)));
	vec2 uv=p*vec2(.142,.178);
	vec3 coat=texture(surf,uv).rgb;
	vec3 base=coat*.622+vec3(.016,.021,.023);
	float pad=smoothstep(77.95,78.05,p.y);
	vec2 seam=abs(mod(p+3.,6.)-3.);
	base=mix(base,vec3(.226,.238,.237)+.344*coat-.059*paint(fw,min(seam.x,seam.y),.031),pad);
	float line=paint(fw,p.y-66.,.168);
	line+=paint(fw,d,.168)*step(p.y,66.);
	float join=abs(length(vec2(d-14.,p.y-52.))-14.);
	line+=paint(fw,join,.162)*step(d,14.)*step(52.,p.y)*step(p.y,66.);
	line+=paint(fw,abs(p.y-40.)-.391,.164)*step(d,11.);
	line+=paint(fw,abs(d-10.71)-.216,.081)*step(p.y,54.);
	line+=paint(fw,p.y-55.291,.153)*step(12.,d);
	line+=paint(fw,p.y-76.71,.153)*step(154.,u);
	float bay=abs(mod(p.x+18.,36.)-18.);
	line+=paint(fw,bay,.138)*step(66.,p.y)*step(p.y,93.)*step(u,147.);
	line+=paint(fw,p.y-93.,.147)*step(bay,4.)*step(u,147.);
	float white=paint(fw,18.-bay,.098)*step(81.,p.y)*step(p.y,101.)*step(u,144.);
	white+=paint(fw,p.y-101.,.124)*step(u,144.);
	base=mix(base,vec3(.953,.553,.075),min(1.,line));
	base=mix(base,vec3(.791,.761,.68),min(1.,white));
	ALBEDO=base;ROUGHNESS=.816;
	NORMAL_MAP=texture(normal_map,uv).rgb;NORMAL_MAP_DEPTH=.257;
	EMISSION=base*(.021+.191*night);
}
