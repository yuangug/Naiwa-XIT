// The twelve channels of geometry are shared by the intact and breakable meshes.
// The three stacks use internal mip levels for each separate measured surface.
uniform sampler2DArray fabric_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2DArray fabric_bump : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2DArray fabric_arm : repeat_enable,filter_linear_mipmap_anisotropic;
uniform int surface_quality=1;
vec3 fabric_tangent(vec3 n) {
	vec3 d=vec3(.822144,0.,-.5692795);
	if(abs(n.y)>.625)return normalize(d-n*dot(d,n));
	vec3 side=normalize(cross(vec3(0.,1.,0.),n));
	return side*(dot(side,vec3(.252864,0.,-1.3914235))<0.?-1.:1.);
}
vec3 sample_surface(int code, vec3 w,vec3 n,float distance_m,inout vec3 col,inout float rough,inout float spec,inout float metal) {
	vec2 t=local_clad(w,n);
	float first=0.;
	float scale=1.;
	float base_luma=.102;
	float blend=.514;
	float bump=.487;
	float dull=.643;
	float coat=.062;
	vec2 uv=t;

	float decay=1.-smoothstep(34.,151.,distance_m);
	float wall=1.-step(.625,abs(n.y));
	// Index order in bundle_fabric.py. Keep the school's colours and use relative albedo detail.
	if(code==2){
		first=9.;scale=4.72;base_luma=.112;blend=.723;bump=.73;dull=.736;coat=.411;
	}else if(code==4){
		first=10.;scale=5.91;base_luma=.122;blend=.31;bump=.259;dull=.882;coat=.16;
		col=mix(col,vec3(.089,.16,.062),.36);
	}else if(code==5){
		first=14.;scale=1.012;base_luma=.059;blend=.148;bump=.063;dull=.237;metal=.684;spec=.48;coat=.067;
		uv*=vec2(.87,3.461);
	}else if(code==6){
		first=6.;scale=1.51;base_luma=.0416;blend=.684;bump=.89;dull=.459;spec=.347;coat=.111;
		uv*=vec2(.659,1.183);
	}else if(code==7 || code==9){
		first=wall>.5?4.:3.;scale=wall>.5?2.71:3.01;base_luma=wall>.5?.244:.129;
		blend=wall>.5?.617:.55;bump=wall>.5?.443:.558;dull=.666;coat=.267;
		col*=.854;
	}else if(code==26){
		// 106 by 212 mm herringbone. A pair of half-cells belongs to the same
		// brick, including its tint and its recessed joint. Fade below one pixel.
		first=13.;scale=1.739;base_luma=.165;blend=.682;bump=.547;dull=.791;coat=.304;
		vec2 grid=vec2(t.x+t.y,t.y-t.x)*(.70710678/.106);
		vec2 tile=floor(grid);
		float parity=mod(tile.x-tile.y,4.);
		bool upright=parity>1.5;
		vec2 id=tile-vec2(float(parity==1.),float(parity==2.));
		vec2 span=upright?vec2(1.,2.):vec2(2.,1.);
		vec2 q=grid-id;
		vec2 border=min(q,span-q);
		float size_px=max(length(dFdx(grid)),length(dFdy(grid)));
		float visibility=1.-smoothstep(.09,.83,size_px);
		float groove=1.-smoothstep(.008,.033+size_px*.62,min(border.x,border.y));
		float tone=hash(id+vec2(5.1,31.7));
		col*=mix(.858,.695+tone*.411,visibility)*(1.-.735*groove*visibility);
		col.gb*=vec2(.95+.063*tone,.94+.082*tone);
		dull+=.124*groove*visibility;
	}else if(code==23 || code==24){
		// Cut pale granite and smaller grey footway setts share a survey-aligned grid.
		first=13.;scale=2.311;base_luma=.165;blend=.514;bump=.393;dull=.633;coat=.287;
		vec2 spacing=code==23?vec2(.7086,.682):vec2(.206,.206);
		vec2 j=(t-vec2(88.546,-6.708))/spacing;
		vec2 dx=max(fwidth(t),vec2(.0001));
		vec2 edge=abs(fract(j+.5)-.5)*spacing;
		float near_edge=min(edge.x,edge.y);
		float seam=code==23?.0037:.0051;
		float grout=(1.-smoothstep(seam*.52,seam+max(dx.x,dx.y)*.75,near_edge));
		grout*=1./(1.+max(dx.x,dx.y)*38.);
		col*=mix(.773,.829,step(23.5,float(code)))*(.939+.107*hash(floor(j)));
		float bevel=1.-smoothstep(.001,.006,near_edge);
		col*=1.+.086*bevel*decay;
		float patina=texture(fabric_color,vec3(t/5.51,4.)).r;
		col*=clamp(.895+patina*.414,.878,1.092);
		col*=1.-.716*grout;
		dull+=grout*.145;
	}else if(code==10){
		first=12.;scale=2.647;base_luma=.347;blend=.613;bump=.715;dull=.367;spec=.448;coat=.079;
		col*=.89;
	}else if(code==11 || code==22){
		first=5.;scale=2.391;base_luma=.451;blend=.697;bump=code==11?.179:.246;dull=code==11?.766:.682;coat=.102;
		col*=code==11?.874:.903;
	}else if(code==12){
		first=0.;scale=1.207;base_luma=.111;blend=.713;bump=.444;dull=.636;coat=.174;
		col*=.762;
	}else if(code==13){
		first=1.;scale=1.179;base_luma=.095;blend=.281;bump=.212;dull=.655;coat=.144;
		col*=.811;
	}else if(code==15){
		first=10.;scale=1.786;base_luma=.12;blend=.714;bump=.713;dull=.892;coat=.197;
		col=mix(col,vec3(.043,.116,.048),.432);
		col*=.956+.034*cos(3.773*t.x);
	}else if(code==16 || code==20){
		first=13.;scale=1.117;base_luma=.165;blend=code==16?.374:.507;bump=.354;dull=.582;coat=.212;
		col*=.768;
	}else if(code==17){
		first=0.;scale=1.863;base_luma=.115;blend=.406;bump=.329;dull=.702;coat=.249;
		col=mix(col,vec3(.27,.108,.066),.259);
	}else if(code==18){
		first=4.;scale=2.781;base_luma=.246;blend=.742;bump=.704;dull=.705;coat=.18;
		col*=.837;
	}else if(code==19){
		first=15.;scale=1.996;base_luma=.4;blend=.661;bump=.51;dull=.491;coat=.198;
		metal=.184;
	}else if(code==21){
		first=14.;scale=1.92;base_luma=.056;blend=.612;bump=.415;dull=.787;coat=.266;
		col*=.81;
	}else{
		first=5.;scale=2.682;base_luma=.447;blend=.342;bump=.071;dull=.71;
	}
	vec2 tex=uv/scale;
	vec3 at=vec3(tex,first);
	vec3 pattern=texture(fabric_color,at).rgb;
	vec3 arm=texture(fabric_arm,at).rgb;
	float cloud=dot(pattern,vec3(.213,.715,.072));
	// The bright stone layers have relatively little chroma.
	bool stone=code==7 || code==9 || code==10 || code==11 || code==22 || code==23 || code==24;
	float lum=clamp((stone?pow(max(.001,cloud),2.2):cloud)/base_luma,.203,2.56);
	if(stone)lum=mix(clamp(cloud/base_luma,.203,2.56),lum,wall>.5?.43:.723);
	float amount=blend*(.231+.769*decay);
	if(code==2){
		float broad=texture(fabric_color,vec3(t*vec2(.138,.144),14.)).g;
		col=mix(col,vec3(.062,.066,.071),.846);
		col*=clamp(.722+broad*4.18,.734,1.308);
	}
	if(code==12 || code==13 || code==17){
		// Narrow joints stay visible down the facade, then fade into the wall body.
		float washed=smoothstep(1.343,2.169,lum)*decay;
		col=mix(col,vec3(.279,.229,.194),washed*(code==13?.193:.382));
	}else if(code==6){
		float timber=texture(fabric_color,vec3(tex.yx*.713,7.)).r;
		col*=clamp(.826+timber*3.25,.717,1.14);
	}else if(code==21 && col.r>1.5*col.g && col.r>1.55*col.b && wall<.25){
		// Fine EPDM granules over slow wear. The close scale blends out at distance.
		float epdm_grain=texture(fabric_color,vec3(tex*3.642,14.)).g;
		float epdm_wear=texture(fabric_color,vec3(tex*.181,14.)).r;
		col*=clamp(.873+1.927*epdm_wear+.19*decay*(epdm_grain/.056-1.),.68,1.246);
		dull=.853;
		coat=.192;
	}else if(code==15){
		float a=texture(fabric_color,vec3(t*.281,8.)).g;
		col*=clamp(.773+a*.947,.75,1.195);
	}else if(code==10){
		// Add fine honed aggregate without projecting the wood or the exterior asphalt on indoor floors.
		col*=.938+.358*texture(fabric_color,vec3(t*.557,13.)).g;
	}
	float cavities=mix(1.,clamp(arm.r,.526,1.),code==12?.535:.336);
	col*=cavities*mix(1.,lum,amount);
	float wet=damp*coat*(1.-.677*wall);
	col*=1.-.477*wet;
	rough=clamp(dull+.342*(arm.g-.641)-wet,.133,.968);
	metal=max(metal,arm.b*.165);
	if(surface_quality<1 || decay<.001)return vec3(0.);
	vec2 b=texture(fabric_bump,at).rg*2.-1.;
	vec3 tangent=fabric_tangent(n);
	vec3 bitangent=normalize(cross(n,tangent));
	if(abs(n.y)>.625){
		bitangent*=sign(dot(bitangent,vec3(-.5692795,0.,-.822144)));
	}else{
		bitangent*=sign(bitangent.y);
	}
	return (b.x*tangent+b.y*bitangent)*bump*decay;
}
