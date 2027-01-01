shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float seconds;
uniform float fissure;
uniform float wound;
uniform float death;
uniform int kind=0;
varying vec3 pos;
varying vec3 norm;
float hash31(vec3 p){
 p=fract(p*.1031); p+=dot(p,p.yzx+33.33); return fract((p.x+p.y)*p.z);
}
float noise3(vec3 p){
 vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 vec2 a=vec2(hash31(i),hash31(i+vec3(0,0,1)));
 vec2 b=vec2(hash31(i+vec3(1,0,0)),hash31(i+vec3(1,0,1)));
 vec2 c=vec2(hash31(i+vec3(0,1,0)),hash31(i+vec3(0,1,1)));
 vec2 d=vec2(hash31(i+vec3(1,1,0)),hash31(i+vec3(1)));
 vec2 y=mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
 return mix(y.x,y.y,f.z);
}
void vertex(){pos=VERTEX;norm=normalize((MODELVIEW_MATRIX*vec4(NORMAL,0.)).xyz);}
void fragment(){
 vec3 v=normalize(norm);
 float t=seconds;
 float rim=1.-clamp(abs(dot(v,VIEW)),.0,1.);
 vec3 stone=pos*5.41;
 float slow=noise3(stone*.38);
 float detail=noise3(stone*1.63+slow*1.56);
 float fleck=noise3(stone*5.1+detail);
 float mica=smoothstep(.46,.93,detail+.32*fleck);
 float light=clamp(dot(v,normalize(vec3(-.55,.94,.43)))*.56+.42,0.,1.);
 vec3 red=vec3(2.83,.048,.006);
 vec3 gold=vec3(3.64,.96,.045);
 float w=fissure+.62*wound;
 float heat=noise3(stone*.69+vec3(.075*t,-.724*t,.13*t)+detail);
 vec3 lava=mix(red,gold,smoothstep(.2,.9,heat+w*.22));
 vec3 final_c;
 if(kind==1){
    final_c=lava*(.58+heat*.42+w*.9)+vec3(1.9,.84,.12)*smoothstep(.67,1.,heat+.28*fissure);
 }else if(kind==0){
    // Convex basalt plates with inlaid bronze bevels and a molten inner face.
    float edge=1.-smoothstep(.006,.114+.019*fleck,UV.x);
    float trim=1.-smoothstep(.0,.023+fwidth(UV.x),abs(UV.x-.072));
    float vein=abs(heat*.69+detail*.27+fleck*.04-.52);
    float crack=(1.-smoothstep(.0,.014+fwidth(vein)*.25,vein))*smoothstep(.436,.837,slow+.217*w);
    float shine=pow(max(.0,dot(v,normalize(vec3(-.425,.526,.84)))),19.)*(.13+.51*mica);
    vec3 cold=mix(vec3(.013,.009,.024),vec3(.051,.058,.082),light*mica*.85);
    cold+=vec3(.241,.336,.467)*shine;
    cold+=vec3(.185,.012,.006)*(1.-light)*mica*(.61+w);
    final_c=cold+lava*(edge*.61+.08*trim+crack*(.13+.675*w)+pow(rim,3.)*(.42+.5*w));
    final_c+=vec3(.71,.32,.106)*trim*light;
    final_c+=vec3(1.02,.339,.212)*wound*(.23+edge);
 }else if(kind==2){
    float roll=.61+.31*cos(pos.x*5.+pos.y*4.51+pos.z*6.);
    vec3 metal=mix(vec3(.178,.038,.003),vec3(1.516,.927,.254),pow(light,1.89)*(.82+.21*mica));
    final_c=metal*(.46+roll*.81)+vec3(.31,.122,.052)*pow(rim,2.);
 }else{
    float edge=1.-smoothstep(.0,.15,UV.x);
    final_c=mix(vec3(.008,.007,.018),vec3(.125,.032,.02),mica)+lava*(edge*.69+pow(rim,3.)*.31+UV.y*.075);
 }
 ALBEDO=mix(final_c,vec3(1.29,1.81,1.57),death);
}
