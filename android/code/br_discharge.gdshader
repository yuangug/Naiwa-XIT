shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float elapsed = 0.0;
uniform float variant = 0.0;
uniform float amplitude = 1.0;

float hash2(vec2 x){
 return fract(sin(dot(x,vec2(127.1,311.7)))*43758.54);
}
float noise2(vec2 xy){
 vec2 k=floor(xy),f=fract(xy);
 f=f*f*(3.0-2.0*f);
 return mix(mix(hash2(k),hash2(k+vec2(1,0)),f.x),mix(hash2(k+vec2(0,1)),hash2(k+1.0),f.x),f.y);
}
void fragment(){
 vec2 pos=UV*2.0-1.0;
 float t=elapsed;
 float energy=1.0-smoothstep(.002,.065,t);
 vec2 p=pos / (amplitude*(.86+t*2.6));
 float r=length(p);
 float a=atan(p.y,p.x+.00001)+variant;
 float ridges=pow(max(0.0,sin(a*5.0+sin(a*3.0+variant)*1.54)),7.0);
 float n=noise2(p*9.7+variant+t*31.);
 float flame=1.0-smoothstep(.04,.23+.44*ridges+.20*n,r);
 float core=exp(-r*r*65.);
 float glow=exp(-r*r*6.)*.42;
 vec3 col=mix(vec3(1.,.143,.014),vec3(1.,.65,.18),flame);
 col=mix(col,vec3(1.,.97,.81),core);
 float burn=clamp((flame+glow)*energy,0.,1.);
 vec2 v=pos+vec2(.05*sin(t*14.+variant)*t,.11+t*1.28);
 float w=noise2(v*6.+variant+vec2(0.,t*4.))*.72+noise2(v*17.-t*3.)*.28;
 float smoke=(1.-smoothstep(.01,.23+.65*t,length(v)+.22*(.45-w)))*w;
 smoke*=smoothstep(.0,.043,t)*(1.-smoothstep(.07,.44,t))*.43;
 ALBEDO=mix(vec3(.32,.33,.35),col,clamp(burn*4.,0.,1.));
 EMISSION=col*burn*(1.45+core*2.6);
 ALPHA=clamp(smoke+burn,0.,1.);
}
