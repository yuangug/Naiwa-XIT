shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
instance uniform vec4 state = vec4(0.0); // crown, open, casting, hurt
varying float arc;
void vertex(){arc=VERTEX.z;}
void fragment(){
	float petal=state.x;
	float awakening=state.y;
	float energy=state.z;
	float u=abs(UV.x);
	float v=clamp(UV.y,0.,1.);
	vec3 N=normalize(NORMAL);
	float nv=clamp(abs(dot(N,VIEW)),0.,1.);
	float fres=pow(1.-nv,3.);
	float tip=smoothstep(.65,.99,v);
	float edge=max(smoothstep(.957,.994,u),smoothstep(.969,.996,v));
	float thread=(1.-smoothstep(.003,.015,abs(u-.842-.12*tip)))*smoothstep(.09,.3,v);
	float spine=(1.-smoothstep(.013,.037,u))*.23;
	float vein=pow(max(.0,cos(u*27.5+.98*arc-1.2*v)),12.)*.027;
	vec3 bone=mix(vec3(.607,.736,.759),vec3(.932,.941,.956),.25+.75*v);
	vec3 cool=mix(vec3(.011,.127,.174),vec3(.27,.682,.78),smoothstep(.02,.74,v));
	cool=mix(cool,vec3(.924,.974,.991),smoothstep(.39,.91,v));
	vec3 base=mix(bone,cool,awakening*.913);
	base+=vein-abs(sin(13.*u-3.*v))*.014;
	vec3 light_color=mix(vec3(.224,.892,.995),vec3(1.,.29,.049),energy);
	float enamel=clamp(edge+thread*.86+spine,0.,1.);
	float gold=awakening*enamel;
	if (petal>4.5) {
		base=mix(vec3(.306,.063,.032),vec3(.68,.129,.032),awakening*v);
		light_color=vec3(1.,.355,.03);
	}
	if(UV.y<-.5) {gold=1.;enamel=.8;}
	float lit=.071+pow(v,.96)*.235+fres*.8+energy*.48;
	vec3 gold_rgb=vec3(.88,.412,.078);
	ALBEDO=mix(base,gold_rgb,gold);
	METALLIC=mix(.12,.67,gold);
	ROUGHNESS=mix(.273,.227,gold);
	SPECULAR=.43;
	EMISSION=light_color*(awakening*(.045+fres*.19)*(1.-gold)+energy*(.22+.8*tip)+lit*.081);
	EMISSION+=vec3(1.,.454,.085)*gold*(.08+awakening*(.86+enamel*.22+tip*.49)+2.67*energy);
	EMISSION+=vec3(1.,.642,.42)*state.w*2.7;
	if(!FRONT_FACING)NORMAL=-N;
}
