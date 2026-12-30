shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 local;
varying vec3 geo;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float studio=0.0;

// UV.x chooses the finish. UV.y marks narrow machined bevels.
void vertex(){
	local=VERTEX;
	geo=NORMAL;
}
float sq(float h){return h*h;}
void fragment(){
	vec3 n=abs(geo);
	vec2 uv=n.x>max(n.y,n.z)?local.zy:(n.y>n.z?local.zx:local.yx);
	float code=UV.x;
	float edge=UV.y;
	float lines=texture(grain,uv*vec2(1.5,23.0)).r-.5;
	vec3 g=texture(grain,uv*5.8).rgb-.50;
	float blotch=texture(grain,uv*.52).b-.5;
	float fres=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),4.);
	vec3 base=pow(COLOR.rgb,vec3(2.15));
	vec3 refl=reflect(-VIEW,NORMAL);
	// The narrow highlights are reflections of sky, a long window, and the ground.
	float key=smoothstep(.25,.76,refl.y);
	float strip=exp(-sq((refl.y-.29+refl.x*.22)*13.));
	float rim=exp(-sq((refl.y+.64-refl.x*.13)*17.));
	vec3 light=mix(vec3(.12,.093,.076),vec3(.45,.59,.74),key)+vec3(.82,.93,1.)*strip+vec3(.82,.66,.52)*rim;
	ALBEDO=base;
	ROUGHNESS=.62;
	METALLIC=.04;
	SPECULAR=.38;
	if(code<.5){
		float polished=clamp(.08+edge*.51+g.r*.16+blotch*.2,0.,1.);
		float marking=smoothstep(.115,.40,lines+.05*blotch);
		ALBEDO=mix(base,vec3(.16,.175,.18),polished*.58+marking*.035);
		ALBEDO*=1.+g.r*.12+lines*.08;
		METALLIC=.83;
		SPECULAR=.52;
		ROUGHNESS=clamp(.391+lines*.09+blotch*.094+g.r*.07-edge*.11,.19,.57);
		EMISSION=light*(.017+.046*studio+polished*.097+fres*.073)*(.71+g.r*.12);
		NORMAL=normalize(NORMAL+vec3(g.xy*.027,lines*.031));
	}else if(code<1.5){
		// textured polymer and rubber stay matte
		ROUGHNESS=.72+.10*g.r;
		ALBEDO*=.98+g.r*.19;
		NORMAL=normalize(NORMAL+g*.051);
	}else if(code<2.5){
		float fiber=texture(grain,vec2(uv.x*.49+blotch*.019,uv.y*3.7+blotch*.12)).b;
		float rings=sin(uv.y*527.+fiber*52.+blotch*7.+sin(uv.x*22.));
		ALBEDO=base*(.79+fiber*.4+rings*.067+lines*.23);
		METALLIC=.065;ROUGHNESS=.356+g.r*.076+fiber*.085;
		SPECULAR=.4;EMISSION=light*(.006+.018*fres);
	}else if(code<3.5){
		ALBEDO=mix(vec3(.008,.026,.029),vec3(.034,.081,.143),clamp(fres*1.75+.25*key,0.,1.));
		METALLIC=.42;ROUGHNESS=.113;SPECULAR=.61;
		EMISSION=(vec3(.045,.54,.53)*strip+vec3(.73,.25,.09)*rim)*.44+vec3(.01,.051,.077)*(.42+fres);
	}else if(code<4.5){
		ALBEDO=base*(1.+lines*.10+.072*g.b);
		METALLIC=.48;ROUGHNESS=.43+.08*g.r-.08*edge;
		EMISSION=light*(.014+.05*edge+.012*studio);
	}else{
		ALBEDO=base;EMISSION=base*.39;ROUGHNESS=.36;
	}
}
