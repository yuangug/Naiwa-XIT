extends RefCounted
# Phase one is about trajectories. Here the player interacts directly with
# bindings, time, the reflective shell, the stolen fire, gravity and the eye.
const Relics=preload("res://lotus_battle/relics.gd")
const TITLE=["玄铁缚身","开眼止息","玄镜反噬","三魄离身","倒悬天秤","三相诡瞳","叩心三响","吞星归墟"]
const WORDS=[["held","forbid"],["more","skill"],["deride","more"],["vow","forbid"],["gaze","advance"],["advance","deride"],["toll","tidal"],["inferno","forbid"]]
const END=[5.047,5.693,5.582,5.967,5.917,6.424,6.068,6.261]
const BEATS=[1.614,3.281,4.948]
const X=Vector3.RIGHT
const UP=Vector3.UP
const Z=Vector3.BACK
const HOT=Color(1.,.094,.013)
const AMBER=Color(1.,.518,.081)
const GOLD=Color(1.,.856,.549)
const MOON=Color(.063,1.,.811)
const LILAC=Color(.812,.349,1.)
const RELEASE=2.739
const RETURN=5.114
const WINDOW=.268
var e
var b
var fx
var sun
var music
var art=Relics.new()
var index=-1
var fired={}
var counts=[0,0,0]
var here=Z*12.
var start_at=Z*12.
var time=.0
var cycle=0
var sign0=1.
var angle=.0
var base=.0
var flash=.0
var lean=Vector3.ZERO
var size_now=1.
var position_now=Vector3.ZERO
var heat=.0
var speech=""
var last_word=""
var hint=""
var button=""
var warning=.0
var goal=Z*12.
var leap=false
var tint=MOON
var prompt=""
var feedback=""
var fb_age=-100.
var fb_tint=MOON
var action_total=0
var action_done=0
var action_missed=0
var bind=-1
var caught=[Vector3.ZERO,Vector3.ZERO]
var fracture=[-90.,-90.]
var held=[false,false]
var gaze=.0
var order=0
var distance=.0
var previous=Z
var reflect=0
var cracks=0
var recoil=-99.
var collecting=[]
var capture=[-20.,-20.,-20.]
var release_pos=Vector3.ZERO
var lifted=false
var deployed=false
var fall_speed=.0
var high_point=0.
var aim=1
var split=0.
var real=1
var evidence=0
var fake_hits=0
var bad_at=[-10.,-10.]
var last_guard=-10.
var last_press=-10.
var parries=[false,false,false]
var drag=.0
var total_drag=.0
var peak_drag=.0
var wink=.0
var jump_out=false
var delta=.0
func configure(ref):
	e=ref;b=e.b;fx=e.fx;sun=e.sun;music=e.music
	e.add_child(art);art.configure(ref)
func reset():
	unpaint()
	time=0.;index=-1;fired.clear()
	speech="";hint="";warning=0.;flash=0.;button="";prompt="";feedback="";fb_age=-100.
	lean=Vector3.ZERO;size_now=1.;position_now=Vector3.ZERO;counts=[0,0,0]
	goal=Z*12.;leap=false
	action_total=0;action_done=0;action_missed=0
	bind=-1;caught.fill(Vector3.ZERO);fracture.fill(-90.);held.fill(false)
	gaze=.0;order=0;distance=.0
	reflect=0;cracks=0;recoil=-99.
	collecting.clear();capture.fill(-20.);release_pos=Vector3.ZERO
	lifted=false;deployed=false;fall_speed=.0;high_point=.0
	split=.0;aim=1;real=1;evidence=0;fake_hits=0;bad_at.fill(-10.)
	last_guard=-10.;last_press=-10.;parries.fill(false)
	drag=.0;total_drag=.0;peak_drag=.0;wink=.0
func unpaint():
	art.reset()
func begin(i,pass_no):
	reset();index=i;cycle=pass_no
	sign0=1. if cycle%2==0 else -1.
	here=b.to_local(b.hero.position);start_at=flat(here);previous=here
	base=atan2(here.x,here.z);angle=base
	goal=start_at
	action_total=[2,4,1,3,1,1,3,1][i]
	speech=WORDS[i][cycle%2]
	if speech==last_word:speech=WORDS[i][1-cycle%2]
	last_word=speech
	if not b.net.is_seeking:music.say(speech)
	if not b.net.is_seeking:music.play("ratchet",-10.66,1.28+.046*i)
	if i==3:
		for k in 3:
			var u=[-.282,.066,.438][k]*sign0
			collecting.append(direction(base+u)*[10.12,13.121,9.84][k])
	if i==5:
		if b.net.shared:base=.0
		real=((cycle+2)%3) if b.scripted or b.selected>=0 else e.deck.rng.randi_range(0,2)
		b.audit("three_eyes",[real,aim])
func sat(t):return clampf(t,.0,1.)
func band(t,a,v,w,d):return smoothstep(a,v,t)*(1.-smoothstep(w,d,t))
func flat(v):return Vector3(v.x,0.,v.z)
func direction(a):return Vector3(sin(a),.0,cos(a))
func cue(tag,at):
	if time+.00001<at or fired.has(tag):return false
	fired[tag]=true;return true
func emit(tag,at,key,db,speed=1.):
	if cue(tag,at):music.play(key,db,speed)
func note(s,good=true):
	fb_age=time;feedback=s;fb_tint=MOON if good else HOT
func judge(k,hit,damage,win,miss):
	if fired.has(k) or b.ended:return
	fired[k]=true
	var old=b.life
	if hit:
		counts[0]+=1;action_missed+=1
		b.hurt(damage)
		note(miss,false)
	else:
		counts[1]+=1;action_done+=1
		b.dodge_time=b.clock;note(win)
	b.audit("ember_judge",[index,k,old-b.life,not hit,snappedf(time,.001),b.life])
func tell(key,s,t,progress,tone=MOON):
	button=key;prompt=s;hint=t;warning=sat(progress);tint=tone
func impulse(pos,strength,key="forge",speed=1.,color=AMBER):
	fx.explode(pos,color,strength,int(31*strength))
	fx.pulse(pos,color,strength)
	music.play(key,-5.171+minf(2.4,strength),speed)
	b.tremor(.107*strength,.209+.055*strength)
	if pos.y<1.2:b.splash(pos,strength)
func prepare(t,actor):
	here=actor;delta=maxf(.0,t-time);time=t
	angle=atan2(here.x,here.z)
	heat=.0;flash=.0;warning=.0
	position_now=e.idle(e.age)
	lean=Vector3.ZERO;size_now=1.;leap=false
	match index:
		0:chains()
		1:stillness()
		2:bronze()
		3:souls()
		4:levitation()
		5:mirages()
		6:chord()
		7:abyss()
	previous=actor
	var relax=1.-smoothstep(END[index]-.121,END[index]+.319,t)
	size_now=lerpf(1.,size_now,relax)
	position_now=e.idle(e.age).lerp(position_now,relax)
	lean*=relax
	art.twins(self)
	return sat(heat)*relax
func draw():
	art.clean_draw()
	match index:
		0:draw_chains()
		1:draw_eyes()
		2:draw_bronze()
		3:draw_souls()
		4:draw_gravity()
		5:draw_twins()
		6:draw_chord()
		7:draw_abyss()
func gravity():
	if index!=7:return .0
	return (4.13+2.725*smoothstep(1.38,4.49,time))*band(time,.417,1.587,4.604,5.268)
func can_break():
	return index==0 and bind>=0 and held[bind] and not b.ended
func dodge_landed():
	if not can_break():return
	fracture[bind]=time
	held[bind]=false
	caught[bind]=here+UP*.863
	impulse(caught[bind],.914,"snap",1.036,MOON)
	music.play("chains",-5.384,1.356)
	judge(bind,false,0,"锁链已断","")
func picking():
	return index==5 and time>.747 and time<5.271 and not b.ended
func switch_lock(dir):
	if not picking():return false
	aim=posmod(aim+dir,3)
	music.play("pawl",-6.42,1.247)
	b.audit("switch",[aim,real,snappedf(time,.01)])
	return true
func target():
	if picking() and aim!=real:
		var id=aim if aim<real else aim-1
		return art.shapes[id]
	return b.core_body
func fake_impact(idx,spot):
	if not picking():return
	var p=b.to_local(spot)
	fx.explode(p,LILAC,.841,13)
	bad_at[idx]=time;fake_hits+=1
	if fake_hits%3==1:
		music.play("shiver",-5.673,1.344)
		note("横瞳是假身",false)
	b.audit("decoy",[idx,aim,real])
func parry():
	if index!=6 or b.ended or time>=5.411:return false
	if time-last_press<.328:return true
	last_press=time
	for j in 3:
		if absf(time-BEATS[j])<=WINDOW and not fired.has(j):
			last_guard=time;parries[j]=true
			judge(j,false,0,"格挡成功","")
			impulse(here+UP*1.117,.864,"ivory",1.29,MOON)
			music.play("snap",-4.95,1.31-.126*j)
			b.audit("parry",[j,snappedf(time-BEATS[j],.001)])
			return true
	music.play("bolt",-11.,1.164);note("再等一拍",false)
	return true
func reflecting():return index==2 and time>=.813 and time<2.89
func incoming(v,point):
	if reflecting():
		reflect+=1;recoil=time
		var spot=here+UP*.95
		fx.explode(point,AMBER,.621,14)
		music.play("ivory",-5.886,1.06+.031*(reflect%4))
		if reflect%5==1:
			b.hurt(9)
			impulse(spot,.755,"shiver",1.25,HOT)
		note("伤害被镜面反弹",false)
		b.audit("reflect",[reflect,b.life,b.hp])
		return 0
	if index==2 and time>=2.89 and time<=5.072:
		cracks+=1
		if cracks==4:
			judge(0,false,0,"镜面破碎","")
			impulse(point,1.3,"basalt",1.325,MOON)
		return v
	if picking():
		evidence+=1
		if feedback=="横瞳是假身":fb_age=-100.
		if evidence==4:
			judge(0,false,0,"真身已破","")
			impulse(point,1.124,"basalt",1.273,MOON)
		return v
	return v
# Called before the actual CharacterBody tick. Ascend, drop and glider
# braking affect the normal player body. Ground collision still ends flight.
func apply_controls(m,auto,space,dt):
	if index<0 or b.ended:return
	if auto:
		if can_break() and time-2.365*bind>1.347:
			var side=UP.cross(direction(base))*sign0*(1. if bind==0 else -1.)
			e.dodge(b.global_basis*side)
		if picking() and time>1.861 and aim!=real:switch_lock(1 if real>aim else -1)
		if index==6:
			for i in 3:
				if not fired.has(i) and time>=BEATS[i]-.056 and time<BEATS[i]+.091:parry()
		if index==7 and time>.726 and time<5.35:
			m.x=.0;m.z=-1.;m.view=b.hero.yaw_to(b.global_basis*(-direction(angle)));m.fast=true
	if picking() and auto:m.x=.0
	if index==0 and can_break():
		m.x*=.276;m.z*=.276
	if index!=4 or time<.442 or time>5.631:return
	m.jump=false
	var hero=b.hero
	if time<RELEASE:
		# Start through walk()'s own take-off path so its grounded brake
		# cannot cancel the upward impulse during the first physics frame.
		if hero.grounded or hero.is_on_floor():
			m.jump=true;hero.velocity.y=0.;lifted=true
			return
		lifted=true;hero.grounded=false
		var r=sat((time-.437)/1.531)
		var target_y=.611+6.229*smoothstep(.0,1.,r)+.247*sin(r*PI*1.92)
		hero.velocity.y=clampf((target_y-b.to_local(hero.position).y)*18.,-4.,9.65)+18.2*dt
		m.x*=.291;m.z*=.291
	elif lifted:
		if (auto and time>=RELEASE+.16) or (not auto and space):deployed=true
		if deployed:
			hero.velocity.y=move_toward(hero.velocity.y,-3.13,dt*67.)+18.2*dt
			art.wing(true)
		else:hero.velocity.y=maxf(-24.,hero.velocity.y-24.92*dt)
		fall_speed=minf(.0,hero.velocity.y-18.2*dt)
func windup():
	if index==2 and time>.416 and time<2.844:return false
	if index==5 and (time<.871 or (picking() and aim!=real)):return false
	if index==4 and time>1.936 and time<3.732:return false
	return true
# I. Chained to four moving shackles. Escape requires a dash after the jaws close.
func chains():
	var k=mini(1,int(time/2.365))
	var u=time-2.365*k
	bind=k
	heat=band(u,.089,1.92,2.016,2.354)
	lean=Vector3(sin(PI*heat),-.147*heat,.196*sign0*(1.-k*2.)*heat)
	position_now.y+=.678*heat
	goal=start_at if time<1.4 or time>3.717 else start_at+UP.cross(direction(base))*3.624*sign0
	emit(30+k,k*2.365+.061,"chains",-4.671,1.278)
	if cue(2+k,k*2.365+.737):
		caught[k]=here+UP*.886;held[k]=true
		music.play("lock",-1.719,.956)
		b.tremor(.07,.18)
		fx.explode(caught[k],AMBER,.661,15)
	if u<.737:
		tell("准备","等锁扣闭合","锁链正在合拢",u/.737,AMBER)
	elif held[k]:
		tell("右键 / Q","闪身断锁","被缚时移速降低",(u-.737)/1.223,HOT)
	elif fired.has(k):
		tell("左键","抓紧反击","锁链散落",.0)
	if u>=1.96 and not fired.has(k):
		held[k]=false;fracture[k]=time;caught[k]=here+UP*.886
		judge(k,true,19,"","锁链绞紧")
		impulse(caught[k],1.127,"hammer",.937)
	flash=.31*exp(-absf(time-fracture[k])*10.)
func draw_chains():
	var u=time-2.365*bind
	var tension=smoothstep(.018,.74,u)
	var broken=maxf(.0,time-fracture[bind]) if fired.has(bind) else .0
	var alpha=smoothstep(.018,.377,u)*(1.-smoothstep(.013,.406,broken))
	if alpha<.007:return
	var right=sun.facing.x
	var home=here+UP*.919
	if fired.has(bind):home=caught[bind]
	for j in 4:
		var a=TAU*j/4.+PI*.251+.168*b.clock
		var arm=right*cos(a)+sun.facing.y*sin(a)
		var root=sun.center+sun.facing.z*1.026+arm*2.878
		var tip=root.lerp(home+arm*.418,tension)
		art.tether(root,tip,time,alpha,1.-heat,broken,j*.377)
		fx.flare(tip,.464,AMBER,alpha*.87)
	if not fired.has(bind):
		for i in 2:
			var r=.834+.418*(1.-heat)
			fx.arc(home+UP*(i-.5)*.496,X,Z,r,time*3.4+PI*i,TAU,.074,HOT,alpha*tension,42,false)
# II. Closed eye: travel. Open eye: stop. Horizontal distance, never input
# state or frame count, is measured; natural braking has a grace period.
func stillness():
	var i=mini(3,int(time/1.357))
	var u=time-i*1.357
	if i!=order:
		order=i;distance=.0
	var watch=i%2==1
	if not watch or u>.262:distance+=flat(here-previous).length()
	if i==0:goal=direction(base-.325*sign0)*11.83
	if i==2:goal=direction(base+.357*sign0)*11.83
	var fraction=sat(u/1.249)
	var open=band(u,-.099,.18,1.284,1.386)
	gaze=open if watch else .0
	if time>5.25:gaze=maxf(gaze,smoothstep(5.251,5.651,time))
	if time<.171:gaze=1.-smoothstep(.0,.171,time)
	sun.face_ink.set_shader_parameter("eyelid",gaze)
	heat=.816*gaze
	lean.z=.228*sin(time*2.295)*band(time,.0,.845,4.64,5.55)
	size_now+=gaze*.142
	emit(i+20,1.357*i+.024,"snap" if watch else "orbit",-4.963,1.061 if watch else 1.39)
	if watch:
		tell("停","张眼，松开方向键","可以继续攻击",fraction,HOT)
	else:
		tell("WASD","闭眼，移动三米","已移动 %.1f 米"%minf(3.,distance),distance/3.)
	if u>1.239 and not fired.has(i):
		var error=distance>.719 if watch else distance<3.
		judge(i,error,11,"凝视解除" if watch else "移步成功","惊动魔瞳" if watch else "停留过久")
		b.audit("watch",[i,watch,snappedf(distance,.01)])
		if error:impulse(here+UP*.761,.83,"lock",.788,HOT)
		else:music.play("rim",-8.271,1.44-.091*i)
func draw_eyes():
	var z=band(time,.0,.396,5.226,5.616)
	var clr=MOON.lerp(HOT,gaze)
	for side in [-1.,1.]:
		var p=position_now+sun.facing.x*side*(7.66-.613*gaze)+UP*(.419*cos(time*3.28)+.339*side)
		var frame=sun.facing*Basis(UP,-side*.184)
		art.veil(4 if side<0. else 5,p,frame,2.496,z,b.clock,gaze,.0)
		fx.flare(p,2.711,clr,z*.37,.188)
		var arc=sin(PI*sat((time-order*1.357)/1.357))
		fx.arc(p,frame.x,frame.y,1.943,side*time,arc*TAU,.074,clr,z,55)
	var center=here+UP*1.271
	for side in [-1.,1.]:
		var x=sun.facing.x*side
		var p=center+x*1.29
		fx.ray(p-UP*.322,p+UP*.322,.121,clr,gaze)
		for i in 2:
			var tip=p+x*(.158+.477*i)
			fx.ribbon([tip+UP*.286,tip+x*.311,tip-UP*.286],.089,MOON,z*(1.-gaze),false)
# III. All shots hitting a closed mirror are intercepted before the core
# changes HP or armour. Use the opening to crack four facets in succession.
func bronze():
	var shell=band(time,.217,.803,2.849,2.961)
	heat=.162+.838*shell
	lean.x=TAU*smoothstep(.0,2.278,time)
	position_now.y+=.678*shell
	flash=exp(-maxf(.0,time-recoil)*9.748)*.428
	emit("call",.087,"sleeve",-3.87,.755)
	emit("blocking",.728,"snap",-2.341,.879)
	if time<2.89:
		tell("松开左键","铜镜将反弹攻击" if time<.813 else "铜镜反伤，停止射击","已反弹 %d 发"%reflect,time/2.89,HOT)
	else:
		tell("按住左键","击碎镜心","命中 %d / 4"%mini(cracks,4),cracks/4.)
		if cue("detach",2.89):
			impulse(position_now+sun.facing.z*2.611,1.47,"shiver",.84,MOON)
			music.play("basalt",-4.28,1.862)
		if time>5.072 and not fired.has(0):
			judge(0,true,21,"","铜镜复原")
			impulse(here+UP*.747,1.165,"chord",1.243)
func draw_bronze():
	var p=position_now+sun.facing.z*2.863
	var shell=band(time,.0,.756,2.869,2.963)
	art.veil(0,p,sun.facing,4.566*shell,shell,b.clock,heat,flash*2.)
	if time>=2.89:art.fragments(p,sun.facing,time-2.89,1.)
	for j in 8:
		var a=TAU*j/8.+.136*b.clock
		var spoke=sun.facing*Vector3(cos(a),sin(a),.0)
		var axis=p+spoke*4.018
		fx.flare(axis,.622,AMBER,shell*.731)
	if time-recoil<.556:
		fx.flare(here+UP*.928,1.497,HOT,flash,.782)
		var dt=time-recoil
		art.veil(2,here+UP*.864,sun.facing,1.671,flash*1.47,time,.0,dt)
# IV. Three stolen soul flames are independent collectibles. Their trail
# leads back to the hero if caught, or into the core if left uncollected.
func souls():
	var t=time
	var f=band(t,.0,.768,4.887,5.786)
	heat=f*.807;size_now+=.096*f
	lean=Vector3(-1.818*f,-.046*f,.094*sin(t*2.9))
	position_now.y+=.892*f
	if cue("pull",.173):
		emit("pullfx",.0,"vacuum",-4.417,1.66)
		release_pos=here+UP*.929
		fx.explode(release_pos,LILAC,.898,26)
	if t<.173:release_pos=here+UP*.929
	var available=-1
	for j in 3:
		if fired.has(j):continue
		if not b.net.dead and t>.691 and t<RETURN and flat(here-collecting[j]).length()<1.399:
			capture[j]=t
			judge(j,false,0,"取回魂火","")
			var old=b.life
			b.life=mini(100,b.life+3)
			impulse(here+UP*.88,.667,"rim",1.091+.171*j,MOON)
			b.audit("collect",[j,b.life-old,snappedf(t,.01)])
		elif available<0:available=j
	if available>=0:goal=collecting[available]
	if cue("theft",RETURN):
		var missing=3-action_done
		if missing>0:
			var loss=missing*9
			var healed=mini(e.MAXIMUM-b.hp,132*missing)
			if not b.net.shared:b.hp+=healed
			elif not b.net.dead and not b.net.is_seeking:b.net.lost_sparks+=missing
			judge(9,true,loss,"","魔丸吞噬了 %d 枚魂火"%missing)
			action_missed=missing
			b.audit("siphon",[missing,loss,healed])
			music.play("vacuum",-4.912,1.977)
		else:music.play("clutch",-6.15,1.124)
	if action_done<3:tell("Shift + 方向","跑近青色魂火","取回 %d / 3 · 漏掉会被吸血"%action_done,t/RETURN,MOON if t<3.847 else AMBER)
	else:tell("左键","魂火已全部取回","每枚恢复 3 点生命",1.)
func draw_souls():
	for j in 3:
		var end=collecting[j]+UP*(1.214+.17*cos(time*4.631+j*.873))
		var k=smoothstep(.144,.843,time)
		var dest=release_pos.lerp(end,k)+UP*2.29*sin(k*PI)
		var was=capture[j]>-1.
		var f=smoothstep(capture[j],capture[j]+.446,time) if was else smoothstep(RETURN,5.859,time)
		var target=here+UP*.882 if was else position_now
		var spot=dest.lerp(target,f)+UP*(sin(f*PI)*(1.04 if was else 2.714))
		var alpha=smoothstep(.09,.322,time)*(1.-f)
		art.jewel(j,spot,b.clock,alpha)
		if alpha<.018:continue
		var pts=[]
		for n in 17:
			var u=n/16.
			var current=position_now.lerp(spot,u)+UP*sin(u*PI)*(.816+.781*cos(time*3.+j*2.+u*4.21))
			pts.append(current)
		fx.ribbon(pts,.049,LILAC,alpha*.564,false)
# V. Lift the existing player body, invert the force, then use the actual
# campus glider model as an air brake. Damage is based on landing velocity.
func levitation():
	var t=time
	high_point=maxf(high_point,here.y)
	heat=band(t,.0,1.966,RELEASE,3.662)
	lean.z=.341*sin(PI*heat)
	position_now.y+=1.873*heat
	position_now-=direction(base)*.773*heat
	goal=direction(base+.148)*11.61
	emit("flip",.16,"vacuum",-3.55,1.166)
	emit("hang",1.887,"pawls",-5.8,.845)
	if cue("invert",RELEASE):
		b.tremor(.083,.261)
		music.play("sweep",-4.842,.953)
	if deployed and cue("wings",.0):
		impulse(here+UP*.624,.673,"sleeve",1.187,MOON)
		music.play("vapor",-8.68,1.548)
	if not fired.has(0) and t>RELEASE+.146 and (b.hero.grounded or t>5.521):
		var collision=fall_speed<-6.997 or not deployed
		lifted=false;art.wing(false)
		judge(0,collision,27,"平稳着陆","重坠受伤")
		impulse(here+UP*.164,1.786 if collision else .722,"meteor" if collision else "vapor",.96 if collision else 1.367,AMBER if collision else MOON)
		b.audit("landing",[deployed,snappedf(high_point,.01),snappedf(fall_speed,.01),b.hero.grounded])
	if not fired.has(0):
		tell("空格","下落时展开滑翔翼" if not deployed else "滑翔翼缓降中","离地 %.1f 米"%maxf(.0,here.y-.15),sat(t/RELEASE) if not deployed else sat(here.y/6.84),MOON if deployed else GOLD)
	else:tell("左键","着陆后还击","重力已经恢复",1.)
func draw_gravity():
	var t=time
	var p=Vector3(here.x,.316,here.z)
	var f=band(time,.116,.621,2.882,4.28)
	art.stones(p,base,t,f,false)
	if f>.002:
		for j in 9:
			var stream=[]
			for n in 17:
				var u=float(n)/16.
				var a0=TAU*j/9.+1.922*t+.436*sin(t)+u*1.764
				var d=direction(a0)
				var v=fposmod(u*.64+t*(.534 if t<RELEASE else -1.156)+j*.419,1.)
				stream.append(p+d*(1.536+.722*u)+UP*7.916*v)
			for n in 16:
				if absf(stream[n].y-stream[n+1].y)<1.33:
					fx.ray(stream[n],stream[n+1],.077,MOON if deployed else AMBER,f*.62)
	if art.is_wing:
		for side in [-1.,1.]:
			var v=b.global_basis.inverse()*b.hero.global_basis.x*side
			var a=here+v*.396+UP*.655
			fx.ray(a,a+UP*1.44,.118,MOON,.816)
			fx.flare(a,.422,GOLD,.66)
# VI. All three bodies have their own colliders. Aiming selects a world
# position. Only collision with the upright iris damages the actual boss.
func slot_position(j):
	var k=split
	var side=(j-1.)
	var c0=e.idle(e.age)
	var r=UP.cross(direction(base))
	return c0+r*(7.37*k*side)+direction(base)*k*(1.686*absf(side)) +UP*(.403*k*cos(time*3.777+side*2.269))
func mirages():
	var t=time
	split=band(t,.0,.831,5.367,6.277)
	position_now=slot_position(real)
	size_now=1.-.367*split
	heat=.387*split
	lean.z=.115*sin(t*4.113)*split
	goal=direction(base)*11.617
	emit("split",.073,"shiver",-5.58,.774)
	emit("spirit",.399,"orbit",-5.28,1.26)
	if t>=5.272 and not fired.has(0):
		judge(0,true,22,"","分身合击")
		impulse(here+UP*.714,1.178,"chord",.97,LILAC)
	if cue("return",5.407):
		music.play("vacuum",-7.02,1.871)
		b.audit("identification",[real,evidence,fake_hits])
	hint="命中 %d / 4    假身 %d"%[mini(evidence,4),fake_hits]
	if t<.747:tell("找竖瞳","辨认真身","横瞳是假身",sat(t/.747),GOLD)
	elif picking():
		tell("左键","瞄准金色竖瞳",hint,evidence/4.,MOON if evidence>=4 else GOLD)
	else:tell("左键","三相归一","对准竖瞳",1.)
func draw_twins():
	var alpha=split*(1.-smoothstep(4.866,5.836,time))
	if alpha<.019:return
	for j in 3:
		var p=slot_position(j)
		var reticle=2.58+.37*sin(time*2.+j)
		if b.demo and j==aim and picking():
			var x=sun.facing.x
			for q in 4:
				var a=PI*.5*q+time*.778
				fx.arc(p+sun.facing.z*1.64,x,UP,reticle,a,.666,.117,MOON,alpha,17)
		if j==real:continue
		var to=slot_position(real)
		var control=p.lerp(to,.5)+UP*2.913
		var ls=[]
		for q in 21:
			var v=q/20.
			ls.append(p.lerp(control,v).lerp(control.lerp(to,v),v))
		fx.ribbon(ls,.072,LILAC,.635*alpha,false)
# VII. Three drum strokes. This action braces a stationary shield instead of
# moving the player. A held button cannot count as three independent parries.
func chord():
	var j=mini(2,int(maxf(.0,time-.421)/1.667))
	var t=time-BEATS[j]
	warning=sat((t+1.176)/1.176)
	heat=band(t,-1.264,-.064,.057,.447)
	flash=.532*exp(-absf(t)*10.681)
	var success=parries[j]
	lean.x=(.411*sin(warning*PI)+.221*flash)*(1. if j%2==0 else -1.)
	size_now+=.077*heat-.066*flash
	position_now.y-=.472*flash
	for k in 3:
		emit(k+10,BEATS[k]-.881,"pawl",-5.09,1.192)
		emit(k+20,BEATS[k]-.484,"pawl",-4.922,1.421)
		if cue(30+k,BEATS[k]):
			b.tremor(.122,.242)
			music.play("hammer",-2.823,1.093-.057*k)
			music.play("chord",-5.619,1.27-.106*k)
		if time>BEATS[k]+WINDOW and not fired.has(k):
			judge(k,true,15,"","未格挡")
			impulse(here+UP,1.066,"impact",1.22,HOT)
	if t<-.246:tell("右键 / Q","等金环合拢","第 %d 响 · 格挡 %d / 3"%[j+1,action_done],warning,AMBER)
	elif absf(t)<=WINDOW and not success:tell("右键 / Q","现在格挡","每一响都要重新按",1.)
	else:tell("右键 / Q","格挡成功" if success else "注意鼓点","格挡 %d / 3"%action_done,.0,MOON if success else GOLD)
func draw_chord():
	var pulse=exp(-maxf(.0,time-last_guard)*4.053)
	var on=band(time,.04,.591,5.229,5.774)
	var eye=position_now+sun.facing.z*2.073
	art.veil(3,eye,sun.facing,5.243,on,time,warning,.268*pulse)
	var shield=here+UP*1.083
	art.veil(2,shield+.067*sun.facing.z,sun.facing,2.428,pulse,time,0.,pulse)
	if pulse>.021:
		for j in 2:
			fx.arc(shield,sun.facing.x,sun.facing.y,1.77+j*.413,time*(j+1.),4.718,.111,MOON,pulse,44)
	var k=mini(2,int(maxf(.0,time-.421)/1.667))
	var u=time-BEATS[k]
	if absf(u)<.429:
		var r=1.686+absf(u)*6.19
		for j in 7:
			var v=direction(TAU*j/7.+.926*time)
			var p=here+v*r+UP*.871
			fx.flare(p,.673,MOON if parries[k] else HOT,(1.-absf(u)/.429),1.418)
# VIII. Continuous radial acceleration pulls the real player body inward.
# There is no safe sector or single escape gate. Counter the force anywhere.
func abyss():
	var t=time
	var d=flat(here).length()
	var f=band(t,.081,3.687,4.703,5.781)
	heat=f
	lean.x=TAU*(smoothstep(.0,4.764,t)-smoothstep(4.764,6.189,t))
	position_now.y+=1.068*f
	size_now+=.128*f
	goal=direction(base)*12.991
	sun.face_ink.set_shader_parameter("eclipse",f)
	emit("spiral",.234,"vacuum",-3.21,.629)
	emit("wind",1.928,"orbit",-4.73,.628)
	emit("peak",3.881,"chains",-4.97,1.086)
	if t>.73 and t<5.101:
		if d<7.996:
			drag+=delta;total_drag+=delta
		else:drag=maxf(.0,drag-delta*.312)
		peak_drag=maxf(peak_drag,drag)
	if drag>.411 and not fired.has(0):
		judge(0,true,27,"","被吞星吸入")
		impulse(here+UP*.471,1.673,"meteor",.825)
	if cue("collapse",5.163):
		judge(0,false,0,"挣脱引力","")
		b.audit("singularity",[snappedf(peak_drag,.01),snappedf(total_drag,.01),snappedf(d,.01)])
		impulse(position_now,1.887,"forge",1.62)
		b.splash(Vector3.ZERO,2.37)
		music.play("vapor",-5.82,.966)
	flash=.661*exp(-absf(t-5.17)*8.62)
	if t<5.161:
		tell("Shift + S","面对魔丸，向后疾退","离池心 %.1f 米 · 保持在 8 米外"%d,gravity()/6.86,HOT if d<9.656 else MOON)
	else:tell("左键","引力消散","攻击竖瞳",.0)
func draw_abyss():
	var t=time
	var f=band(t,.071,1.357,4.859,5.786)
	var origin=position_now+sun.facing.z*3.358
	art.veil(1,origin,sun.facing,8.793*f,f,b.clock,heat,flash)
	art.stones(position_now,base,t,f,true)
	var right=UP.cross(direction(angle))
	for i in 18:
		var v=(t*(.528+.315*heat)+i*.295)
		var a=TAU*i/18.+t*.726
		var points=[]
		for k in 16:
			var u=sat(fposmod(v,.899)+.141*k/15.)
			var z=direction(a+.884*u+1.91*u*u)
			var p=position_now+z*(15.69-12.386*u)-UP*(position_now.y-.34)*(1.-pow(u,2.383))
			points.append(p)
		fx.ribbon(points,.172,HOT,f*.88)
		fx.ribbon(points,.063,GOLD,f*.927)
	if t<5.146:
		for j in 5:
			var p=here+UP*(.226+.289*j)+right*(.277*sin(j*4.41))
			var q=p-direction(angle)*(.517+1.887*f)+UP*.143
			fx.ray(p,q,.057,MOON if flat(here).length()>9.566 else AMBER,f)
	if flash>.01:
		fx.flare(position_now,10.17,GOLD,flash,.085)
