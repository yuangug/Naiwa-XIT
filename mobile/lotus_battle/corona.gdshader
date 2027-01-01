shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float seconds;
uniform float power;
uniform float charge;
uniform float fracture;
float h(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));}
float n(vec2 p){
 vec2 f=fract(p);vec2 i=floor(p);f=f*f*(3.-2.*f);
 return mix(mix(h(i),h(i+vec2(1.,0.)),f.x),mix(h(i+vec2(0.,1.)),h(i+1.),f.x),f.y);
}
float edge(float d,float w,float px){return 1.-smoothstep(w,w+px,abs(d));}
void fragment(){
 vec2 p=2.*UV-1.;
 float r=length(p);float a=atan(p.y,p.x+.00001);
 float px=max(fwidth(r),.001);
 float t=seconds;
 vec2 d=normalize(p+vec2(.000001));
 vec2 q=d*(9.5-4.86*r)+p*4.7;
 float f=n(q+vec2(t*.96,t*1.005));f=.647*f+.268*n(q*2.385+f+vec2(t,-2.311*t))+.085*n(q*5.13-vec2(2.2*t));
 float curl=sin(a*5.+t*2.21+f*6.+r*2.61)*.5+.5;
 float radi=.336+.29*f+.046*curl+.12*charge;
 float plume=smoothstep(.19,.33,r)*(1.-smoothstep(.324,radi,r));
 float core=edge(r-.328,.004,px)+.49*edge(r-.36-.018*curl,.018,px);
 float vort=pow(max(0.,.5+.5*sin(a*8.+t*.6+12.3*r+f*3.4)),6.);
 float c=edge(r-.613,.003,px)+.39*edge(r-.627,.0011,px);
 float g=.72*smoothstep(.46,.94,sin(120.*a+t*2.08))*edge(r-.581,.014,px);
 float line=c+g+.58*edge(r-.759-.037*sin(a*8.-t*.81),.002,px)*smoothstep(.4,.86,sin(a*8.+.5));
 float v=clamp(.785*plume+core+.304*vort,.0,1.);
 vec3 red=mix(vec3(1.081,.012,.002),vec3(4.35,.939,.073),v*v);
 vec3 color=mix(red,vec3(2.951,1.215,.288),clamp(line,.0,1.));
 color=mix(color,vec3(.297,1.862,2.47),fracture);
 ALBEDO=color*(1.+.321*charge);
 ALPHA=power*clamp(plume*(.727+.88*vort)+core+.64*line+vort*.109*(1.-smoothstep(.37,.827,r)),.0,1.);
}
