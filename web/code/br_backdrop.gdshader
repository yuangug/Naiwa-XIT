shader_type canvas_item;
render_mode unshaded;
void fragment(){
	vec2 p=UV;
	vec2 pos=(p-vec2(.349,.47))*vec2(1.64,1.);
	float g=clamp(1.-length(pos),.0,1.);
	vec3 col=mix(vec3(.034,.065,.084),vec3(.306,.411,.45),g*g);
	vec2 axis=fract((p*vec2(16.,9.)+.05)*2.);
	float line=1.-smoothstep(.002,.026,min(min(axis.x,1.-axis.x),min(axis.y,1.-axis.y)));
	float noise=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00583))));
	COLOR=vec4(col+.019*line+.012*(noise-.5),1.);
}
