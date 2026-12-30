shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix,shadows_disabled,fog_disabled;
#include "res://materials/puddles.gdshaderinc"
uniform vec2 wind=vec2(1.);
varying vec2 state;
varying vec3 tint;
// The first front in shower_wave and these tracks use the same world cell, seed and arrival time.
void vertex(){
    int k=INSTANCE_ID/4;
    int kind=INSTANCE_ID%4;
    float density=2.78;
    vec2 cell=vec2(float(k%36),float(k/36))+floor(CAMERA_POSITION_WORLD.xz*density)-vec2(18.);
    vec3 seed=wave_seed(cell);
    vec2 xz=(cell+.296+seed.yz*.408)/density;
    float age=fract(rain_clock*1.67+seed.x)/1.67;
    float h=lid_height(xz);
    vec3 hit=vec3(xz.x,h+.006,xz.y);
    vec3 dir=hit-CAMERA_POSITION_WORLD;
    float reach=length(dir);
    float fade=rain_flux*(1.-smoothstep(3.1,6.21,reach))*smoothstep(.34,.95,reach);
    vec3 pos=hit;
    float power=0.;
    if(kind==0){
        // A short incoming stroke ending precisely where the stain or ring starts.
        float before=1./1.67-age;
        float t=before+.012*(1.-UV.y);
        float speed=7.1+seed.z*3.7;
        pos+=vec3(-wind.x,speed,-wind.y)*t+INV_VIEW_MATRIX[0].xyz*(UV.x-.5)*.007;
        power=(1.-smoothstep(.054,.142,before))*.29;
    }else if(age<.196 && fade>.0){
        float pool=hollows(xz,.0).y*rainfall;
        float index=float(kind);
        float angle=6.283185*seed.z+index*2.093;
        float speed=mix(.085+.232*rainfall,.727,pool)*(.72+.61*fract(seed.y*31.+index*.314));
        float y=(speed-4.905*age)*age;
        float radius=(.084+seed.y*.241+pool*.138)*age;
        pos+=vec3(cos(angle)*radius,y,sin(angle)*radius);
        float size=(.0045+.0049*seed.x+.0032*pool);
        pos+=INV_VIEW_MATRIX[0].xyz*(UV.x-.5)*size+INV_VIEW_MATRIX[1].xyz*(.5-UV.y)*size*(1.+1.94*abs(speed-9.81*age));
        power=(.105+.328*rainfall+.179*pool)*smoothstep(.0,.004,y)*(1.-smoothstep(.139,.195,age));
    }
    state=vec2(power*fade*step(-31.,h),float(kind));
    tint=mix(vec3(.731,.794,.85),vec3(.317,.421,.545),rainfall_night);
    VERTEX=pos-CAMERA_POSITION_WORLD;
}
void fragment(){
    vec2 xy=UV*2.-1.;
    float mask=1.-smoothstep(.0,1.,dot(xy,xy));
    ALBEDO=tint;
    ALPHA=state.x*mask;
}
