shader_type sky;
// Linear sky-only HDR panoramas. The same azimuth and elevation drive the shadow map.
uniform sampler2D skydome : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith:source_color=vec3(.14,.327,.633);
uniform vec3 horizon:source_color=vec3(.82,.895,.921);
uniform vec3 sun_tint:source_color=vec3(1.,.942,.813);
uniform vec3 sun_dir=vec3(.672,.631,-.392);
uniform float gray=0.;
uniform float night=0.;
uniform vec4 sky_grade=vec4(.595,.0,1.5,.0);
void sky(){
	vec3 d=normalize(EYEDIR);
	float altitude=asin(clamp(d.y,-1.,1.));
	float longitude=atan(d.z,d.x)-atan(sun_dir.z,sun_dir.x);
	float top=max(altitude,.0);
	// Put the low sun 6 degrees above the horizon. Keep the image floor at the horizon.
	float bend=sky_grade.y*smoothstep(.0,.168,top)*(1.-smoothstep(.238,1.57,top));
	vec2 uv=vec2(longitude/TAU+sky_grade.x,.5-(top+bend)/PI);
	vec3 light=textureLod(skydome,uv,AT_CUBEMAP_PASS?2.25:.0).rgb;
	vec3 hdr=light*sky_grade.z;
	if(night>.0){
		float tint=dot(hdr,vec3(.211,.719,.07));
		hdr=mix(hdr,vec3(tint),.644)*vec3(.273,.528,.859);
		hdr+=vec3(.022,.031,.059)*exp(-top*7.9);
		float moon=max(dot(sun_dir,d),.0);
		hdr+=sun_tint*(.166*pow(moon,1446.)+3.2*smoothstep(.999958,.999969,moon));
	}else{
		hdr*=mix(vec3(1.),vec3(1.105,.907,.896),sky_grade.w);
		hdr*=mix(vec3(1.),vec3(.909,.977,.995),gray);
		// Keep the cloud luminance and recover the blue of the clear parts of the HDRI.
		float clear=clamp((hdr.b-hdr.r*.917)/max(.022,hdr.b),.0,1.);
		float air=smoothstep(.018,.384,top);
		float day=(1.-gray)*(1.-sky_grade.w);
		hdr*=mix(vec3(1.),vec3(.349,.701,1.235),day*air*smoothstep(.05,.48,clear));
		hdr*=mix(1.,.796+smoothstep(.65,2.3,hdr.g)*.458,day*air);
		hdr*=mix(vec3(1.),vec3(.76,.891,1.135),sky_grade.w*air);
	}
	// Bound radiance during convolution to avoid speckles. The sun is lit separately.
	float maximum=max(max(hdr.r,hdr.g),hdr.b);
	float ceiling=AT_CUBEMAP_PASS?5.7:12.;
	hdr*=min(1.,ceiling/max(.001,maximum));
	float haze=1.-smoothstep(.0,.093,top);
	vec3 line=horizon*mix(.976,.214,night)*mix(1.,1.147,sky_grade.w);
	vec3 sky=mix(hdr,line,.5*haze);
	vec3 reflected_ground=mix(vec3(.092,.103,.089),vec3(.012,.015,.02),night);
	COLOR=mix(sky,reflected_ground,smoothstep(.0,.164,-d.y));
}
