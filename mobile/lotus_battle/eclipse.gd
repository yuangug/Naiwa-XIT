extends Node3D
# Phase two shares the mobile player's capsule, arena, projectile simulation,
# scene clock and storm. Do not flag the first depleted bar as a terminal event.
const Sun=preload("res://lotus_battle/orb.gd")
const Attacks=preload("res://lotus_battle/ember_moves.gd")
const Bag=preload("res://lotus_battle/cadence.gd")
const MAXIMUM=12000
const FIRST=6.72
const COOL=Color(.055,.966,.903)
const HOT=Color(1.,.097,.008)
const AMBER=Color(1.,.502,.063)
const PEARL=Color(.983,1.,.872)
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const TRACK_FAMILY=[0,1,2,1,3,2,0,3]
const RECOVERY=[.59,.57,.536,.572,.587,.545,.616,.65]
const BONUS=2.82
const DODGE=1.56
var sun=Sun.new()
var kit=Attacks.new()
var deck=Bag.new()
var b
var music
var fx
var garden
var age=.0
var first=FIRST
var elapsed=.0
var start=.0
var length=.0
var recovery=.0
var pressure=.0
var charge=.0
var point=Vector3.ZERO
var angle=.0
var last_hit=-100.
var blink=.0
var breach=.0
var last_break=-100.
var stagger=0
var breaks=0
var marker={}
var at_end=[]
var original=Vector3.ZERO
var initial_hub=Vector3.ZERO
var initial_tilt=Basis.IDENTITY
var rain_flash=.0
var launch=-100.
var trail_vec=Vector3.ZERO
var sidestep=Vector3.ZERO
var last_dir=Vector3.ZERO
var guard=.0
var readied=false
var transition_kind=false
var intro_voice="shift"
var seal_t=0.
var start_hp=0
var hurt_fx=.0
var lit=.0
var victories=0
var awake=false
var progress_layer=.0
var flashes=[]
var history=[]
var win_origin=Vector3.ZERO
var end_axis=Basis.IDENTITY
var intro_pose=[]
var checkpoint=false
var intro_hero=100
var eye_charge=.0
var sun_scale=1.
var assisted=false
var winner_cue=""
func configure(parent):
	b=parent;fx=b.fx;garden=b.garden;music=b.sound
	add_child(sun);sun.configure(fx)
	kit.configure(self)
	deck.families=TRACK_FAMILY
	reset()
func reset():
	sun.shut();kit.reset();kit.last_word="";hide()
	age=.0;first=FIRST;start=0.;elapsed=0.;length=0.;recovery=0.;pressure=0.
	last_hit=-100.;last_break=-100.;breach=0.;blink=0.;stagger=0;breaks=0
	voice_reset()
	charge=.0;point=Vector3.ZERO;angle=.0;rain_flash=0.;lit=0.;sun_scale=1.
	launch=-100.;trail_vec=Vector3.ZERO;sidestep=Vector3.ZERO;guard=.0
	readied=false;intro_pose.clear();history.clear()
	awake=false;checkpoint=false;winner_cue="";transition_kind=false
func voice_reset():
	marker.clear()
func once(key,when):
	if age+.00001>=when and not marker.has(key):
		if b.net.is_seeking and age-when>.165:marker[key]=true;return false
		marker[key]=true;return true
	return false
func tight(t):return clampf(t,0.,1.)
func window(t,a,w,d,z):return smoothstep(a,w,t)*(1.-smoothstep(d,z,t))
func enter(skip=false,direct=-1):
	reset();show();awake=true
	transition_kind=skip;checkpoint=skip
	angle=atan2(b.to_local(b.hero.position).x,b.to_local(b.hero.position).z)
	b.phase=2;b.ended=false;b.outcome="";b.since_end=.0
	b.active=true;b.gears.hide();b.moves.reset()
	if b.clock<9.75:b.clock=9.75
	b.answer="";b.selected=direct;b.turn=-1;b.hurt_time=-9.;b.dodge_time=-9.
	b.hit_time=-99.;b.repel_time=-99.;b.shot_fx=-9.;b.repeat0=0;b.chain_hits=0
	b.core_body.collision_layer=0
	b.core_body.get_child(0).shape.radius=2.149
	b.domain.impact_age=100.
	b.domain.heat(.0)
	fx.reset()
	if skip:
		garden.show()
		for p in garden.petals:p.node.visible=true
		garden.arrange(b.clock,.0,.0,angle)
		garden.display()
		music.clear_chapter()
	original=garden.center
	initial_hub=garden.hub.position
	initial_tilt=garden.tilt
	for p in garden.petals:intro_pose.append(p.pose)
	intro_hero=b.life
	b.life=0 if b.net.dead else 100;b.health_ease=b.life*.01
	b.hp=MAXIMUM;b.boss_ease=1.
	b.age=.0;b.until_next=.0;b.exposure=.0
	deck.start(b.combat_seed^0x145871 if b.combat_seed!=0 else 0)
	b.audit("ascend",[skip,b.life,b.hp,str(deck.seed_value),intro_hero,b.scripted])
	intro_voice="summon" if skip else "shift"
	music.awaken_sun()
	if direct<0:
		seal_t=maxf(.018,music.busy-music.clock+.02)
		first=maxf(FIRST,seal_t+music.bank[intro_voice].dry+.688)
	else:
		age=FIRST;first=FIRST
	b.tremor(.161,.31)
	if direct<0:
		music.play("basalt",-1.1,.91)
		fx.explode(original,fx.GOLD,1.48,69)
	if b.net.shared:
		first=FIRST
		seal_t=minf(seal_t,.29)
	start=first
func begin():
	if b.turn>=0:
		start+=length
		b.audit("ember_cycle",[kit.index,kit.action_done,kit.action_missed,kit.action_total])
	b.turn+=1
	var i
	if b.selected>=0:
		i=b.selected;deck.remember(i);deck.next_move=i
	elif b.scripted:
		i=b.turn%8;deck.remember(i);deck.next_move=(i+1)%8
	else:i=deck.draw()
	pressure=smoothstep(.10,.91,1.-(b.net.pressure(b.turn) if b.net.shared else float(b.hp)/MAXIMUM))
	recovery=RECOVERY[i]-(.153 if i in [6,7] else .127)*pressure
	length=Attacks.END[i]+recovery
	readied=false
	if b.turn>0 and b.turn%8==0 and b.selected<0 and not b.demo and not b.net.dead:
		b.life=mini(100,b.life+16)
	kit.begin(i,deck.plays[i]-1+b.repeat0)
	history.append(i)
	if history.size()>120:history.pop_front()
	b.audit("ember_move",[i,snappedf(length,.0001),snappedf(recovery,.0001),deck.next_move,b.hp,kit.speech])
func take_control():
	if b.selected<0 and b.scripted:
		b.scripted=false
		deck.peek()
func damage(v,hit):
	if b.ended or not readied or b.turn<0 or b.core_body.collision_layer==0:return
	v=kit.incoming(v,b.to_local(hit))
	if v<=0 or b.ended:return
	var bonus=age-last_break<BONUS
	var amount=mini(b.hp,int(v*2 if bonus else v))
	if b.net.shared:b.net.hits+=1
	else:b.hp-=amount
	b.hit_time=b.clock
	var p=b.to_local(hit)
	last_hit=age
	fx.explode(p,COOL if bonus else AMBER,.718,10)
	if b.clock-b.shot_fx>.32:
		music.play("rim" if bonus else "lock",-15.2,1.16+.13*cos(age*5.4))
		b.shot_fx=b.clock
	b.audit("ember_hit",[kit.index,amount,b.hp,bonus])
	if b.hp<=0:
		resolve(true);return
	if b.hp<=MAXIMUM*.275 and not marker.has("rage"):
		marker.rage=true
		music.last_bars()
		music.play("forge",-4.6,.84);b.tremor(.09,.236)
		b.audit("redline",b.hp)
	if bonus or b.net.shared:return
	stagger+=min(int(v),120)
	if stagger>=1530:
		stagger=0;breaks+=1;last_break=age
		music.play("basalt",-4.1,1.38)
		music.play("snap",-1.87,1.17)
		fx.explode(point,COOL,1.638,46);b.tremor(.085,.194)
		b.life=mini(100,b.life+6)
		b.audit("crack",[breaks,kit.index,b.hp,b.life])
		if not music.react("deride fury more",b.until_next):b.answer=""
func dodge(vec):
	if not awake or b.ended or b.turn<0:return false
	if kit.parry():return true
	if age-launch<DODGE:return false
	var r=b.to_local(b.hero.position)
	var dir=(b.global_basis.inverse()*vec)
	dir.y=.0
	if dir.length_squared()<.032:dir=UP.cross(r)
	sidestep=dir.normalized()
	launch=age;guard=.265;kit.dodge_landed()
	music.play("razor",-6.6,1.31)
	b.audit("sidestep",[kit.index,snappedf(elapsed,.001)])
	return true
func slide_on_paving(delta):
	# Capsules touch the rounded edge of adjacent paving tiles at sub-cm
	# seams. Carry the unspent motion along walkable faces only, never
	# through walls, benches, lamps, tree trunks or the ward.
	var rest=b.global_basis*delta
	for i in 4:
		if rest.length_squared()<.0000001:return
		var contact=b.hero.move_and_collide(rest)
		if not contact:return
		var n=contact.get_normal()
		if n.y<.736:return
		rest=contact.get_remainder().slide(n)
func apply_motion(dt):
	if not awake or b.ended or b.turn<0:return
	var t=age-launch
	if t<.244:
		# Sweep the player's existing CharacterBody against solid scenery.
		var delta=sidestep*(3.78*(smoothstep(.0,.244,t+dt)-smoothstep(.0,.244,t)))
		slide_on_paving(delta)
	var pull=kit.gravity()
	if pull>.001:
		var p=b.to_local(b.hero.position)
		p.y=.0
		slide_on_paving(-p.normalized()*pull*dt)
func progress(dt):
	if b.ended:
		b.since_end+=dt
		return
	age+=dt
	guard=maxf(0.,guard-dt)
	var actor=b.to_local(b.hero.position)
	var face=atan2(actor.x,actor.z)
	angle=lerp_angle(angle,face,1.-exp(-dt*5.1))
	if once("voice",seal_t) and b.selected<0:music.say(intro_voice)
	if age<first:
		intro();return
	if b.turn<0:
		b.core_body.collision_layer=2
		garden.hide();garden.light.light_energy=.0
		lit=1.;sun_scale=1.;b.domain.heat(1.)
		b.audit("seal_broken",[snappedf(age,.001),b.hp,b.life])
	if b.turn<0 or age-start+.00001>=length:begin()
	readied=true
	elapsed=maxf(0.,age-start)
	b.until_next=maxf(.0,length-elapsed);b.elapsed_move=elapsed;b.age=elapsed
	b.bridge_amount=smoothstep(length-recovery,length,elapsed)
	if b.bridge_amount>.05 and not kit.fired.has("relay"):
		music.play("chains",-9.97,1.618+.11*pressure)
		kit.fired.relay=true
		b.audit("ember_relay",[kit.index,deck.next_move,snappedf(b.until_next,.001)])
	blink=exp(-maxf(.0,age-last_hit)*14.67)
	breach=window(age-last_break,.0,.198,BONUS-.38,BONUS)
	charge=kit.prepare(elapsed,actor)
	if b.ended:return
	point=kit.position_now
	b.exposure=charge
	sun_scale=kit.size_now
	b.core_body.get_child(0).shape.radius=2.149*sun_scale
	sun.pose(age,point,angle,sun_scale,charge,blink*.52,breach,.0,.0,kit.lean)
	b.core_body.position=point
	rain_flash=kit.flash+.058*charge+.055*blink
func idle(t):
	return Vector3(.33*sin(t*1.333),6.08+.343*sin(t*2.134),.25*cos(t*1.282))
func intro():
	var t=age
	var f=smoothstep(.23,1.925,t)
	var d=smoothstep(1.34,3.88,t)
	var blast=exp(-maxf(0.,t-3.88)*4.24) if t>=3.88 else 0.
	var shrink=smoothstep(1.14,1.922,t)
	lit=smoothstep(1.47,2.179,t)
	point=original.lerp(idle(t),f)+UP*(sin(f*PI)*.96+sin(d*PI)*1.74-.433*blast)
	if t<2.:
		garden.glow=.14+.61*f
		for p in garden.petals:
			var home=intro_pose[p.id]
			var off=.014*p.slot+.049*p.layer
			var k=smoothstep(off,.977+off+.386,t)
			var dir=home.origin-original
			var r=(1.-k)*(1.+.944*sin(PI*k))
			var jump=UP*(sin(k*PI)*.27*sin(p.bearing+7.*t))
			var twist=(1. if p.layer%2==0 else -1.)*k*4.285
			var arm=dir.rotated(initial_tilt.y,twist)
			var axes=home.basis.rotated(initial_tilt.y,twist).rotated(home.basis.z,k*4.84)
			var end=point+arm*r+jump
			end.y=maxf(.85,end.y)
			p.pose=Transform3D(axes.scaled(Vector3.ONE*maxf(.001,1.-k)),end)
			p.node.visible=k<.997
			p.strength=.475+.525*k
		garden.hub.position=initial_hub.lerp(point,f)
		garden.hub.scale=Vector3.ONE*maxf(.001,(1.-shrink)*(1.+f*.172))
		garden.hub.rotation.y+=.027
		garden.light.light_color=AMBER.lerp(HOT,d)
		garden.light.light_energy=(2.7+4.*f)*(1.-shrink)
		garden.display()
	else:
		garden.hide();garden.light.light_energy=.0
	b.domain.heat(smoothstep(.51,3.864,t))
	sun_scale=maxf(.001,.21*lit+.79*smoothstep(1.843,3.764,t)+sin(PI*d)*.164+.082*blast)
	charge=window(t,1.852,3.83,3.87,5.49)
	sun.pose(t,point,angle,sun_scale,charge,blast*.22,.0,.0,.0,Vector3((d-1.)*TAU*1.27,(1.-d)*-.667,.226*(1.-d)))
	b.core_body.position=point
	rain_flash=blast*.842+exp(-absf(t-1.819)*13.)*.46
	if once("intake",.214):music.play("vacuum",-2.,1.19)
	for k in 6:
		if once("shackle"+str(k),.607+k*.18-.008*k*k):
			music.play("lock",-4.8,1.12-.052*k)
			b.tremor(.039+.007*k,.107)
	if once("lit",1.774):
		fx.explode(point,HOT,1.51,71);fx.pulse(point,AMBER,1.61)
		music.play("forge",-1.23,1.145);b.tremor(.132,.27)
	if once("roller",2.666):music.play("chains",-4.68,.991)
	if once("split",3.866):
		b.tremor(.27,.493);music.play("chord",-1.4)
		music.play("meteor",-3.216,.768);b.splash(Vector3.ZERO,2.46)
		fx.explode(point,AMBER,2.064,93)
		fx.pulse(point,HOT,2.)
		b.audit("eclipse_open",[intro_voice,snappedf(t,.001)])
	if once("vapor",4.263):music.play("vapor",-8.,1.24)
func resolve(won):
	if b.ended:return
	b.ended=true;b.outcome="clear" if won else "down";b.since_end=0.
	winner_cue="freed" if won else "down"
	win_origin=point
	readied=false;guard=.0
	b.core_body.collision_layer=0;b.domain.impact_age=100.
	kit.unpaint();sun.clear_shots()
	if won:
		music.play("basalt",-1.7,.782);music.play("chord",-5.74,1.05)
		b.tremor(.271,.491);fx.explode(point,COOL,1.872,77)
	else:
		music.play("return",-5.79,.859);b.tremor(.196,.32)
		fx.explode(b.to_local(b.hero.position)+UP*.92,fx.GOLD,1.456,47)
	music.complete_battle()
	if b.turn>=0:b.audit("ember_partial",[kit.index,kit.action_done,kit.action_missed,kit.action_total])
	b.audit("finish",[b.outcome,b.hp,b.life,b.arena.shots,b.launch_count])
func final_pose(t):
	var won=b.outcome=="clear"
	var leave=smoothstep(.48,2.736,t)
	var split=smoothstep(.564,1.573,t)
	var vanish=smoothstep(1.851,2.615,t)
	var sink=1.-smoothstep(.687,2.779,t)
	var pulse=exp(-absf(t-1.22)*6.88) if won else .0
	if winner_cue!="" and t>(1.354 if won else .409) and music.clock>=music.busy:
		if music.say(winner_cue):winner_cue=""
	rain_flash=.62*pulse
	point=win_origin.lerp(UP*(4.441 if won else 9.445),leave)
	if not won:
		if sink>.002:
			sun.pose(age+t,point,angle,sink,.274,.0,.0,1.-sink,0.,Vector3(leave*3.,-.45*leave,.0))
			sun.traces(age+t,.287,sink)
		else:sun.shut()
		return
	if t<2.63:
		sun.pose(age+t,point,angle,1.-vanish,.826*(1.-split),pulse,split,leave,split,Vector3(1.251*split,.0,.072))
		sun.traces(age+t,.764,1.-split)
		fx.flare(point,6.17*pulse,PEARL,.92*pulse)
		fx.flare(point,12.44*pulse,COOL,pulse,.046)
		for j in 4:
			var ax=Basis(UP,angle)*Basis(Z,j*PI/4.+.244*t)
			fx.arc(point,ax.x,ax.y,1.136+split*(4.121+j*.43),t+.678*j,4.91,.129,COOL,1.-vanish,56)
	else:sun.shut()
	if t>=1.204 and not marker.has("clear_flash"):
		marker.clear_flash=true;music.play("vapor",-2.974,.82)
		b.tremor(.13,.365);b.splash(Vector3.ZERO,2.67)
		fx.explode(point,PEARL,2.26,132);fx.pulse(point,COOL,1.971)
	if t>1.6 and t<4.41:
		var wave=smoothstep(1.606,4.41,t)
		fx.arc(UP*.483,X,Z,1.11+wave*15.38,.0,TAU,.191,COOL,1.-wave,89,false)
	# After the eye bursts the shockwave breaks the actual sandbox basin.
	# Do not recreate the 63 intact petals underneath the victory card.
	if t>=1.205:
		if not marker.has("ruined"):
			marker.ruined=true
			music.play("basalt",-3.2,1.21)
			b.tremor(.183,.48)
			b.audit("ruined",[b.outcome,134,23])
		b.arena.shatter(t-1.205)
		if t<1.9:
			var a=t*39.
			var pos=Vector3(cos(a)*5.98,.47,sin(a)*5.98)
			fx.explode(pos,PEARL,.72,3)
func spectacle():
	var t=age
	if t<1.969:
		for p in garden.petals:
			if p.node.visible:
				var pos=p.pose.origin
				fx.ray(pos,pos+(point-pos)*.173,.077,AMBER,p.strength*.7)
				fx.flare(pos,.49,PEARL,p.strength*.56)
	var draw=window(t,.18,1.12,1.89,3.77)
	if draw>.0:
		for j in 3:
			var a=t*(2.412+j*.793)+j*2.094
			var u=Basis(UP,angle)*Basis(Z,j*PI/3.)*Basis(X,.61)
			fx.arc(point,u.x,u.y,5.136-3.84*smoothstep(.21,1.73,t)+1.981*smoothstep(1.83,3.77,t),a,4.811,.116,AMBER,draw,49)
		fx.flare(point,1.96,AMBER,draw*.46)
	var p0=t-3.866
	if p0>=.0 and p0<1.964:
		var v=1.-smoothstep(.087,1.962,p0)
		var rr=2.7+13.4*(1.-pow(1.-tight(p0/1.697),2.))
		fx.arc(UP*.607,X,Z,rr,.0,TAU,.241,HOT,v,92,false)
		fx.arc(UP*.767,X,Z,rr-.344,.0,TAU,.103,AMBER,v,92,false)
		fx.flare(point,15.962,AMBER,v*v,.056)
		for j in 28:
			var a=TAU*j/28.
			var foot=Vector3(sin(a),.0,cos(a))*rr
			fx.ray(foot+UP*.24,foot+UP*(.67+v*2.72),.089,AMBER,v)
func paint(dt,cam):
	fx.begin(b.clock,cam)
	sun.clear_shots()
	var f=.0
	if b.ended:
		f=smoothstep(.149,2.74,b.since_end)
		b.domain.heat(1.-f)
		final_pose(b.since_end)
	else:
		sun.traces(age,charge,lit)
		if b.turn<0:spectacle()
		else:kit.draw()
		if age-launch<.441:
			var p=b.to_local(b.hero.position)
			var tail=1.-smoothstep(.11,.441,age-launch)
			for i in 3:
				var start=p+UP*(.318+.391*i)
				fx.ray(start,start-sidestep*(2.679*tail),.115,COOL,tail)
			fx.flare(p+UP*.669,.927,COOL,.64*tail)
		if age-last_break<.78:
			var k=tight((age-last_break)/.78)
			fx.arc(point,sun.facing.x,sun.facing.y,1.476+5.24*k,.0,TAU,.173,COOL,1.-k,75,false)
	b.domain.paint(b.clock,dt,sun,charge*.388*(1.-f),f)
	fx.end()
