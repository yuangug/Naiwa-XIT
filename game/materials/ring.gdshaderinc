// World-space capillary wave packets. The two crests transport slope, not a white decal.
uniform float rain_flux=0.;
uniform float rain_clock=0.;
vec3 wave_seed(vec2 cell){
    vec3 v=fract(vec3(cell.xyx)*vec3(.1037,.1135,.1395));
    v+=dot(v,v.yzx+19.19);
    return fract((v.xxy+v.yzz)*v.zyx);
}
vec3 drop_wave(vec2 q,float time_block){
    vec2 cell=floor(q);
    vec3 r=wave_seed(cell);
    float age=fract(time_block+r.x);
    vec2 local=fract(q)-.296-r.yz*.408;
    float len=length(local);
    float life=smoothstep(.0,.064,age)*(1.-smoothstep(.12,.88,age));
    float radius=(.143+.115*fract(r.x*21.34))*sqrt(age);
    float band=(len-radius)*mix(1.09,.81,age);
    float energy=life*(.31+.69*fract(r.y*13.923));
    float wave=sin(130.*band)*(1.-smoothstep(.008,.081,abs(band+.021)))*energy;
    float cap=(1.-smoothstep(.0,.038,len))*(1.-smoothstep(.01,.122,age));
    return vec3(local/max(.009,len)*wave,cap*.76+max(.0,wave)*.424);
}
vec3 shower_wave(vec2 q){
    vec3 w=drop_wave(q*2.78,rain_clock*1.67);
    w+=drop_wave(q.yx*3.579+vec2(8.9,6.8),rain_clock*2.17).yxz*.694;
    return w;
}
