// FOOD_B. This is a finish on the existing destructible mesh, never a second surface.
uniform vec4 walk_place;
uniform vec4 walk_axes;
uniform vec4 walk_low;
uniform vec4 walk_high;
uniform vec2 walk_config=vec2(.909,.408);
uniform float walk_phase=0.;
void walk_finish(vec3 point,float d,inout vec3 rgb,inout float rough,inout float metal){
	vec2 a=point.xz-walk_place.xy;
	float x=dot(a,walk_axes.xy)-walk_place.w;
	float across=abs(x)-walk_config.x;
	if(abs(across)>.774)return;
	float y=dot(a,walk_axes.zw);
	vec4 r=y<0.?walk_low:walk_high;
	if(y<=r.x+.025 || y>=r.y-.025)return;
	float incline=(r.w-r.z)/(r.y-r.x);
	float z=point.y-walk_place.z-r.z-(y-r.x)*incline;
	if(abs(z-.005)>.016)return;
	float dist=(y-r.x)*sqrt(1.+incline*incline);
	float run=dist+sign(x)*walk_phase;
	float seam=run/walk_config.y;
	float rib=smoothstep(.48,.66,cos(96.37*across));
	float fine=(1.-smoothstep(2.,10.,d))*(1.-smoothstep(.15,.55,fwidth(across)*15.338));
	float groove=band_aa(seam,-.0075/walk_config.y,.015/walk_config.y,fwidth(seam));
	vec3 belt=mix(vec3(.135,.151,.158),vec3(.049,.059,.067),mix(.32,rib,fine));
	belt*=1.-.75*groove;
	float edge=smoothstep(.703,.718,abs(across))*(1.-smoothstep(.742,.751,abs(across)));
	belt=mix(belt,vec3(.78,.477,.09),edge*(1.-groove)*.87);
	float weight=1.-smoothstep(23.,36.,d);
	rgb=mix(rgb,belt,weight);
	rough=mix(rough,.46,weight);metal=mix(metal,.38,weight);
}
