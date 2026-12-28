// The long and short sides of Huai De and the main library use the same axes.
// Do the projection here rather than projecting stone courses down a global axis.
vec2 lib_plane(vec2 v) {
	return vec2(dot(v,vec2(.822144,-.5692795)),dot(v,vec2(-.5692795,-.822144)));
}
vec2 local_clad(vec3 w,vec3 n) {
	vec2 q=lib_plane(w.xz-vec2(-93.129,73.4));
	vec2 a=abs(lib_plane(n.xz));
	return abs(n.y)>.625?q:vec2(a.x>a.y?q.y:q.x,w.y);
}
// Opaque curtain walls use their actual reflection probe and specular lobe.
// In the sky fallback, tint the transom by its reflected altitude and light.
void campus_pane(vec3 dir,vec3 surface,vec3 n,float facing,bool near_axis,inout vec3 col,inout vec3 glow,inout float rough,inout float metal,inout float spec){
	vec3 ray=reflect(dir,n);
	vec2 a=local_clad(surface,n);
	float pane=hash(floor(a*vec2(.908,.256)));
	float altitude=ray.y+.0054*(surface.y-11.)+.022*pane;
	float sky=smoothstep(-.046,.137,altitude);
	vec3 sky_color=mix(horizon_rgb,overhead_rgb,pow(clamp(altitude,0.,1.),.59));
	vec3 reflected=glazing_sky(ray,sky_color,.011*(pane-.5)+.004*(surface.y-8.));
	float fresnel=.135+.566*pow(1.-facing,3.9);
	float shifted=clamp(.39+altitude*.425,.0,1.);
	col=mix(col*(near_axis?.481:.657),vec3(.022,.056,.071),near_axis?.49:.28);
	// Slightly different interior exposure per bay. The thin insulating
	// spandrel stays dark between each floor's visible panes.
	float bay=hash(floor(a*vec2(.317,.25)+vec2(.16,.03)));
	float reveal=smoothstep(.78,.94,fract(a.y*.25+.026));
	float return_light=mix(.72,1.179,bay)*(.79+.363*pane);
	col*=return_light*(.946+.111*shifted-.216*reveal)*vec3(.885,1.081,1.037);
	rough=(near_axis?.091:.146)+pane*.052+.045*overcast;
	metal=near_axis?.257:.139;
	spec=near_axis?.816:.715;
	float highlight=pow(max(0.,dot(ray,key_dir)),238.)*.093;
	glow+=(reflected*fresnel*.368+sky_color*highlight)*(1.-.93*night);
	float lit=smoothstep(.663,.731,hash(floor(a*vec2(.175,.227))));
	float blind=1.-.196*step(.756,fract(a.y*.646));
	glow+=mix(vec3(.019,.041,.066),vec3(.328,.193,.087),lit)*night*(.698+.47*pane)*blind;
}
