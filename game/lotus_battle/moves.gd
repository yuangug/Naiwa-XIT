extends RefCounted
# One motion program for demonstration and play. All distances in metres.
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const FLOOR=.17
const NAMES=["散华追影","双潮掠地","两仪交锋","八卦生门","落莲骤雨","万象归一","逐影莲刃","回轮断浪"]
const HINTS=["红圈锁定后横移","跳过两道低浪","离开交叉的光带","穿过青色缺口","持续移动避开落点","激光追身，按 Shift 横向疾跑","追刃定向后急闪","红带锁定后横向躲闪"]
const LINES=["dart","tide","cross","trap","rain","beam","pursuit","wheel_call"]
const LENGTHS=[6.,6.,6.,6.,6.,6.,8.,8.]
func span():
	return LENGTHS[step] if step>=0 else LENGTHS[0]
var boss
var fx
var garden
var audio
var step=-1
var time=0.
var status={}
var anchors={}
var here:Vector3
var cycle=0
var gap=X
var gap_width=.66
var hit_count=0
var fail_count=0
var payload=0.
var alerts=[]
var meter=0.
var armed=false
var event_budget=0
# This is the neutral walk limit of player.gd. The spot uses horizontal
# metres per physics second, never a turn rate or a render-frame fraction.
const WALK_MPS=3.98
const BEAM_FIRE=3.22
const BEAM_STOP=4.58
const BEAM_RADIUS=2.035
var beam_ground=Vector3.ZERO
var beam_origin=Vector3.ZERO
var beam_tip=Vector3.ZERO
var beam_ready=false
var beam_speed=.0
var beam_elapsed=.0
var beam_gap=.0
var beam_active=false
var beam_bearing=.0
var beam_distance=.0
func steer_beam(actor,dt):
	var ground=Vector3(actor.x,FLOOR,actor.z)
	if not beam_ready:
		beam_ready=true;beam_ground=ground
		beam_bearing=atan2(actor.x,actor.z)
		beam_distance=clampf(plane(actor).length(),9.44,12.72)
	var before=beam_ground
	if time<BEAM_STOP:beam_ground=before.move_toward(ground,WALK_MPS*maxf(0.,dt))
	beam_gap=beam_ground.distance_to(ground)
	beam_speed=beam_ground.distance_to(before)/maxf(.000001,dt)
	beam_elapsed+=dt
	beam_active=time>=BEAM_FIRE and time<BEAM_STOP
	return beam_ground
func configure(ref):
	boss=ref;fx=boss.fx;garden=boss.garden;audio=boss.sound
func reset():
	status.clear();anchors.clear();alerts.clear();pursuit.clear();saw_data.clear()
	beam_ready=false;beam_active=false;beam_speed=.0;beam_elapsed=.0;beam_gap=.0
	beam_origin=Vector3.ZERO;beam_tip=Vector3.ZERO;beam_ground=Vector3.ZERO
	step=-1;time=0.;hit_count=0;fail_count=0;cycle=0;meter=0.;armed=false
	for p in garden.petals:p.track.clear();p.fired=false
# Some callouts fit two different attacks. A shuffled pair should never
# give the impression that the boss has just called the same move twice.
var previous_call=""
static func call_for(index:int,take:int,prior:String)->String:
	var line=LINES[index]+("_b" if take%2 and index<6 else "")
	if index==6 and take%2:line="dart_b"
	if index==7 and take%2:line="rush"
	if take%3==2 and index==2:line="rush"
	if line==prior:
		line=LINES[index]
		if line==prior:
			if index<6:line+="_b"
			else:line="dart_b" if index==6 else "rush"
	return line
func begin(index:int,round_no:int):
	reset()
	step=index;cycle=round_no
	var line=call_for(index,round_no,previous_call if boss.turn>0 else "")
	previous_call=line
	if not boss.net.is_seeking:audio.say(line)
	boss.audit("move",[index,round_no,line])
func once(k,mark):
	if time+.00002>=mark and not status.has(k):
		status[k]=1
		return true
	return false
func cue(k,mark,sample,gain,speed=1.):
	if once(k,mark):audio.play(sample,gain,speed)
func mark(k,at):
	if time>=at and not anchors.has(k):
		anchors[k]=Vector3(here.x,FLOOR,here.z)
	return anchors.get(k,Vector3(here.x,FLOOR,here.z))
static func plane(pt):
	return Vector3(pt.x,0.,pt.z)
static func circle(a):
	return Vector3(cos(a),0.,sin(a))
static func tangent(pt):
	return UP.cross(plane(pt).normalized())
static func f(x):
	return clampf(x,.0,1.)
static func fall(x):
	return f(1.-x)
static func fade(t,a,b,c,d):
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))
static func curve(a,b,c,d,s):
	var v=1.-s
	return a*v*v*v+3.*b*v*v*s+3.*c*v*s*s+d*s*s*s
func charge(index:int,t:float):
	match index:
		0:return .64*pow(sin(clampf(t,0.,4.61)*PI/1.53),2.)
		1:return .71*(fade(t,.08,.86,1.45,1.92)+fade(t,2.22,3.06,3.41,3.94))
		2:return .86*(fade(t,.22,1.52,2.28,2.68)+fade(t,2.66,3.63,4.19,4.69))
		3:return .8*fade(t,0.,1.85,3.88,4.66)
		4:return .67*fade(t,.1,.72,4.54,5.58)
		5:return fade(t,.11,3.15,4.54,5.43)
		6:return fade(t,.073,.661,5.29,6.23)*(.46+.326*sin(t*TAU/.413))
		7:return fade(t,.08,.862,5.68,6.41)*.922
	return .0
func blow(at:Vector3,force:float,tint=Color(1.,.51,.095)):
	fx.explode(at+UP*.06,tint,force,roundi(26*force))
	fx.pulse(at,tint,force)
	boss.tremor(.123*force,.255)
func judge(k,inside,amount):
	if status.has(k):return
	status[k]=1
	if inside:
		hit_count+=1;boss.hurt(amount)
	else:
		fail_count+=1;boss.perfect()
	boss.audit("judge",[step,k,inside,snappedf(time,.001),boss.life])
func place(p,point,axis,face,spin,blend,heat,trace,tint):
	p.fly(Transform3D(garden.orient(axis,face,spin),point),blend,heat,trace)
	if trace>.012:
		var pos=p.pose.origin-p.pose.basis.y*p.half_size*.57
		p.track.append([pos,boss.clock])
		while p.track.size()>2 and p.track[0][1]<boss.clock-.147:p.track.pop_front()
		var line=[]
		for item in p.track:line.append(item[0])
		fx.ribbon(line,.09+.075*heat,tint,trace*.73)
		fx.flare(pos,.178+.123*heat,tint,.73*trace)
	else:
		p.track.clear()
func mark_floor(p:Vector3):
	# The pool is shallow but its surface must not cut into a telegraph.
	if plane(p).length()<6.13:p.y=.858
	return p
func run(now:float,actor:Vector3):
	time=now;here=actor
	meter=0.;armed=false;alerts.clear()
	match step:
		0:darts()
		1:tide()
		2:crosscut()
		3:cage()
		4:rain()
		5:column()
		6:homing()
		7:wheel()
	if step in [0,2,4] and once("recall",5.06):audio.play("return",-14.,1.06+.061*step)
func darts():
	for j in 3:
		var start=j*1.53
		var t=time-start
		if t<.0 or t>2.83:continue
		var target=mark(j,start+.36)
		var base=plane(target).normalized()
		var side=tangent(target)
		var hit=1.57
		var delta=plane(here-target).length()
		cue("lk%d"%j,start+.042,"lock",-9.,1.+j*.08)
		cue("f%d"%j,start+.62,"launch",-4.,1.1-.079*j)
		var windup=f(t/hit)
		var light=fade(t,0.,.22,hit,hit+.31)
		fx.target(target,2.26,light,windup,fade(t,1.47,1.61,1.62,1.81))
		if t<hit:
			meter=windup;armed=true
			alerts.append(target)
		if once("burst%d"%j,start+hit):
			audio.play("impact",-3.2,1.-j*.04)
			blow(target,1.31)
			boss.chimes.contact("ground",target,.949,j)
			judge("d%d"%j,delta<2.26,13)
		for k in 21:
			var p=garden.petals[k*3+j]
			var a=k*2.39996+.411*j
			var delay=(k%7)*.044
			var u=f((t-delay-.37)/(1.17-delay*.64))
			var air=fade(t,.021+delay,.568+delay,1.768+delay,2.615+delay*.41)
			var radius=(.25+sqrt(float(k)/20.)*1.57)
			var edge=side*cos(a)+UP*sin(a)
			var end=target+circle(a)*radius+UP*(p.half_size*.96+.022)
			var origin=p.home.origin
			var rake=garden.center+edge*(4.98+1.36*sin(a*3.))+base*2.02+UP*2.06
			var tip=end+edge*.41+UP*3.65-base*1.19
			var s=f(u*u*(1.244-.244*u))
			var aim=curve(origin,rake,tip,end,s)
			var axis=(rake-origin)*(1.-s)*(1.-s)+(tip-rake)*2.*s*(1.-s)+(end-tip)*s*s
			var turn=smoothstep(1.738+delay,2.67+delay*.41,t)
			var landing=aim+side*sin(turn*PI)*2.39+UP*sin(turn*PI)*2.7
			var heat=fade(t,.055+delay,.638+delay,1.66,2.36)*(.73+.27*cos(a))
			var tail=fade(t,.38+delay,.69+delay,1.58+delay*.3,1.77+delay*.3)
			place(p,landing,axis,base+UP*.51,a+u*2.8,air,heat,tail,fx.GOLD if k%3 else fx.ICE)
func tide():
	var radial=plane(here).length()
	for j in 2:
		var start=j*2.11
		var t=time-start
		if t<0.:continue
		var n=32-j
		var fire=1.116
		var rr=4.+6.87*maxf(.0,t-fire)
		var r=minf(rr,boss.RADIUS+.43)
		var a=(1. if j==0 else -1.)*(1.91*time+j*.22)
		var alpha=fade(t,.12,.87,2.974,3.53)
		var tint=fx.ICE if j==0 else fx.GOLD
		var contact=fire+(radial-4.)/6.87
		cue("charge%d"%j,start+.15,"lock",-9.,.86)
		cue("s%d"%j,start+.79,"sweep",-3.,1.06-.12*j)
		if t<contact:
			meter=f(t/maxf(contact,.41));armed=true
		if t>=fire and rr>=radial-.046:
			judge("l%d"%j,here.y-FLOOR<.65 and rr<=radial+1.02,16)
		if once("foam%d"%j,start+1.152):
			for k in 5:boss.splash(circle(k*TAU/5.+.19)*4.9,.64)
		if once("curtain%d"%j,start+fire+(boss.RADIUS-4.)/6.87):
			for i in 8:
				var impact=circle(a+TAU*i/8.)*boss.RADIUS+UP*.558
				fx.explode(impact,tint,.661,6)
			boss.chimes.contact("ward",circle(a)*boss.RADIUS+UP*.56,.884,j)
		if alpha>.005:
			fx.arc(UP*.377,X,Z,r,.0,TAU,.184,tint,.714*alpha,107,false)
			fx.arc(UP*.233,X,Z,r+.35,.0,TAU,.071,fx.FIRE,.947*alpha,107,false)
			for k in 9:fx.arc(UP*.562,X,Z,r-.22,a+k*TAU/9.,.6,.101,fx.PEARL,.823*alpha,12)
		for k in n:
			var p=garden.petals[k*2+j]
			var phi=a+k*TAU/n
			var dir=circle(phi)
			var pos=dir*r+UP*(.55+.097*sin(7.*phi))
			var lift=smoothstep(2.994,3.663,t)
			pos+=UP*(2.76*sin(PI*lift))
			var aim=UP.cross(dir)*(1. if j==0 else -1.)+dir*.32
			var spread=fade(t,.007+.025*(k%7),1.056,3.018,3.793)
			place(p,pos,aim,UP,.154*cos(phi*5.),spread,alpha*.649,fade(t,.753,1.27,2.843,3.25),tint)
func crosscut():
	for j in 2:
		var t=time-1.96*j
		if t<0. or t>3.99:continue
		var at=mark(j,.67+1.96*j)
		var u=f((t-1.48)/.704)
		var hit=2.181
		var alpha=fade(t,.041,.538,hit+.02,hit+.44)
		var covered=false
		var climb=smoothstep(2.224,3.41,t)
		var forward=plane(at).normalized()
		cue("cross%d"%j,1.96*j+1.465,"slice",-2.6,1.09-.21*j)
		if t<hit:meter=f(t/hit);armed=true
		for side in 2:
			var s=1. if side==0 else -1.
			var dir=forward.rotated(UP,s*.765+(.247 if j else .0))
			var across=UP.cross(dir)
			var tint=fx.GOLD if side==0 else fx.ICE
			covered=covered or (absf(plane(here-at).dot(across))<=1.342 and absf(plane(here-at).dot(dir))<8.24)
			fx.lane(at,dir,1.393,8.33,alpha,f(t/hit))
			var offset=s*(5.38*(1.-u*u))
			var frame=at+across*offset+UP*(.987+3.24*(1.-u*u))
			var a=frame-dir*7.73;var b=frame+dir*7.73
			fx.ray(a,b,.165,tint,fade(t,.86,1.68,hit,hit+.263))
			var count=16 if j==0 or side==0 else 15
			for k in count:
				var p=garden.petals[j*32+side*16+k]
				var axial=k/float(count-1)-.5
				var aim=(-across*s+Vector3.DOWN*.653+dir*(.147*sin(k*.631))).normalized()
				var stagger=absf(axial)*.48
				var blend=fade(t,.05+stagger,1.12+stagger,2.337,3.53+stagger)
				var pt=frame+dir*axial*15.6+UP*.173*sin(axial*15.1+time*4.27)
				pt+=(-across*2.94*s+UP*3.17)*sin(climb*PI)
				place(p,pt,aim,dir,.082*k,blend,alpha*.83,fade(t,.89,1.87,2.28,2.89),tint)
		if once("clash%d"%j,1.96*j+hit):
			blow(at,1.36);audio.play("impact",-3.3,.913+j*.12)
			boss.chimes.contact("cross",at+UP*.953,1.,j)
			judge("x%d"%j,covered,17)
func cage():
	var t=time
	var center=mark(0,.52)
	var dc=plane(here-center)
	var r=6.08*(1.-smoothstep(2.16,4.35,t))
	var alpha=fade(t,.21,1.1,4.1,4.61)
	var lift=fade(t,.63,1.41,3.75,4.31)
	var sign_dir=1. if cycle%2==0 else -1.
	gap=tangent(center).rotated(UP,sign_dir*.154)*sign_dir
	var phi=atan2(gap.z,gap.x)
	var l=phi+gap_width
	var span=TAU-2.*gap_width
	var windup=f(t/4.21)
	var pt=center+UP*.108
	var slip=fade(t,1.9,2.71,3.77,4.34)
	var theta=t*1.64
	cue("g1",.28,"barrier",-6.,1.3)
	cue("g2",1.93,"cage",-3.,1.)
	if t<4.19:meter=windup;armed=true
	if t>2.16 and r<=dc.length()+.32:
		var safe=dc.length()>.985 and gap.dot(dc.normalized())>=cos(gap_width-.073)
		judge("g",not safe and dc.length()<=r+1.15,23)
	if once("g3",4.16):
		boss.chimes.contact("cross",center+UP*.83,.865,2)
		blow(center,1.42,fx.ICE);audio.play("impact",-4.,.84)
	fx.arc(pt,X,Z,r,l,span,.187,fx.FIRE,alpha,94,false)
	fx.arc(pt+UP*.086,X,Z,r-.12,l,span,.061,fx.FIRE,alpha,92,false)
	fx.arc(pt+UP*.095,X,Z,r,phi-gap_width,2.*gap_width,.124,fx.ICE,alpha,27,false)
	for side in 2:
		var tone=fx.ICE if side==0 else fx.GOLD
		var ray=circle(phi+gap_width*(2.*side-1.))
		fx.ray(pt,pt+ray*6.46,.095,fx.ICE,alpha)
		fx.ray(pt+ray*r,pt+ray*r+UP*3.11,.074,fx.PEARL,alpha)
		for band in 3:
			var lane=pt+UP*(.54+band*.68)
			fx.arc(lane,X,Z,r+.032,l+span*.5*side,span*.5,.074,tone,alpha*lift,35,false)
		for j in 4:
			var a=pt+UP*.065+gap*(.97+fposmod(.69*t+.25*j,1.)*5.39)
			var b=a-gap*.389+UP.cross(gap)*(.34*(side*2.-1.))
			fx.ray(b,a,.126,fx.ICE,alpha)
	for i in 63:
		var p=garden.petals[i]
		var layer=floori(i/21.)
		var rel=(i%21)/20.
		var a=l+span*(rel+.021*sin(rel*PI)*cos(theta+layer*PI))
		var dir=circle(a)
		var e=center+dir*(r+layer*.103)+UP*(.84+layer*.822+.152*sin(theta+5.*a))
		var delay=.018*(i%13)
		var blend=fade(t,.162+delay,1.64+delay,4.101,5.52+delay)
		var aim=(-dir*(.73+.614*slip)+UP*(1.02-1.091*slip)+UP.cross(dir)*.19).normalized()
		var fold=smoothstep(4.06,4.92,t)
		e+=UP*4.29*fold+dir*2.41*fold
		place(p,e,aim,UP.cross(dir),.11*sin(a),blend,alpha*(.22+.65*rel),slip,fx.ICE if rel<.5 else fx.GOLD)
func rain():
	for j in 3:
		var start=j*1.435
		var t=time-start
		if t<.0 or t>3.13:continue
		var anchor=mark(j,start+.296)
		var windup=f(t/1.72)
		var fallen=false
		if t<1.72:
			meter=windup;armed=true
		if j==0:cue("rain",.591,"drizzle",-3.5,.812)
		cue("throw%d"%j,start+.81,"launch",-7.,1.29+j*.07)
		var in_range=false
		for n in 7:
			var offset=circle((n-1)*TAU/6.+.617*j+.43)*3.21 if n>0 else Vector3.ZERO
			var target=mark_floor(anchor+offset)
			var delay=.071*(n%3)
			var v=t-delay
			var u=f((v-.826)/.874)
			var color=fx.ICE if n%2 else fx.GOLD
			in_range=in_range or plane(here-target).length()<1.58
			var flare=fade(v,1.552,1.709,1.766,2.06)
			fx.target(target,1.57,fade(v,.005,.32,1.74,2.03),f(v/1.7),flare)
			var peak=target+UP*10.59
			fx.ray(peak,target,.066,color,fade(v,1.228,1.658,1.72,1.821),1.,1.)
			if once("drop%d.%d"%[j,n],start+delay+1.701):
				fx.explode(target+UP*.098,color,1.12,15)
				boss.chimes.contact("ground",target,1. if n==0 else .537,j+n)
				if n==0:
					audio.play("impact",-3.74,1.+j*.076);blow(target,1.)
			for k in 3:
				var p=garden.petals[j*21+n*3+k]
				var arm=circle(k*TAU/3.+j+.93+1.16*u)
				var point=target+arm*.42+UP*(.97*p.half_size+.021+(1.-u*u)*10.83)
				var aim=(Vector3.DOWN+arm*.16).normalized()
				var retreat=smoothstep(1.97,2.731,v)
				point+=UP*(retreat*4.11)+arm*sin(PI*retreat)*2.25
				var blend=fade(v,.027,.865,1.914,2.861)
				place(p,point,aim,arm,.0,blend,.68*fade(v,.28,.95,1.81,2.32),fade(v,.38,.923,1.73,1.95),color)
		if once("rainjudge%d"%j,start+1.74):
			judge("r%d"%j,in_range,11)
func column():
	var ground=steer_beam(here,frame_dt)
	var t=time
	var heart=garden.hub.position
	var forward=(ground-heart).normalized()
	var horizontal=plane(forward).normalized()
	if horizontal.length_squared()<.001:horizontal=Z
	var side=UP.cross(horizontal).normalized()
	var sky=forward.cross(side).normalized()
	var compression=smoothstep(.28,3.243,t)
	var winding=fade(t,.081,.993,4.427,5.382)
	var firing=fade(t,3.172,3.342,4.473,4.94)
	var beam=1.+.063*sin(t*30.)
	# Projected strike, live column and damage segment end at precisely the
	# same world point. Extending a slanted beam past it changes tip speed.
	beam_origin=heart;beam_tip=ground
	var start=ground.lerp(plane(heart)+UP*FLOOR,clampf(1.-5.35/maxf(.1,plane(heart-ground).length()),.0,1.))
	cue("cm",.047,"lock",-6.,.74)
	cue("charge",.67,"charge",-3.,.904)
	cue("fire",3.094,"laser",-1.7,1.094)
	meter=f(t/3.25);armed=t<4.52
	if once("beam_on",BEAM_FIRE):
		blow(ground,1.51);boss.tremor(.116,1.256)
		boss.audit("beam_on",[WALK_MPS,beam_gap,snappedf(t,.001)])
	if once("beam_off",BEAM_STOP):
		boss.audit("beam_off",[WALK_MPS,beam_gap,snappedf(t,.001)])
	if beam_active:
		var near=Geometry3D.get_closest_point_to_segment(here+UP*.714,beam_origin,beam_tip)
		if near.distance_to(here+UP*.714)<BEAM_RADIUS:
			judge("b",true,32)
		if once("drip%d"%floori(t*10.),BEAM_FIRE):fx.explode(ground,fx.GOLD,1.,17)
	if t>=BEAM_STOP:judge("b",false,32)
	var trace=fade(t,.23,.913,4.514,4.853)
	if start.distance_squared_to(ground)>.01:fx.lane((start+ground)*.5,horizontal,BEAM_RADIUS,(ground-start).length()*.5,trace,compression)
	fx.target(ground,BEAM_RADIUS,trace,compression,firing)
	fx.ray(beam_origin,beam_tip,.045+.104*compression,fx.FIRE,trace,1.,1.)
	for j in 3:
		var phase=j*TAU/3.-1.835*t
		fx.arc(heart+forward*(.2+.49*j),side,sky,2.96-.754*j-.942*compression,phase,4.71,.084,fx.GOLD,winding,47)
		var color=[fx.GOLD,fx.PEARL,fx.FIRE][j]
		fx.ray(beam_origin,beam_tip,[2.156,.91,3.146][j]*beam,color,firing*[1.,1.,.26][j],1.,1.)
	fx.flare(heart,2.+compression*1.17,fx.GOLD,winding*.81)
	fx.flare(ground+UP*.512,4.813*beam,fx.GOLD,firing)
	fx.flare(ground+UP*.48,6.13,fx.PEARL,firing,.128)
	for i in 63:
		var p=garden.petals[i]
		var layer=floori(i/21.);var clock_offset=i%21
		var a=TAU*clock_offset/21.+layer*.148+(1. if layer!=1 else -1.)*(.82*t+3.325*compression)
		var dir=side*cos(a)+sky*sin(a)
		var r=5.14-.976*layer-compression*(2.13-.57*layer)+firing*.657
		var pos=heart+dir*r+forward*(layer*.83-1.512+1.32*compression)+UP*.18
		var aim=(forward*(.44+1.149*compression)+dir*(.654-1.18*compression)).normalized()
		var pulse=fade(t,.06+.022*(i%11),1.472,4.59,5.671)
		var tint=fx.GOLD if layer!=1 else fx.ICE
		place(p,pos,aim,forward.cross(dir),a*.063,pulse,winding*(.146+.795*compression),winding*.777,tint)
		if i%5==0:fx.ray(pos,heart+forward*.565,.067,tint,fade(t,1.811,3.,3.31,3.727))
# Each seeking blade has a separate flight history and one final heading.
# It can steer in flight. Once its line lights up, the player can break the lock.
const HUNT_IDS=[3,19,27,39,52,61,0,17,31,42]
const PURSUIT_INTERVAL=.413
const FIRE_AT=.798
const STEER_TIME=.806
const FINAL_TIME=.476
var pursuit={}
var saw_data={}
var frame_dt=1./60.
func homing():
	var target=here
	var radial=plane(target).normalized()
	var side=tangent(target)
	var soonest=10.
	for j in HUNT_IDS.size():
		var p=garden.petals[HUNT_IDS[j]]
		var launch=FIRE_AT+j*PURSUIT_INTERVAL
		var t=time-launch
		if t<-.645 or t>2.414:continue
		var sign0=(-1. if j%2==0 else 1.)
		var exit_dir=(side*sign0+UP*(.091+.894*fposmod(j*.426,1.))).normalized()
		var staging=garden.center+exit_dir*(5.08+.548*cos(1.736*j))+radial*1.03
		var tilt=(radial+.56*exit_dir+UP*.182).normalized()
		var co=fx.ICE if sign0<.0 else fx.GOLD
		var charge_up=smoothstep(-.64,-.097,t)
		if t<.0:
			place(p,staging,tilt,UP,sign0*t*3.821,charge_up,charge_up,.0,co)
			fx.flare(p.pose.origin+tilt*p.half_size,.267+charge_up*.365,co,charge_up)
			fx.arc(staging,side,UP,1.1-.76*charge_up,time*5.,5.78,.055,co,charge_up*.72,27)
			continue
		if not pursuit.has(j):
			pursuit[j]={"tip":staging+tilt*p.half_size,"dir":tilt,"lock":null,"travel":0.,"bent":.0,"origin":staging,"last":null,"old":target,"tail":[]}
			audio.play("launch",(-12.81 if j<4 else -10.67)+j%3*.56,1.35+.127*(j%4))
			fx.explode(staging,co,.676,16);fx.pulse(staging,co,.396)
			boss.chimes.note(staging,"pawl",-7.417,1.338+.075*(j%4))
			boss.audit("seek",[j,p.id,snappedf(time,.003)])
		var data=pursuit[j]
		var prev=data.tip
		var end=STEER_TIME+FINAL_TIME
		if t<STEER_TIME:
			var u=f(t/STEER_TIME)
			var waypoint=target+UP*(.54+1.173*(1.-u))+side*(sign0*2.171*(1.-u))
			var want=(waypoint-data.tip).normalized()
			var turn_angle=data.dir.angle_to(want)
			var bound=frame_dt*lerpf(1.969,4.35,u)
			var fraction=minf(1.,bound/maxf(.001,turn_angle))
			data.dir=data.dir.slerp(want,fraction).normalized()
			data.bent+=fraction*turn_angle
			var speed=clampf(data.tip.distance_to(waypoint)*1.15,5.778,14.56)
			data.tip+=data.dir*speed*frame_dt
			data.travel+=prev.distance_to(data.tip)
			data.old=target
			var sight=target+UP*.663
			var line=(sight-data.tip)
			for v in 8:
				var k=v/8.
				fx.ray(data.tip+line*k,data.tip+line*(k+.056),.025,co,.47*u,1.,1.)
		else:
			if data.lock==null:
				data.lock=Vector3(target.x,FLOOR+.112,target.z)
				data.last=data.tip
				data.dir=(data.lock-data.last).normalized()
				boss.audit("lock",[j,snappedf(data.bent,.01),snappedf(data.travel,.01),snappedf(data.lock.x,.01),snappedf(data.lock.z,.01)])
			var u=f((t-STEER_TIME)/FINAL_TIME)
			data.tip=data.last.lerp(data.lock,.374*u+.626*u*u)
			var on=1.-smoothstep(end-.016,end+.186,t)
			fx.target(data.lock-UP*.108,1.247,on,u,smoothstep(.7,.981,u))
			fx.ray(data.tip,data.lock,.046+u*.058,co,on*.946,.0,1.)
			if once("hg%d"%j,launch+end):
				var struck=plane(here-data.lock).length()<1.227 and here.y<1.251
				judge("p%d"%j,struck,7)
				blow(data.lock,.814,co)
				boss.chimes.contact("ground",data.lock,.78,j)
				audio.play("impact",-9.466,1.318-.105*(j%4))
		if t<end and end-t<soonest:
			soonest=end-t;meter=f((t-STEER_TIME)/FINAL_TIME);armed=true
		var torque=smoothstep(end+.06,end+.835,t)
		var arc=UP*3.84+side*sign0*1.664
		var pos=data.tip-data.dir*p.half_size+arc*sin(torque*PI)
		var tail=fade(t,-.013,.093,end-.049,end+.136)
		var spin=sign0*(t*4.836-.046)
		place(p,pos,data.dir,UP,spin,1.-torque,.864*(1.-torque),tail,co)
		fx.flare(data.tip,.49,co,tail)
		fx.flare(data.tip,.724,fx.PEARL,.937*tail,.267)
		if t<end:
			data.tail.append(data.tip)
			if data.tail.size()>20:data.tail.pop_front()
			fx.ribbon(data.tail,.137,co,.95)
			fx.ribbon(data.tail,.055,fx.PEARL,.73)
			for j0 in [4,10,16]:
				if j0<data.tail.size():
					fx.flare(data.tail[-j0],.138+.052*(1.-j0/16.),co,.74*tail)
# The complete blossom pitches forward. Its centre, projectile target, all six
# crowns and the hit sweep follow this exact piecewise path. Three passes.
const DASHES=[1.429,3.161,4.766]
const TRAVEL=[.741,.544,.724]
const SAW_R=3.861
# Server snapshots freeze in the same order as the three warning bands.
# The outbound path crosses the chosen XZ, then carries beyond the ward.
const LOCK_LEAD=.91
const STOP_R=17.54
func target_locks(t,actor):
	var h=saw_data
	for j in 3:
		if h.aim.size()>j or t<DASHES[j]-LOCK_LEAD:continue
		var target=plane(actor)
		var seat=-1
		if boss.net.shared:
			var shot=boss.net.wheel_target(boss.turn,j)
			if shot.is_empty():break
			seat=int(shot[0])
			target=plane(boss.to_local(Vector3(float(shot[1]),boss.global_position.y,float(shot[2]))))
		var base=plane(h.lane[j])
		var delta=target-base
		var d=delta.normalized() if delta.length_squared()>.00001 else -base.normalized()
		if d.length_squared()<.95:d=Z
		var chord=base.dot(d)
		var travel=-chord+sqrt(maxf(0.,chord*chord+STOP_R*STOP_R-base.length_squared()))
		var end=base+d*maxf(travel,delta.length()+1.43)
		h.lane[j+1]=end+UP*[1.862,1.837,1.761][j]
		h.aim.append(target)
		h.seats.append(seat)
		h.armed_at.append(t)
		h.frame=Basis(UP.cross(d),UP,d)
		boss.audit("lock",[j,seat,snappedf(target.x,.01),snappedf(target.z,.01)])
func rotor(t,actor):
	if saw_data.is_empty():
		# Entry from an oblique angle. None of the exit points is precomputed.
		var bearing=atan2(actor.x,actor.z) if not boss.net.shared else float((boss.combat_seed+boss.turn*17)%211)*TAU/211.
		var pivot=Vector3(-8.86,1.821,-3.219).rotated(UP,bearing)
		var facing=-plane(pivot).normalized()
		var frame=Basis(UP.cross(facing),UP,facing)
		saw_data={"lane":[pivot,pivot,pivot,pivot],"aim":[],"seats":[],"armed_at":[],"old":garden.center,"stage":0,"speed":.0,"mix":.0,"hot":.0,"rad":.0,"pos":Vector3.ZERO,"tangent":facing,"bank":Basis.IDENTITY,"frame":frame,"spin":.0}
	target_locks(t,actor)
	var set0=saw_data
	var lane=set0.lane
	var uncoil=fade(t,.13,1.253,5.811,6.608)
	var at=lane[0]
	var v=0.
	var spin=.0
	var rocking=.0
	var dir=set0.frame.z
	set0.stage=-1
	for j in set0.aim.size():
		var local=t-DASHES[j]
		var u=f(local/TRAVEL[j])
		var heading=(lane[j+1]-lane[j]).normalized()
		if local>=-.61 and local<=TRAVEL[j]+.39:
			dir=heading
			set0.stage=j
		if local>=.0:
			at=lane[j].lerp(lane[j+1],.593*u+.407*smoothstep(.0,1.,u))
			var settle=f((local-TRAVEL[j])/.37)
			at+=heading*sin(PI*settle)*.43*(1.-settle)
		var power=fade(local,-.43,-.052,TRAVEL[j]+.013,TRAVEL[j]+.426)
		rocking+=power*(1. if j!=1 else -1.)
		v=maxf(v,power)
		spin+=(1. if j!=1 else -1.)*(.785+TAU*2.13)*smoothstep(-.41,TRAVEL[j]+.34,local)
	var bass=sin(t*8.371)*.066+v*.126
	at+=UP*(bass+sin(smoothstep(.0,1.231,t)*PI)*1.93+2.92*smoothstep(5.63,6.61,t))
	var lean=Basis(plane(dir).normalized(),.274*rocking+.08*sin(6.791*t))
	var bank=lean*Basis(set0.frame.x,.132+.08*cos(4.371*t))
	spin+=5.61*t
	set0.omega=(spin-set0.spin)/maxf(.001,frame_dt)
	set0.pos=at;set0.tangent=dir;set0.bank=bank;set0.mix=uncoil;set0.hot=v;set0.spin=spin
	garden.turbine(at,bank,spin,uncoil,v)
func wheel():
	var h=saw_data
	if h.is_empty():return
	var t=time
	var lane=h.lane
	var hot=h.hot
	var on=h.mix
	var at=garden.center
	var scorch=Vector3(at.x,FLOOR+.091,at.z)
	var spin=h.spin
	var drive=h.stage
	cue("wind",.027,"charge",-6.68,1.78)
	cue("spindle",.166,"wheel",-5.373,1.875)
	cue("recover",5.63,"return",-5.9,1.036)
	# The accented syllable lands right as the wheel launches its last pass.
	if once("cut_call",DASHES[2]-1.035) and cycle%2==0:audio.say("rend")
	var heat=on*(.35+hot*.626)
	fx.wheel_edges(garden,h.omega,on,hot)
	for j in h.aim.size():
		var a=lane[j];var z=lane[j+1]
		var start=DASHES[j]
		var local=t-start
		var path=plane(z-a)
		var progress=f(local/TRAVEL[j])
		var dir=path.normalized()
		var warn=fade(local,-LOCK_LEAD,-.721,-.019,.357)
		var p=(a+z)*.5
		p.y=FLOOR+.03
		if local>=-LOCK_LEAD and local<TRAVEL[j]:
			armed=true;meter=f(1.+local/LOCK_LEAD)
		if warn>.001:
			var reticle=mark_floor(h.aim[j]+UP*(FLOOR+.065))
			fx.arc(reticle,X,Z,1.07-.46*f(local+1.),.0,TAU,.087,fx.FIRE,warn,32,false)
			fx.lane(p,dir,SAW_R,path.length()*.5+1.44,warn,f(1.+local))
			var side=UP.cross(dir)
			for k in 2:
				var strip=p+side*(2.*k-1.)*(SAW_R-.14)
				fx.ray(strip-path*.5,strip+path*.5,.11,fx.FIRE,warn,1.,1.)
			for k in 6:
				var arrow=p+path*(fposmod(.513*t+k/6.,1.)-.5)
				for x in [1.,-1.]:
					fx.ray(arrow-dir*.611+side*.553*x,arrow,.117,fx.GOLD,warn)
		cue("rush%d"%j,start-.554,"sweep",-1.64,1.445-j*.083)
		cue("steel%d"%j,start-.136,"slice",-3.,1.01+j*.138)
		cue("spray%d"%j,start+.039,"impact",-6.,1.21-.074*j)
		if once("depart%d"%j,start):
			boss.chimes.contact("mesh",at,.82,j)
			boss.tremor(.141,.216);fx.explode(a,fx.GOLD,1.24,41)
			boss.audit("dash",[j,snappedf(path.length()/TRAVEL[j],.01)])
		if local>.0 and local<TRAVEL[j]+.35:
			var wet=1.-smoothstep(TRAVEL[j]-.059,TRAVEL[j]+.35,local)
			fx.spray_track(plane(at if local<TRAVEL[j] else z),dir,plane(a),progress,wet,hot)
		# Use the same chord for VFX and collision. Do not sweep old history
		# on a slow join, nor punish a player who received no warning.
		if local>=.0 and local<TRAVEL[j]+frame_dt and h.armed_at[j]<=start-.34 and not boss.net.is_seeking:
			var from=plane(a) if local<frame_dt else plane(h.old)
			var to=plane(z) if local>=TRAVEL[j] else plane(at)
			var nearest=Geometry3D.get_closest_point_to_segment(plane(here),from,to) if from.distance_squared_to(to)>.000001 else to
			if plane(here-nearest).length()<SAW_R:judge("w%d"%j,true,19)
			fx.ray(a-UP*1.32,at-UP*1.32,.29,fx.FIRE,.612)
			if once("wake%d.%d"%[j,int(local*20.)],start):
				fx.explode(scorch-dir*.463,fx.GOLD,.952,9)
				if plane(at).length()<5.2:boss.splash(at,.783)
		if local>.0 and local<TRAVEL[j]+.03 and plane(at).length()+SAW_R>boss.RADIUS:
			if once("scrape%d"%j,start):
				var pt=plane(at).normalized()*boss.RADIUS+UP*1.394
				boss.chimes.contact("ward",pt,.996,j)
				fx.explode(pt,fx.ICE,1.323,28)
		if once("stop%d"%j,start+TRAVEL[j]):
			judge("w%d"%j,false,19)
			audio.play("impact",-3.42,.926-.064*j)
			boss.chimes.contact("mesh",at,1.,j+3)
			blow(plane(z)+UP*.374,1.72);boss.tremor(.245,.344)
			fx.explode(plane(z)+UP*.381,fx.PEARL,1.285,34)
		var km=(local-TRAVEL[j])/.53
		if km>.0 and km<1.:
			fx.arc(plane(z)+UP*.257,X,Z,.6+km*5.267,.0,TAU,.14,fx.GOLD,1.-km,51,false)
	if on>.008:
		for i in 4:
			var tang=spin+i*PI*.5
			fx.arc(at,garden.tilt.x,garden.tilt.z,3.921+hot*.241,tang,1.434,.206,fx.GOLD,heat,27)
			fx.arc(at+garden.tilt.y*.342,garden.tilt.x,garden.tilt.z,3.53,-tang,1.624,.11,fx.ICE,on*.9,27)
		fx.arc(scorch,X,Z,SAW_R,0.,TAU,.081,fx.FIRE,on*.73,79,false)
		fx.flare(at,4.86,fx.GOLD,heat,.117)
	for p in garden.petals:
		var level=on*(.113+.257*hot)*(1.-.086*p.layer)
		place(p,p.home.origin,p.home.basis.y,p.home.basis.z,0.,.0,level,heat,fx.GOLD if p.layer%2==0 else fx.ICE)
	h.old=at
