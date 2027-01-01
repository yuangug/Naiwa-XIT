shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float theta;
uniform float power;
uniform float wave;
uniform float age;
uniform float inferno=0.;
uniform bool halo=false;
float stroke(float d,float pix,float w){
	return 1.-smoothstep(max(.0,w-pix),w+pix,abs(d));
}
void fragment(){
	vec2 pos=2.*UV-1.;
	float r=length(pos);
	float p=clamp(fwidth(r),.001,.044);
	float a=atan(pos.y,pos.x+.000001);
	float ang=theta-.185*pow(r,2.)*wave;
	vec2 v=vec2(cos(ang)*pos.x-sin(ang)*pos.y,sin(ang)*pos.x+cos(ang)*pos.y);
	float radius=.657;
	float top=length(v-vec2(0.,radius*.5));
	float bottom=length(v+vec2(0.,radius*.5));
	float fish=smoothstep(-p,p,v.x);
	fish=mix(fish,1.,1.-smoothstep(-p,p,top-radius*.5));
	fish=mix(fish,0.,1.-smoothstep(-p,p,bottom-radius*.5));
	float dark=1.-smoothstep(-p,p,top-.079);
	float bright=1.-smoothstep(-p,p,bottom-.079);
	fish=mix(mix(fish,0.,dark),1.,bright);
	float cloud=.5+.25*sin(v.y*16.+age*1.21+sin(v.x*12.))+.14*sin(v.x*25.-age*1.82+sin(v.y*9.));
	vec3 amber=vec3(2.16,1.217,.37);
	vec3 jade=vec3(.115,1.34,1.65);
	amber=mix(amber,vec3(4.151,1.087,.027),inferno);
	jade=mix(jade,vec3(2.413,.066,.012),inferno);
	vec3 pearl=mix(vec3(1.307,1.358,1.20),vec3(1.394,.247,.043),inferno);
	vec3 black=vec3(.007,.02,.046);
	vec3 color=mix(black*(1.+cloud*.89),pearl*(.85+cloud*.21),fish);
	float alpha=(1.-smoothstep(-p,p,r-radius))*.908;
	float edge=stroke(top-.079,p,.007)+stroke(bottom-.079,p,.007);
	float rings=stroke(r-radius,p,.008)+stroke(r-.694,p,.005)+stroke(r-.777,p,.0037);
	float brush=stroke(r-.879+sin((a+theta)*2.)*.052,p,.009+.038*pow(max(.0,sin((a+theta)*2.+.31)),1.27));
	float marks=stroke(r-.736,p,.017)*smoothstep(.14,.75,cos(88.*a+theta*12.));
	float accent=stroke(r-.798,p,.006)*smoothstep(.412,1.,cos(8.*a+theta*2.));
	float seam=stroke((v.y>0.?top:bottom)-radius*.5,p,.003)*step(.0,-v.x*v.y);
	float emblem=clamp(brush+edge+rings+.61*marks+accent+seam,0.,1.);
	color=mix(color,mix(jade,amber,.5+.5*cos(a-theta*2.)),emblem)+bright*amber*.34;
	ALBEDO=color*(1.+wave*.31);
	ALPHA=power*max(emblem,alpha*(halo?.34:1.));
}
