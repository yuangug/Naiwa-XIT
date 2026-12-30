shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D surf : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float night=0.;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
float rect(float fw,vec2 x,vec2 r){
	vec2 d=abs(x)-r;
	return 1.-smoothstep(-fw,fw,max(d.x,d.y));
}
float digit(float fw,vec2 x,int code){
	float a=rect(fw,x-vec2(0.,5.5),vec2(2.6,.54));
	if(code!=7)a+=rect(fw,x-vec2(0.,-5.5),vec2(2.6,.54));
	if(code==2||code==9)a+=rect(fw,x,vec2(2.6,.54));
	if(code==7)return a+rect(fw,vec2(x.x-.365*x.y,x.y),vec2(.58,5.26));
	a+=rect(fw,x-vec2(2.08,2.73),vec2(.52,2.71));
	if(code!=2)a+=rect(fw,x-vec2(-2.08,2.73),vec2(.52,2.71));
	if(code!=9)a+=rect(fw,x-vec2(-2.08,-2.73),vec2(.52,2.71));
	if(code!=2)a+=rect(fw,x-vec2(2.08,-2.73),vec2(.52,2.71));
	return a;
}
void fragment(){
	vec2 a=abs(p);
	float d=560.-a.x;
	float fw=max(.031,.63*max(fwidth(p.x),fwidth(p.y)));
	vec2 uv=p*vec2(.103,.184);
	vec3 coat=texture(surf,uv).rgb;
	coat*=.815+.272*texture(surf,p*.009).g;
	coat*=mix(1.,.653,smoothstep(21.89,22.36,a.y));
	float stripe=rect(fw,vec2(abs(a.y-21.51),a.x),vec2(.29,552.));
	stripe+=rect(fw,vec2(mod(p.x+15.,30.)-15.,a.y),vec2(9.,.337))*(1.-smoothstep(464.,467.,a.x));
	stripe+=rect(fw,vec2(d-6.,p.y),vec2(.42,21.7));
	stripe+=rect(fw,vec2(d-21.,mod(a.y,3.1)-1.55),vec2(11.3,.907))*smoothstep(2.72,3.27,a.y)*(1.-smoothstep(18.45,18.85,a.y));
	float dir=sign(-p.x);
	vec2 uv2=vec2(dir*p.y,d-55.);
	if(abs(d-55.)<7.75){
		stripe+=digit(fw,uv2+vec2(3.606,0.),dir>0.?0:2);
		stripe+=digit(fw,uv2-vec2(3.606,0.),dir>0.?9:7);
	}
	stripe+=rect(fw,vec2(d-148.,a.y-9.5),vec2(16.,2.56));
	stripe+=rect(fw,vec2(d-94.,a.y-8.41),vec2(6.9,.791));
	stripe+=rect(fw,vec2(d-94.,a.y-11.45),vec2(6.9,.791));
	stripe+=rect(fw,vec2(d-94.,a.y-14.49),vec2(6.9,.791));
	stripe+=rect(fw,vec2(d-237.,a.y-9.404),vec2(7.,.85));
	stripe+=rect(fw,vec2(d-237.,a.y-12.44),vec2(7.,.85));
	stripe+=rect(fw,vec2(d-337.,a.y-10.),vec2(7.,.91));
	float exit_d=min(abs(a.x-86.),min(abs(a.x-323.),abs(a.x-494.)));
	float apron=step(.01,p.y)*(1.-smoothstep(11.9,12.1,exit_d));
	float yellow=rect(fw,vec2(a.x,a.y-24.41),vec2(559.,.122))*(1.-apron);
	stripe*=1.-apron*step(19.,p.y);
	float join_r=abs(length(vec2(exit_d-17.,p.y-17.))-17.);
	yellow+=rect(fw,vec2(join_r,0.),vec2(.161,1.))*step(p.y,17.)*step(2.,p.y)*step(exit_d,17.);
	yellow+=rect(fw,vec2(exit_d,0.),vec2(.161,1.))*step(17.,p.y);
	vec3 base=mix(coat*.718,vec3(.676,.704,.685)*(.83+.864*coat.g),min(1.,stripe));
	base=mix(base,vec3(.838,.444,.062),yellow);
	float skid=smoothstep(.0,64.,d)*(1.-smoothstep(162.,370.,d))*(1.-smoothstep(.06,1.71,abs(a.y-2.11)));
	base*=1.-skid*(.194+.165*texture(surf,vec2(p.x*.013,p.y*1.27)).g);
	ALBEDO=base;
	ROUGHNESS=.798;
	NORMAL_MAP=texture(normal_map,uv).rgb;
	NORMAL_MAP_DEPTH=.257;
	EMISSION=base*(.026+.156*night);
}
