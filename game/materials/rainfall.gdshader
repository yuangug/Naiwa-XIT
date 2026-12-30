shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never,shadows_disabled,fog_disabled;
uniform sampler2D ceiling_map : filter_nearest, repeat_disable;
uniform float amount=0.;
uniform float night_strength=0.;
uniform float clock_s=0.;
uniform float lens_scale=1.;
uniform vec2 wind=vec2(1.32,-.46);
uniform vec2 rain_drift=vec2(0.);
uniform vec4 lit_sites[6];
varying vec4 detail;
varying vec3 wp;
varying vec3 tint;
void vertex(){
    vec4 seed=INSTANCE_CUSTOM;
    float near_band=step(.744,seed.a);
    float span=mix(27.,10.,near_band);
    float travel=mix(22.,12.,near_band);
    float speed=mix(7.3,11.3,fract(seed.b*73.4));
    vec3 velocity=vec3(wind.x,-speed,wind.y);
    vec3 anchor=vec3(seed.x*span,seed.z*travel,seed.y*span)+vec3(rain_drift.x,-speed*clock_s,rain_drift.y);
    vec3 size=vec3(span,travel,span);
    vec3 rel=mod(anchor-CAMERA_POSITION_WORLD+.5*size,size)-.5*size;
    vec3 drop=CAMERA_POSITION_WORLD+rel;
    float distance_m=length(rel);
    float visibility=(1.-smoothstep(.33,.496,max(abs(rel.x),abs(rel.z))/span))*(1.-smoothstep(.30,.5,abs(rel.y)/travel));
    visibility*=smoothstep(.59,1.7,distance_m)*(1.-smoothstep(6.,16.,distance_m)*.64);
    float brightness=fract(seed.x*37.464+seed.a);
    visibility*=smoothstep(.0,.12,amount*1.13-fract(seed.a*51.831+seed.r));
    vec2 field=(drop.xz+vec2(640.,416.))/vec2(1280.,800.);
    vec2 rg=textureLod(ceiling_map,field,0.).rg;
    float h=dot(rg,vec2(255.,.99609375))-32.;
    if(field.x<0.||field.y<0.||field.x>=1.||field.y>=1.)h=-32.;
    float height=drop.y-h;
    float contact=1.-smoothstep(.012,.132,height);
    vec3 wd=normalize(velocity);
    vec3 lateral=normalize(cross(normalize(rel+vec3(.0001)),wd)+vec3(.0001));
    // Cover at least one pixel at the current focal length. Conserve energy on distant streaks.
    float width_m=.00172+.00185*brightness;
    float scale=max(width_m,distance_m*.00284*lens_scale);
    float exposure=pow(width_m/scale,.66);
    float shutter=(.007+.0095*brightness)*speed;
    vec3 streak=wd*(UV.y-.5)*shutter + lateral*(UV.x-.5)*scale;
    vec3 crown=(INV_VIEW_MATRIX[0].xyz*(UV.x-.5)+INV_VIEW_MATRIX[1].xyz*(.52-UV.y))*.012;
    wp=drop+mix(streak,crown,contact);
    float lamp=0.;
    for (int j=0;j<6;j++){
        vec3 diff=drop-lit_sites[j].xyz;
        lamp+=lit_sites[j].w/(1.+dot(diff,diff)*.41);
    }
    float backlight=clamp(lamp,0.,1.);
    float skyward=smoothstep(.03,.73,normalize(rel).y);
    float weight=exposure*(.44+.56*brightness)*(1.-.58*skyward);
    weight*=mix(1.,.4,contact)*(.89+backlight*1.58);
    tint=mix(vec3(.668,.76,.83),vec3(.283,.386,.493),night_strength);
    tint=mix(tint,vec3(1.55,1.065,.61),backlight);
    detail=vec4(visibility*weight*step(0.,height),contact,h,brightness);
    VERTEX=wp-CAMERA_POSITION_WORLD;
}
void fragment(){
    vec2 x=UV*2.-1.;
    float a=(1.-smoothstep(.02,1.,abs(x.x)))*(1.-smoothstep(.02,1.,abs(x.y-.062)));
    float mist=1.-smoothstep(.05,.97,dot(x,x));
    float lum=mix(a,mist,detail.y);
    ALBEDO=tint;
    ALPHA=clamp(detail.x*lum*mix(.304,.306,night_strength)*step(detail.z,wp.y),.0,.61);
}
