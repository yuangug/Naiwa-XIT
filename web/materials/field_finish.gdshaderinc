// All grains are measured in metres. No screen coordinates or animated dirt.
// The red and green noise channels use different spatial frequency bands,
// blue holds grit, alpha holds the vertical runoff pattern.

uniform sampler2D climate : filter_linear_mipmap,repeat_enable;
void settle(int f,vec3 world,vec3 norm,float dist_m,inout vec3 albedo,inout float matte,inout float specular){
	if(surface_quality<1 || dist_m>647.)return;
	bool up=norm.y>.68;
	bool green=(f==4 || f==1 || f==15);
	bool ground=(f==2 || f==7 || f==9 || f==23 || f==24 || f==26);
	bool facade=(f==11 || f==12 || f==13 || f==17 || f==22);
	if(!((up && (green || ground)) || (facade && abs(norm.y)<.432)))return;
	vec2 q=local_clad(world,norm);
	vec4 broad=texture(climate,q*vec2(.0102,.01263));
	vec4 fine=texture(climate,mat2(vec2(.037,.021),vec2(-.021,.037))*q);
	float visibility=1.-smoothstep(384.,647.,dist_m);
	float band=(broad.r-.5)*.79+(fine.r-.5)*.63+(broad.g-.5)*.44;
	float speck=(fine.g-.5)*.63+(fine.b-.5)*.37;
	if(green){
		float yellow=smoothstep(.14,.46,band+speck*.74);
		float cool=smoothstep(.09,.41,-band+speck*.31);
		vec3 hue=mix(vec3(1.),vec3(1.43,1.094,.92),yellow);
		hue=mix(hue,vec3(.712,.872,1.13),cool);
		float top=f==15?.51:1.;
		if(f==4){
			// Exposed sedum greens are warmer at the centre. Parapets and
			// service kerbs hold more moisture. Do not stamp removed geometry.
			float edge=0.;
			if(!open_campus){
				vec2 rq=(lib_plane(world.xz)+vec2(480.,160.))/vec2(1280.,480.);
				edge=1.-texture(roof_exposure,vec2(clamp(rq.x*2.-step(.5,rq.x),.0002,.9998),(1600.+clamp(rq.y,.00027,.99973)*1920.)/3520.))[rq.x<.5?2:3];
			}
			float lay=(q.y+.013*fine.b)*.528;
			float gap=band_aa(lay,-.0225,.045,fwidth(lay))*(1.-smoothstep(50.,205.,dist_m));
			float shade=mix(.5,hash(vec2(floor(q.y*.528),floor(q.x/31.))),key_aa(q*vec2(.0323,.528)));
			albedo*=mix(vec3(1.),vec3(.595,.673,.699),edge*.74);
			albedo*=1.-.12*gap+.075*(shade-.5);
			matte-=.109*edge;
		}
		float variation=band*.368+speck*.53+(broad.b-.5)*.189;
		albedo*=mix(vec3(1.),hue*(1.+variation),visibility*top);
		if(f==15 && albedo.g>albedo.r*1.06)albedo*=vec3(.83,.877,.975);
	}else if(ground){
		if(f==2){
			// Re-coated asphalt, broad faded binder and fine aggregate.
			float aged=smoothstep(-.01,.41,band+fine.b*.092);
			albedo*=mix(vec3(.838,.897,.964),vec3(1.114,1.092,1.053),aged);
			albedo*=1.+.285*speck;
			matte+=.081*(aged-.5);
			specular+=.053*(.5-aged);
		}else{
			float stain=smoothstep(.11,.542,-band-.44*speck);
			albedo*=mix(vec3(1.),vec3(.826,.813,.789),stain*visibility);
			albedo*=1.+(.146*band+.13*speck)*visibility;
			if(f==7 || f==9){
				vec2 tile=q/1.51;
				float cell_contrast=key_aa(tile);
				float joint=grid_aa(tile,vec2(.009));
				float cut=mix(.5,hash(floor(tile)),cell_contrast);
				float w=1.-smoothstep(46.,155.,dist_m);
				albedo*=1.+w*((cut-.5)*.087-.162*joint);
				matte+=w*((cut-.5)*.096+joint*.044);
			}
			matte+=(speck+stain)*.054;
		}
	}else{
		float rain=texture(climate,q*vec2(.016,.011)).a;
		float streak=smoothstep(.516,.925,rain+.09*speck);
		float absorption=1.-.161*streak+.127*band+.092*speck;
		albedo*=mix(1.,absorption,visibility*(f==11?.73:.976));
		matte+=.061*(streak-.21);
	}
	matte=clamp(matte,.119,.963);
}
