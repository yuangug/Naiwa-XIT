// Match the ground receiver by height, avoiding light on upper floors and roofs.
void campus_lamps(vec3 pos,vec3 n,int kind,vec3 albedo,inout vec3 radiance){
	if(n.y>.57 && pos.y<6.5 && kind!=8){
		vec3 glow=textureLod(roof_exposure,clamp(campus_uv(pos),vec2(.0004),vec2(.9996))*vec2(1.,1600./3520.),0.).rgb*1.22;
		glow*=glow;
		float terrain=dot(textureLod(ground_cover,(pos.xz+vec2(640.,416.))*5./vec2(7168.,3712.),0.).rg,vec2(65.28,.255))-27.;
		float land=1.-smoothstep(.35,1.32,abs(pos.y-terrain));
		vec3 bounce=kind==1||kind==15?vec3(3.05,3.32,1.73):vec3(1.04,1.02,.98);
		radiance+=glow*albedo*bounce*land*smoothstep(.142,.83,night);
	}else if(abs(n.y)<.42&&kind!=8&&kind!=3){
		int block=block_id(pos);
		if(block==1||block==2){
			float wash=.121+.19*exp(-abs(pos.y-8.)*.235)+.13*exp(-abs(pos.y-45.)*.359);
			radiance+=vec3(1.,.791,.538)*albedo*wash*night;
			if(block==1&&kind==0&&pos.y>45.&&albedo.r>.38&&albedo.g<.176){
				radiance+=vec3(3.36,.018,.003)*smoothstep(.28,.74,night);
			}
		}
		if(pos.y<9. && block!=0){
			vec3 glow=textureLod(roof_exposure,clamp(campus_uv(pos),vec2(.0004),vec2(.9996))*vec2(1.,1600./3520.),0.).rgb;
			radiance+=glow*glow*albedo*max(.0,1.-abs(pos.y-2.)*.137)*night*.48;
		}
	}
}
