// Linear energy and footprint ID are separate fields of the same campus plan.
uniform sampler2D roof_exposure : filter_linear_mipmap,repeat_disable;
vec2 campus_uv(vec3 w){return (w.xz+vec2(640.,416.))/vec2(1280.,800.);}
int block_id(vec3 w){
	vec2 uv=campus_uv(w);
	return int(floor(textureLod(roof_exposure,(floor(uv*vec2(2560.,1600.))+.5)/vec2(2560.,3520.),0.).a*255.+.5));
}
float interval383(float u,float mid,float span){
	return 1.-smoothstep(span-.24,span+.18,abs(u-mid));
}
// Coordinates follow actual facade normals. The sparse bands below are inferred evening
// use patterns, not surveyed room assignments. No pane IDs, time noise or tile lottery.
vec3 interior383(vec3 w,vec3 n,vec3 dir,float facing,float dusk){
	int k=block_id(w);
	vec2 u=vec2(.822144,-.56928), v=vec2(-.56928,-.822144);
	vec2 mid=vec2(-93.129,73.4);
	float bottom=.37, storey=4.71;
	bool tower=(k==1||k==2);
	bool dorm=tower||k==3||k==17;
	if(tower){
		u=vec2(.8122,-.58338);v=vec2(-.58338,-.8122);
		mid=k==1 ? vec2(-459.837,61.831) : (dot(w.xz-vec2(-351.,-14.5),u)<0.?vec2(-381.486,6.951):vec2(-321.024,-35.905));
		bottom=4.71;storey=k==1?3.17:2.96;
	}else if(k==3||k==17){bottom=-.66;storey=3.2;}
	else if(k==7){bottom=.75;storey=4.59;}
	else if(k==8){bottom=.86;storey=4.53;}
	else if(k==11){bottom=-4.1;storey=3.72;}
	else if(k==12){bottom=-4.78;storey=3.88;}
	else if(k==5){bottom=2.4;storey=4.3;}
	else if(k==4){bottom=3.22;storey=4.075;}
	else if(k==13||k==14){bottom=-5.17;storey=4.52;}
	else if(k==15){bottom=-5.36;storey=3.77;}
	vec2 loc=vec2(dot(u,w.xz-mid),dot(v,w.xz-mid));
	bool endwall=abs(dot(n.xz,u))>abs(dot(n.xz,v));
	float x=endwall?loc.y:loc.x;
	float depth=endwall?loc.x:loc.y;
	float seq=(w.y-bottom)/storey;
	float floor_no=floor(seq);
	float h=fract(seq);
	float core=.0;
	float room=.0;
	float warm=.24;
	if(dorm){
		float extent=k==1?40.63:(mid.x< -355.?38.54:28.5);
		if(tower&&!endwall && seq>-.16){
			core=max(interval383(x,.0,1.98),interval383(abs(x),extent-4.66,2.32));
			core*=.86+.14*cos(floor_no*2.);
		}
		// A continuous run of lit bedrooms in occupied wings, with a dim landing every third floor.
		float phase=mod(floor(x/9.)+floor_no*2.+floor_no*floor_no+step(0.,depth)*1.5,9.);
		room=(phase<1.8?.62:(phase>7.3?.308:.015));
		if(seq<.0&&tower)room=.162;
		warm=phase<1.?.48:.219;
	}else if(k==9){
		// Reading rooms along the long side only. Keep most of the library in silhouette.
		float reading=interval383(x,-32.,6.9)+.89*interval383(x,23.,8.3);
		float tiers=(floor_no==1.||floor_no==3.)?.68:.043;
		room=endwall?.019:reading*tiers*(depth<0.?.97:.56);
		core=endwall?interval383(x,2.,6.)*.51:interval383(x,9.1,2.24)*.154;
		if(seq<1.)room=.068+.471*interval383(x,.0,11.);
		if(seq>4.36){core=0.;room=.006;}
		warm=.135;
	}else if(k==4){
		room=(floor_no<2.?.59:.139)*(.87+.1*cos(floor(x/8.)));
		warm=.58;
	}else if(k==6||k==13||k==14){
		room=floor_no==0.?.312:.044;
		core=.427*interval383(mod(x+12.,32.),14.,4.6);
		warm=.71;
	}else if(k!=0){
		float wing=mod(floor_no+floor(x/22.)+float(k),5.);
		room=(wing<1.?.54:(wing>3.?.197:.012));
		core=.421*interval383(mod(x,36.),10.,2.49);
		warm=.316;
	}else{
		room=.019+.126*interval383(mod(x,38.),14.,5.6);
	}
	float beam=smoothstep(.106,.191,h)*(1.-smoothstep(.863,.956,h));
	float proj=dir.y/max(.284,facing);
	float back=h+.381*proj;
	float luminous=smoothstep(.75,.78,back)*(1.-smoothstep(.819,.846,back));
	float val=beam*(.42+.39*h+1.21*luminous+.21*smoothstep(.09,.96,back));
	float opened=smoothstep(.14,.68,dusk);
	vec3 corridor=vec3(.752,.918,1.07)*core*(.78+.916*val)*opened;
	vec3 fixture=mix(vec3(.761,.914,1.),vec3(1.16,.756,.404),warm);
	float schedule=smoothstep(.27+.094*mod(floor_no,3.),.82,dusk);
	return (corridor+fixture*room*val*schedule)*(.316+.684*sqrt(max(.0,facing)))+vec3(.0016,.0043,.0081)*dusk;
}
