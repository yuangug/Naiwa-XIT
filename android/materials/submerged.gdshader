shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D current : repeat_enable,filter_linear_mipmap;
uniform float depth=.0;
uniform float seconds=.0;
uniform float dark=.0;
void fragment(){
	vec2 p=SCREEN_UV;
	vec4 h=texture(current,p*vec2(.69,.47)+vec2(.031,-.072)*seconds);
	vec2 wobble=(h.xy-.5)*.014;
	vec3 color=textureLod(scene,p+wobble*clamp(depth*3.,.0,1.),.8).rgb;
	vec3 water=mix(vec3(.009,.113,.103),vec3(.003,.036,.048),dark);
	color=mix(color*vec3(.57,.922,.946),water,.27+depth*.218);
	color+=vec3(.113,.249,.218)*pow(h.w,3.)*(1.-p.y)*.19;
	color*=1.-.277*dot(p-.5,p-.5);
	COLOR=vec4(color,smoothstep(.0,.133,depth));
}
