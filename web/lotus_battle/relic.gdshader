shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never,fog_disabled,shadows_disabled;
uniform int glyph=0;
uniform vec4 source; // encounter clock, alpha, charge, impulse
float line(float r,float w,float px){return 1.-smoothstep(w,w+px,abs(r));}
float hash(vec2 x){return fract(sin(dot(x,vec2(114.7,342.21)))*4657.813);}
float noise(vec2 p){
 vec2 q=floor(p),k=fract(p); k=k*k*(3.-2.*k);
 return mix(mix(hash(q),hash(q+vec2(1,0)),k.x),mix(hash(q+vec2(0,1)),hash(q+vec2(1)),k.x),k.y);
}
mat2 spin(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
void fragment(){
 vec2 p=UV*2.-1.;p.y=-p.y;
 float r=length(p);
 float px=clamp(fwidth(r)*.94,.001,.06);
 float a=atan(p.y,p.x+.00001);
 float t=source.x;
 float f=source.z;
 float pulse=source.w;
 vec3 cola=vec3(1.78,.594,.049);
 vec3 colb=vec3(1.91,1.304,.67);
 vec3 cyan=vec3(.044,2.14,1.886);
 vec3 blue=vec3(.013,.075,.148);
 float alpha=.0;
 vec3 color=vec3(0.);
 if(glyph==0){
  // Hand cut octagonal bronze mirror, with smoked glass and radial bevels.
  float u=a-.136*t;
  float rho=cos(mod(u+.392699,.785398)-.392699)*r;
  float ray=abs(sin(u*4.));
  float slit=abs(cos(u*8.));
  float oct=1.-smoothstep(.862,.874,rho);
  float tick=smoothstep(.45,.8,cos(u*88.));
  float edge=line(rho-.858,.012,px)+line(rho-.803,.004,px)+.71*line(rho-.721,.013,px)+tick*line(rho-.758,.013,px);
  float rune=line(slit,.076,.054)*line(rho-.653,.023,px);
  vec2 normal=spin(floor(.5+u*1.27324)*.785398)*vec2(.17,.09);
  vec2 reflected=spin(-.32)*(p+normal*sin(2.1*r+.42*t))*4.3;
  float bands=pow(abs(sin(reflected.y+.416*t)),11.)*.57+pow(abs(cos(reflected.y*1.4-.233*t)),24.)*.38;
  vec3 facet=mix(vec3(.032,.043,.101),vec3(.276,.532,.683),.215+bands+.062*cos(u*7.+r*26.));
  float veins=1.-smoothstep(.007,.028,ray*max(.3,r));
  color=mix(facet,vec3(.154,.024,.061),pulse*.868);
  color+=(.51+.49*sin(8.34*u+2.*t))*colb*veins;
  color+=(edge+rune)*mix(colb,vec3(3.,.226,.012),f);
  color+=colb*(line(r-.236,.019,px)+line(r-.294,.006,px));
  color+=pulse*vec3(2.56,.186,.041)*(.53+.5*cos(34.*r+t*9.));
  alpha=oct*mix(.122,.952,smoothstep(.207,.261,r));
 }else if(glyph==1){
  // Backlit singularity. Differential rotation across the accretion disc.
  float z=clamp((r-.327)/.68,0.,1.);
  float rot=1.88/(r+.18)+t*(.861+.74*f);
  vec2 q=spin(rot)*p;
  float n=noise(q*7.)+.472*noise(q*19.+.352*t)+.263*noise(q*38.);
  float turbulence=sin(8.*a+rot*4.12+33.*r+.83*n);
  float band=pow(max(.0,.51+.514*turbulence),3.);
  float hot=exp(-14.62*abs(r-.39));
  float corona=.216+1.228*hot+.53*band+.84*n*hot;
  float dark=1.-smoothstep(.293,.329,r);
  color=mix(vec3(.151,.006,.038),vec3(1.862,.18,.014),clamp(band+.38*hot+.33*n,.0,1.))*corona;
  color+=colb*(1.442*line(r-.343,.014,px)+.39*line(r-.382,.026,px)+hot*.156);
  color+=vec3(.14,.56,.93)*(.3+.67*n)*line(r-.693-.078*cos(3.*a+rot),.004,px);
  color=mix(color,vec3(.003,.001,.011),dark);
  color+=colb*pulse*exp(-12.*abs(r-.391-.276*pulse));
  alpha=mix((.836+.501*n)*pow(1.-z,.853),1.,dark);
 }else if(glyph==2){
  // Faceted counter shield. The hex lines refract in three axes.
  vec2 uv=p*5.2;
  vec2 k=vec2(1.,1.732);
  vec2 q1=mod(uv,k)-k*.5;
  vec2 q2=mod(uv+k*.5,k)-k*.5;
  vec2 q=abs(dot(q1,q1)<dot(q2,q2)?q1:q2);
  float rim=1.-smoothstep(.006,.023,abs(max(q.x,dot(q,vec2(.5,.866)))-.493));
  float shield=smoothstep(.815,.94,r);
  float glow=line(r-.849,.032,px)+line(r-.941,.008,px)+line(r-.612+.227*pulse,.008,px);
  color=mix(blue,cyan,.056+.61*rim+glow+.22*pulse+.49*shield);
  alpha=(1.-smoothstep(.932,.974,r))*(.159+.367*rim+.23*shield+.595*glow+.22*pulse);
 }else if(glyph==3){
  float ring=abs(r-.661);
  float marks=smoothstep(.76,.846,cos(48.*a));
  float major=pow(abs(cos(6.*a)),27.);
  float pass=.848-.553*f;
  float live=line(r-pass,.019,px);
  float aim=line(r-.295,.052,px);
  float thin=line(r-.925,.014,px)+line(r-.961,.005,px)+line(r-.789,.004,px);
  float teeth=marks*line(r-.839,.021+.032*major,px);
  vec2 hand=spin(6.283185*f)*p;
  float pointer=line(hand.x,.012,px)*smoothstep(.236,.266,hand.y)*(1.-smoothstep(.818,.935,hand.y));
  float gold=thin+.621*teeth+pointer;
  color=colb*gold+mix(cola,cyan,smoothstep(.734,.904,f))*(live+aim*.35)+pulse*cyan;
  alpha=gold+aim*.813+live+pulse*(1.-smoothstep(.228,.946,r));
 }else{
  float aperture=1.-smoothstep(.032,.053,abs(abs(p.y)-(.4-.43*p.x*p.x)*f));
  float visor=1.-smoothstep(.91,.957,r);
  float pupil=1.-smoothstep(.03,.055,abs(r-.237));
  float core=line(p.x,.051,px)*(1.-smoothstep(.082,.224,abs(p.y)));
  color=mix(cyan,vec3(2.647,.035,.012),f);
  float accent=line(r-.885,.007,px)+.48*line(r-.756,.012,px);
  alpha=visor*(aperture+f*(pupil+core)+accent);
 }
 ALBEDO=color;
 ALPHA=clamp(alpha*source.y,0.,1.);
}
