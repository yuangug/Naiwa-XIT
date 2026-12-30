shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform sampler2D screen_image : hint_screen_texture,repeat_disable,filter_linear;
uniform float daylight=1.;
float luminance(vec3 x){return dot(x,vec3(.25,.625,.125));}
// One-frame directional resolve. The HUD is drawn after this pass.
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 px=SCREEN_PIXEL_SIZE;
	vec3 mid=textureLod(screen_image,uv,0.).rgb;
	float y=luminance(mid);
	float a=luminance(textureLod(screen_image,uv-px,0.).rgb);
	float b=luminance(textureLod(screen_image,uv+px*vec2(1.,-1.),0.).rgb);
	float c=luminance(textureLod(screen_image,uv+px*vec2(-1.,1.),0.).rgb);
	float d=luminance(textureLod(screen_image,uv+px,0.).rgb);
	float lo=min(y,min(min(a,b),min(c,d)));
	float hi=max(y,max(max(a,b),max(c,d)));
	float width=hi-lo;
	vec2 dir=vec2(c+d-a-b,a+c-b-d);
	float edge=length(dir);
	if(width>max(.046,hi*.109) && edge>.052){
		dir=clamp(dir/(min(abs(dir.x),abs(dir.y))+.015+.032*(a+b+c+d)),vec2(-6.),vec2(6.))*px;
		vec3 pair=.5*(textureLod(screen_image,uv-dir*.167,0.).rgb+textureLod(screen_image,uv+dir*.167,0.).rgb);
		vec3 wide=.5*pair+.25*(textureLod(screen_image,uv-dir*.5,0.).rgb+textureLod(screen_image,uv+dir*.5,0.).rgb);
		float l=luminance(wide);
		vec3 resolved=(l>hi || l<lo)?pair:wide;
		mid=mix(mid,resolved,.82*smoothstep(.067,.274,width)*smoothstep(.05,.31,edge));
	}
	// Recreate the toe and shoulder of the native daytime view transform.
	// Retain true black, pure white and coloured signage. Never affect UI.
	float luma=dot(mid,vec3(1./3.));
	float sky=smoothstep(.0,.094,luma)*(1.-smoothstep(.216,.392,luma));
	float stone=smoothstep(.42,.792,luma)*(1.-smoothstep(.824,1.,luma));
	float chroma=max(max(mid.r,mid.g),mid.b)-min(min(mid.r,mid.g),mid.b);
	mid+=daylight*(1.-smoothstep(.18,.47,chroma))*(sky*vec3(.0,.016,.026)+stone*vec3(.043,.039,.043));
	COLOR=vec4(mid,1.);
}
