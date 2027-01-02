shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform float mix_in=0.;
varying float attenuation;
void vertex(){
    vec3 center=(MODELVIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz;
    float dist=length(center);
    attenuation=smoothstep(.7,4.3,dist)*(1.-smoothstep(24.,52.,dist));
    center.z+=min(.56,dist*.038);
    VERTEX=center+vec3(VERTEX.xy,0.);
    POSITION=PROJECTION_MATRIX*vec4(VERTEX,1.);
}
void fragment(){
    vec2 xy=UV-.5;
    float radial2=dot(xy,xy);
    float bounce=exp(-22.*radial2)*.16+exp(-121.*radial2)*.36+exp(-420.*radial2)*.48;
    ALBEDO=vec3(1.,.606,.258);
    ALPHA=mix_in*attenuation*bounce;
}
