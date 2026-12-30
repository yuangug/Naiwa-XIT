shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
uniform sampler2D echo_texture : source_color,filter_linear,repeat_disable;
uniform mat4 echo_matrix;
uniform float level;
varying vec3 wp;
varying vec3 wn;
varying flat int code;
float hash(vec2 uv){
    vec3 a=fract(vec3(uv.xyx)*.1031);
    a+=dot(a,a.yzx+33.33);
    return fract((a.x+a.y)*a.z);
}
#include "res://materials/puddles.gdshaderinc"
void vertex(){
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    code=int(UV.x+.5);
    vec4 local=MODELVIEW_MATRIX*vec4(VERTEX,1.);
    local.xyz*=.99969;
    POSITION=PROJECTION_MATRIX*local;
}
void fragment(){
    if(abs(wn.y)<.958 || abs(wp.y-level)>1.25 || code==1 || code==3 || code==14 || code==15 || code==8 || UV.y>.015)discard;
    vec3 dir=CAMERA_POSITION_WORLD-wp;
    float d=length(dir);
    if(d>43.||lid_height(wp.xz)>wp.y+.31)discard;
    vec2 xz=wp.xz;
    vec3 field=hollows(xz,code==2?1.:0.);
    float surface=field.y;
    float fill=field.x*pooling;
    float opac=rainfall*smoothstep(.03,.57,pooling)*(1.-smoothstep(.59,1.25,abs(level-wp.y)))*(1.-smoothstep(26.,43.,d));
    if(opac<.01)discard;
    vec4 v=echo_matrix*vec4(wp,1.);
    vec2 st=v.xy/max(.001,v.w)*vec2(.5,-.5)+.5;
    vec2 limit=min(st,1.-st);
    float visible=smoothstep(.001,.058,min(limit.x,limit.y))*step(.0,v.w);
    vec3 ripple=shower_wave(xz)*rain_flux*surface*(1.-smoothstep(6.,19.,d));
    vec2 capillary=vec2(sin(24.*xz.x+xz.y*11.+rain_clock*2.),sin(14.*xz.y+xz.x*6.-rain_clock*2.2));
    float frost=field.z;
    float haze=1.-surface;
    st+=capillary*(.00063+.0013*haze)*rain_flux+vec2(.009,.026)*ripple.xy;
    st.y+=(frost-.5)*(.006+.043*haze);
    vec2 spread=vec2(.0021,.0047)*(.342+2.21*haze);
    vec3 result=textureLod(echo_texture,st,.0).rgb*.54;
    result+=textureLod(echo_texture,st+spread,.0).rgb*.23;
    result+=textureLod(echo_texture,st-spread,.0).rgb*.23;
    vec3 col=result*mix(.98,1.23,rainfall_night)+vec3(.077,.088,.097)*ripple.z;
    float fres=pow(1.-clamp(abs(dir.y/d),.0,1.),3.);
    ALBEDO=col;
    ALPHA=opac*visible*clamp((.017+.086*fill+.531*surface)*(.39+1.04*fres)+.063*fres,.0,.763);
}
