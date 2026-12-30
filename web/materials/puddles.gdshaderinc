#include "res://materials/ring.gdshaderinc"
uniform sampler2D ceiling_map : repeat_disable, filter_nearest;
uniform float rainfall=0.;
uniform float pooling=0.;
uniform float rainfall_night=0.;
uniform float rainfall_detail=1.;
uniform vec3 rain_tint:source_color=vec3(.52,.63,.76);
// The independent overlay and the substrate must sample the identical footprint.
float micro_hash(vec2 uv){
    vec3 v=fract(vec3(uv.xyx)*.1031);v+=dot(v,v.yzx+33.33);return fract((v.x+v.y)*v.z);
}
float relief(vec2 q){
    vec2 s=floor(q);vec2 f=fract(q);f=f*f*(3.-2.*f);
    return mix(mix(micro_hash(s),micro_hash(s+vec2(1.,0.)),f.x),mix(micro_hash(s+vec2(0.,1.)),micro_hash(s+1.),f.x),f.y);
}
float lid_height(vec2 pos){
    vec2 field=(pos+vec2(640.,416.))/vec2(1280.,800.);
    if(any(lessThan(field,vec2(0.)))||any(greaterThanEqual(field,vec2(1.))))return -32.;
    vec2 map_rgb=textureLod(ceiling_map,field,0.).rg;
    return dot(map_rgb,vec2(255.,.99609375))-32.;
}
vec3 hollows(vec2 xz,float asphalt_wet){
    // Distort the low-frequency footprint through finer aggregate and cut-stone irregularities.
    vec2 q=xz*mat2(vec2(.82,.5724),vec2(-.5724,.82));
    float grit=relief(q*12.43);
    float edge=relief(q*3.98);
    vec2 warp=q+vec2(edge-.5,grit-.5)*vec2(.176,.084);
    float low=relief(warp*.362+81.2)*.482+relief(warp*vec2(.96,1.24)-29.8)*.246+relief(warp*2.26+1.2)*.154+edge*.081+grit*.037;
    float basin=low+.018*asphalt_wet;
    float lip=.854-.281*pooling;
    float film=smoothstep(lip-.133,lip+.036,basin);
    float pool=smoothstep(lip-.016,lip+.009,basin)*smoothstep(.035,.37,pooling);
    return vec3(film,pool,grit);
}
// A rain strike on porous paving deposits a stable, irregular stain plus split satellite drops.
// The same localized event becomes a short crown on saturated stone. It never produces a ring.
vec3 stone_drops(vec2 point2,float t,float moisture_in,float grit){
    vec2 cell=floor(point2);
    vec3 v=fract(vec3(cell.xyx)*vec3(.1377,.1093,.1745));
    v+=dot(v,v.yzx+28.91);
    vec3 rnd=fract((v.xxy+v.yzz)*v.zyx);
    float age=fract(t+rnd.z);
    float probability=smoothstep(rnd.x*.78,rnd.x*.78+.205,moisture_in*1.72);
    vec2 rel=fract(point2)-.25-rnd.xy*.5;
    float diam=(.033+.093*rnd.y+.052*moisture_in)*(.69+.568*grit);
    float radius=diam*mix(.48,1.12,smoothstep(.0,.22,age));
    vec2 offset=vec2(rel.x+.15*rel.y,rel.y*.87);
    float r=length(offset);
    float stain=(1.-smoothstep(radius*.58,radius*1.33,r))*(1.-smoothstep(.77,1.,age));
    float fresh=1.-smoothstep(.013,.175,age);
    vec2 flight=normalize(rnd.xy-.49999);
    float split=min(length(offset-flight*(.066+age*1.03)),length(offset+vec2(-flight.y,flight.x)*(.089+age*1.37)));
    float crown=(1.-smoothstep(.009,.061,split))*fresh;
    float strike=(1.-smoothstep(.013,.085,r))*fresh;
    return vec3(stain,crown,strike)*probability;
}
void wet_surface(vec3 pt,vec3 nrm,vec3 camera_p,mat3 vm,int id,float dist,inout vec3 rgb_wet,inout float gloss,inout float reflectivity,inout vec3 normal_v,inout vec3 glow){
    float high=lid_height(pt.xz);
    float outside=1.-smoothstep(.114,.392,high-pt.y);
    if(high< -31.8)outside=1.;
    float plane_factor=smoothstep(.93,.999,abs(nrm.y));
    float wet=outside*rainfall*(1.-smoothstep(108.,196.,dist));
    if(wet>.001 && plane_factor>.001){
        float nature=id==1||id==14||id==15?1.:0.;
        float rock=1.-nature;
        float asphalt_wet=id==2?1.:0.;
        float mat=rock*smoothstep(.975,.9999,abs(nrm.y))*outside;
        vec2 xz=pt.xz;
        vec3 field=hollows(xz,asphalt_wet);
        float lake=field.y*mat;
        float apron=field.x*pooling*mat;
        float close=1.-smoothstep(6.,13.+6.*rainfall_detail,dist);
        float weight=wet*plane_factor;
        float mirror=lake*weight;
        vec3 rings=vec3(0.);
        float dusk=rainfall_night;
        if(close>.0 && rock>.1){
            if(lake>.003 && rain_flux>.0){
                rings=shower_wave(xz)*rain_flux*close*lake;
            }
            float absorb=(1.-lake)*close*outside;
            if(absorb>.001){
                vec3 drops=stone_drops(xz*6.18,rain_clock*.896,weight,field.z);
                if(rainfall_detail>.1 && dist<11.)drops+=stone_drops(xz.yx*9.531+3.19,rain_clock*1.37,weight,field.z)*.77;
                float density=(1.-smoothstep(.22,.985,weight))*.427+.045;
                vec2 cell_uv=xz*2.78;
                vec3 site=wave_seed(floor(cell_uv));
                float age=fract(rain_clock*1.67+site.x);
                float radius=length(fract(cell_uv)-.296-site.yz*.408);
                float spot=(1.-smoothstep(.009,.042+.029*site.z,radius))*smoothstep(.0,.045,age)*(1.-smoothstep(.56,1.,age))*smoothstep(.0,.152,weight);
                float moisture=absorb*clamp(drops.x+.83*spot,.0,1.)*density;
                rgb_wet*=1.-moisture*(.79+.15*asphalt_wet);
                gloss=mix(gloss,.28,moisture);
                float beads=(.08+.92*smoothstep(.24,.765,weight))*drops.y+.27*drops.z;
                glow+=vec3(.133,.156,.171)*beads*rain_flux*absorb*mix(1.,.425,dusk);
            }
        }
        rgb_wet*=1.-weight*(.139+.112*rock+.128*apron+.103*asphalt_wet+.136*field.z*rock);
        vec3 to_eye=normalize(camera_p-pt);
        float fres=pow(clamp(1.-abs(to_eye.y),0.,1.),3.);
        vec2 small=vec2(sin(xz.x*14.+rain_clock*3.+xz.y*9.),cos(xz.y*21.+rain_clock*4.+xz.x*7.));
        vec2 bump=rings.xy*.063+rain_flux*small*.0031*close;
        vec3 plane=normalize(vec3(bump.x,1.,bump.y));
        normal_v=normalize(mix(normal_v,vm*plane,mirror*.972+.058*weight*rock*(1.-mirror)));
        float wet_gloss=mix(.318+.159*field.z-.041*asphalt_wet,.157,apron);
        gloss=mix(gloss,mix(wet_gloss,.077+.022*rain_flux,lake),weight*rock*.976);
        reflectivity=mix(reflectivity,.36+lake*.158,weight*rock);
        if(mirror>.003){
            vec3 ray=reflect(-to_eye,plane);
            float cover=0.;
            if(dist<49. && rainfall_detail>.1){
                for(int j=0;j<5;j++){
                    vec3 q=pt+ray*(.35+pow(2.1,float(j)));
                    cover=max(cover,smoothstep(.017,.39,lid_height(q.xz)-q.y));
                }
            }
            vec3 sky_color=rain_tint*mix(.56,.237,dusk)*(.96-.43*max(ray.y,.0));
            vec3 panel=vec3(.016,.029,.041)*mix(1.,.38,dusk);
            vec3 col=mix(sky_color,panel,cover);
            rgb_wet*=1.-mirror*(.221+.296*fres);
            glow+=col*mirror*(.088+fres*.226+.025*apron);
            glow+=vec3(.143,.168,.194)*rings.z*mirror*mix(.52,.238,dusk);
        }
    }
}
