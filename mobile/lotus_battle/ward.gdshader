shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float clock;
uniform float raised;
uniform float inferno=0.;
uniform float surge;
uniform float impact_age=8.;
uniform vec2 impact_at=vec2(0.,1.);
uniform vec2 eye=vec2(0.,1.);
varying vec3 here;
void vertex(){
	VERTEX.y+=.5;
	here=VERTEX;
}
float trace(float d,float px,float w){
	return 1.-smoothstep(max(.0,w-px),w+px,abs(d));
}
void fragment(){
	vec2 dir=normalize(here.xz);
	float y=clamp(here.y,.0,1.);
	float t=clock;
	float phi=atan(dir.x,dir.y+.00001);
	float front=1.-smoothstep(.56,.87,dot(dir,eye));
	float dist=length(vec2(length(dir-impact_at)*16.,(y-.107)*9.));
	float push=exp(-3.8*impact_age);
	float hurt=trace(dist-impact_age*7.5,.1,.165)*push+exp(-dist*.75)*push*2.;
	float wind=.143+.022*sin(phi*5.-t*1.79)+.019*sin(11.*phi-1.43*t);
	float ledge=raised*(.963+.029*sin(phi*6.+t*2.34));
	float v=y/(ledge+.001);
	float p=clamp(fwidth(y),.0008,.06);
	float h=phi*12.;
	float grid=abs(fract(h/6.283185+.5)-.5);
	float waves=trace(y-wind,p,.004)+trace(y-wind-.012,p,.0016);
	float foot=trace(y-.041,p,.0045)+trace(y-.029,p,.0024);
	float head=trace(y-ledge+.083,p,.0018)+trace(y-ledge+.06,p,.0055)*1.42;
	float ray=pow(max(0.,cos(h*2.)),370.)*.46+pow(max(0.,cos(h*6.)),124.)*.13;
	float light=pow(max(0.,sin(phi*31.+sin(t*1.38+phi*7.)*.8)),6.)*.16;
	float shimmer=.56+.27*sin(phi*64.+y*3.+t*2.9)+.14*sin(phi*91.-y*13.-t*2.2);
	float climb=exp(-20.*abs(fract(t*.216+phi*4./6.283185)-v))*.054;
	float lattice=ray*shimmer+light*shimmer+climb;
	// Eight seals around the lotus. Broken and unbroken strokes.
	float glyphangle=4.*phi;
	float cell=floor(glyphangle/3.14159265+.5);
	float x=abs(fract(glyphangle/3.14159265+.5)-.5);
	float line=(y-.314)*33.;
	float index=clamp(floor(line+.5),.0,2.);
	float gap=step(.5,mod(floor((cell+4.)/exp2(index)),2.));
	float signet=(1.-smoothstep(.055,.058,x))*trace(line-index,p*33.,.218)*smoothstep(gap*.012-.002,gap*.012,x+.002);
	float frame=trace(abs(x)*11.55+abs(y-.345)*9.4-1.21,p*7.8,.018);
	vec3 cold=vec3(.081,.901,1.93);
	vec3 warm=vec3(3.31,1.62,.424);
	float gold=clamp(.5*waves+.43*head+signet+frame*.61+hurt,.0,1.);
	cold=mix(cold,vec3(2.11,.071,.022),inferno);
	warm=mix(warm,vec3(3.65,.84,.148),inferno);
	vec3 tint=mix(cold,warm,gold);
	float ink=.081+.073*shimmer+.058*surge;
	float strands=.84*waves+foot+head+signet+frame*.56;
	float fade=smoothstep(.0,.103,raised)*(1.-smoothstep(.972,1.,v));
	float brightness=(lattice+ink)*(1.-.843*min(v,1.))+.52*strands;
	ALBEDO=mix(vec3(.019,.132,.204),tint,clamp(brightness*1.52+hurt,.0,1.))+surge*.35*tint;
	ALPHA=fade*clamp(front*(brightness+.041+surge*.237)+hurt*.81,.0,1.);
}
