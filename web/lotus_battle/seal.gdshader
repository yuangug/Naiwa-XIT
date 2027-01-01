shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
instance uniform vec4 timing; // opacity, progress, burst, time
uniform bool danger=false;
uniform bool aureole=false;
const float TAU_F=6.28318530718;
float line_aa(float x,float w,float pix){
	return 1.-smoothstep(max(.0,w-pix),w+pix,abs(x));
}
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float theta=atan(p.y,p.x+.00001);
	float t=timing.w;
	float fade=clamp(timing.x,0.,1.);
	float px=clamp(fwidth(r),.001,.1);
	float phase=clamp(timing.y,.0,1.);
	float flash=clamp(timing.z,.0,1.);
	if(danger){
		float wave=theta+.195*t;
		float angle=abs(sin(4.*wave));
		float medallion=line_aa(r-(.35+.281*pow(angle,.739)),.005,px);
		float lip=line_aa(r-.796,.016,px)+line_aa(r-.754,.0037,px);
		float countdown=line_aa(r-(.737-.635*phase),.019,px);
		float needle=smoothstep(.74,.86,r)*(1.-smoothstep(.923,.944,r))*(1.-smoothstep(.005,.08,abs(sin(4.*wave))+.41*(r-.91)));
		float dash=smoothstep(.14,.26,cos(wave*48.))*line_aa(r-.847,.01,px);
		float core=line_aa(r-.086,.0075,px);
		float fill=(1.-smoothstep(.72,.809,r))*(.27+phase*.25+.065*sin(16.*r-9.*t));
		float dark=line_aa(r-.796,.038,px);
		float emb=clamp(lip+needle+dash*.58+core+countdown+.41*medallion,0.,1.);
		vec3 red=mix(vec3(.206,.005,.003),vec3(.74,.038,.009),phase);
		vec3 hot=mix(vec3(2.,.557,.078),vec3(4.88,1.262,.24),phase);
		vec3 color=mix(red,vec3(.149,.007,.003),dark);
		color=mix(color,hot,emb);
		color+=flash*vec3(3.4,1.5,.18)*(1.-smoothstep(.1,.92,r));
		ALBEDO=color;
		ALPHA=fade*clamp(emb+fill+dark*.84,0.,1.);
	}else{
		float phi=theta+.24*t;
		float psi=theta-.137*t;
		float rad=.51+.231*pow(abs(sin(phi*6.)),.57);
		float petals=line_aa(r-rad,.0027,px);
		float inner=line_aa(r-(.37+.27*abs(sin(phi*6.))),.0023,px);
		float pulse=line_aa(r-fract(.414*t)*.91,.014,px)*smoothstep(.21,.48,r)*(1.-smoothstep(.76,.92,r));
		float bands=line_aa(r-.814,.003,px)+line_aa(r-.847,.0021,px);
		float lens=smoothstep(.63,.88,cos(psi*12.))*line_aa(r-.897,.0037,px);
		float dial=smoothstep(.1,.4,cos(psi*84.))*line_aa(r-.773,.0087,px);
		float seed=line_aa(r-.275,.006,px);
		float grad=.093*(1.-smoothstep(.12,.95,r));
		vec3 light=vec3(.196,1.538,1.866);
		vec3 amber=vec3(2.285,1.226,.324);
		float gold=clamp(lens+seed+bands*.716+dial*.6+inner*.581,0.,1.);
		float blue=clamp(pulse*.57+petals*.68+grad,0.,1.);
		if(aureole){blue=petals*.277;gold=(bands*.85+lens*.86+dial*.46)*.772;}
		ALBEDO=mix(light,amber,gold/max(gold+blue,.012))*(.98+flash*2.);
		ALPHA=fade*clamp(gold+blue,.0,1.);
	}
}
