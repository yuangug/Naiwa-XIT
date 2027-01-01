extends RefCounted
# Movement owns the cues. No wall-clock waits, so reload, pause, a chapter
# jump, slow frames and the deterministic movie all follow the same take.
const S=preload("res://lotus_battle/escapement.gd")
const UP=Vector3.UP
var boss
var rig
var fx
var voice
var prev=PackedVector3Array()
var now=PackedVector3Array()
var radius=PackedFloat32Array()
var fresh=true
var due=-1.
var last_pair={}
var last_surface={}
var counts={}
var turn=-2
var time=.0
var lockouts=[false,false,false,false,false,false]
var actual_contacts=0
func setup(b):
	boss=b;rig=b.garden;fx=b.fx;voice=b.sound
	prev.resize(63);now.resize(63);radius.resize(63)
	for p in rig.petals:radius[p.id]=p.half_size*.436
	reset()
func reset():
	due=-1.;turn=-2;fresh=true;actual_contacts=0
	last_pair.clear();last_surface.clear();counts.clear()
	lockouts.fill(false)
func count(id):
	counts[id]=counts.get(id,0)+1
func pan_at(pt:Vector3):
	var u=(pt-fx.eye).normalized()
	return clampf(u.dot(fx.right)*1.37,-.46,.46)
func note(at:Vector3,key:String,gain:float,speed=1.):
	voice.play(key,gain,speed,null,pan_at(at))
func lever(k,action):
	count(action)
	var id=S.START[k]
	var lead=rig.petals[id+(k*2+1)%rig.LEVELS[k]]
	var p=lead.pose.origin
	var sign0=1. if k%2 else -1.
	var pan=sign0*(.227+.086*(k%3))
	var hue=fx.ICE if k%2 else fx.GOLD
	match action:
		"trip":
			voice.play(["pawl","ivory","bolt","pawl","ivory","pawl"][k],-1.46+.116*k,.84+.077*k,null,pan)
			voice.play("sleeve",-4.3+k*.28,.927+.063*k)
			boss.tremor(.031+.006*k,.119)
		"spring":
			voice.play("pawl" if k%2 else "ivory",-5.32,1.05+.084*k,null,pan)
			if k%2==0:voice.play("snap",-4.89,.954+.062*k)
			boss.tremor(.062,.123)
		"seat":
			lockouts[k]=true
			voice.play("bolt" if k==5 else "pawl",-3.368,.926+.089*k,null,pan*.87)
			voice.play("clutch",-2.39-.673*k,.807+.092*k)
			note(p,"rim" if k in [0,3] else "ivory",-4.456-.347*k,.709+.101*k)
			boss.tremor(.087+.008*(5-k),.186)
			if k==0:
				voice.play("hammer",-2.35,.801)
				fx.pulse(rig.hub.position-.974*UP,fx.GOLD,1.09)
				boss.tremor(.192,.337)
	for j in range(0,rig.LEVELS[k],2):
		var a=rig.petals[id+j]
		var joint=a.pose.origin-a.pose.basis.y*a.half_size*.55
		fx.explode(joint,hue,.63 if action!="seat" else .84,5)
	boss.audit(action,[k,snappedf(time,.001),snappedf(rig.crown[k].twist,.001)])
func entrance():
	if time>5.986:return
	for k in 6:
		if boss.once("trip%d"%k,S.TRIP[k]):lever(k,"trip")
		if boss.once("spring%d"%k,S.RELEASE[k]):lever(k,"spring")
		if boss.once("seat%d"%k,S.SEAT[k]):lever(k,"seat")
		var flash=rig.crown[k].flash
		if flash<.003:continue
		var color=fx.GOLD if k%2==0 else fx.ICE
		for i in range(S.START[k],S.START[k]+rig.LEVELS[k]):
			var p=rig.petals[i]
			var mount=p.pose.origin-p.pose.basis.y*p.half_size*.52
			var tip=p.pose.origin+p.pose.basis.y*p.half_size*.96
			fx.ray(mount,tip,.045,color,flash*.841,1.,1.)
			fx.flare(mount,.61,color,.786*flash)
			fx.flare(tip,.468,fx.PEARL,.632*flash,.37)
	if boss.once("wind_clutch",1.622):voice.play("pawls",-4.79,1.386)
	if boss.once("tension",S.CLOSE):
		voice.play("hammer",-1.82,.874)
		fx.pulse(rig.center+UP*.86,fx.GOLD,.768);boss.tremor(.171,.34)
	if boss.once("rotor",2.36):voice.play("wheel",-8.68,.928)
	if boss.once("slide",S.RELEASE[0]+.199):voice.play("shiver",-5.88,1.236)
	if boss.once("catch",S.SEAT[0]+.067):
		voice.play("shiver",-7.17,.802)
		for j in 12:
			var a=TAU*j/12.
			var splash=Vector3(cos(a)*4.17,.771,sin(a)*4.17)
			boss.splash(splash,.677)
			fx.explode(splash,fx.ICE,.749,5)
	if time>S.SEAT[0]:
		var u=clampf((time-S.SEAT[0])/.596,.0,1.)
		fx.arc(UP*.897,Vector3.RIGHT,Vector3.BACK,1.43+u*6.21,.0,TAU,.117*(1.-u)+.038,fx.GOLD,1.-u,92,false)
# Only the leading impact of a cluster gets the full sound. A second
# strike from a different tile must first clear the short surface cooldown.
func contact(kind:String,at:Vector3,force:float,variant:int):
	var t=boss.clock
	var gate=.095 if kind=="ground" else (.361 if kind=="ward" else .156)
	if t-last_surface.get(kind,-100.)<gate:return
	last_surface[kind]=t
	var gain=clampf(force,.16,1.)
	var pitch=.918+.078*(variant%4)
	var tint=fx.PEARL
	match kind:
		"ground":
			note(at,"ivory",-9.7+gain*6.267,pitch*.918)
			if force>.7:note(at,"sleeve",-11.732+gain*4.,pitch*.875)
			tint=fx.GOLD
		"ward":
			boss.domain.rebound(at)
			note(at,"rim",-8.391+gain*4.2,pitch*1.158)
			note(at,"shiver",-10.44+gain*4.,pitch*1.287)
			tint=fx.ICE
		"mesh":
			note(at,"ratchet",-6.769+gain*2.7,pitch*1.168)
			note(at,"clutch",-7.898+gain*4.1,pitch*.761)
		"cross":
			note(at,"rim",-5.09+gain*2.,pitch*.82)
			note(at,"shiver",-6.08+gain*.77,pitch*.907)
			tint=fx.GOLD
		_:
			return
	due=maxf(due,t+.188)
	fx.flare(at,.24+.61*gain,tint,.947,.398)
	fx.explode(at,tint,.48+.337*gain,roundi(4.+7.*gain))
	count(kind)
	boss.audit("strike",[kind,variant,boss.moves.step,snappedf(pan_at(at),.01)])
func pair_voice(i:int,j:int,point:Vector3,velocity:float):
	var pressure=clampf((velocity-3.)/24.,.0,1.)
	var gap=.234+(.152 if time<5.6 else .035)
	due=time+gap
	last_pair[i*64+j]=time
	var number=i*3+j*7
	var speed=1.08+.048*(number%5)-pressure*.318
	var key="rim" if pressure>.523 and number%3==0 else "ivory"
	var level=-11.783+6.536*pressure
	note(point,key,level-(1.7 if key=="rim" and time<4.4 else .0),speed)
	if pressure>.496:
		note(point,"shiver",level-4.848-(2.6 if time<4.4 else .0),1.175+.068*(i%4))
		fx.explode(point,fx.PEARL,.719,6)
	fx.flare(point,.326+pressure*.36,fx.PEARL,.723)
	count("petal")
	boss.audit("contact",[i,j,snappedf(velocity,.01),boss.moves.step,snappedf(pan_at(point),.01)])
# Relative swept proxies along the cutting belly of a pair of petals.
# An existing overlap, an opening pair or purely co-rotating petals are silent.
func sample(dt:float):
	time=boss.clock
	if boss.turn!=turn:
		fresh=true;turn=boss.turn;last_pair.clear()
	entrance()
	var flying=0
	for p in rig.petals:
		now[p.id]=p.pose.origin+p.pose.basis.y*(.147*p.half_size)
		if p.fired:flying+=1
	var opening=time>.164 and time<5.49
	var swing=flying>0 and boss.moves.step!=7
	if not fresh and (opening or swing) and dt>.0:
		var best=2.61
		var tip=Vector3.ZERO
		var winner=-1
		var other=-1
		for i in 62:
			var a=rig.petals[i]
			var aa=now[i]
			var was=prev[i]
			for j in range(i+1,63):
				if opening:
					if a.layer==rig.petals[j].layer:continue
				elif not a.fired and not rig.petals[j].fired:continue
				if aa.distance_squared_to(now[j])>3.24:continue
				var r=radius[i]+radius[j]
				var sep=was-prev[j]
				var d2=sep.length_squared()
				if d2<=r*r:continue
				var advance=(aa-now[j])-sep
				var close=-sep.dot(advance)
				if close<=.0:continue
				var amount=minf(1.,close/maxf(.000001,advance.length_squared()))
				if (sep+advance*amount).length_squared()>r*r:continue
				var v=close/(sqrt(d2)*dt)
				if v<2.61:continue
				actual_contacts+=1
				if v<best or time<due or time-last_pair.get(i*64+j,-99.)<.59:continue
				best=v;winner=i;other=j
				tip=was.lerp(aa,amount).lerp(prev[j].lerp(now[j],amount),radius[i]/r)
		if winner>=0:pair_voice(winner,other,tip,best)
	var temp=prev
	prev=now;now=temp
	fresh=false
