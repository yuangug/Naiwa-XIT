extends Node3D
const Flower=preload("res://lotus_battle/rig.gd")
const Effects=preload("res://lotus_battle/effects.gd")
const Domain=preload("res://lotus_battle/domain.gd")
const Moves=preload("res://lotus_battle/moves.gd")
const O=Vector3(35.512314,-2.95,109.45903)
const X=Vector3(.822144,0,-.5692795)
const Z=Vector3(.5692795,0,.822144)
const UP=Vector3.UP
const RADIUS=16.32
const SPACE=6.81
const FIRST=8.738
const MAX_HP=9600
const Cadence=preload("res://lotus_battle/cadence.gd")
var cadence=Cadence.new()
var net
var scripted=false
var combat_seed=0
var elapsed_move=0.
var bridge_amount=0.
const SOURCE_BEGIN=52181
const SOURCE_END=52199
var garden=Flower.new()
var gears=preload("res://lotus_battle/gearbox.gd").new()
var chimes=preload("res://lotus_battle/chimes.gd").new()
var fx=Effects.new()
var domain=Domain.new()
var moves=Moves.new()
var phase=1
var eclipse=preload('res://lotus_battle/eclipse.gd').new()
var active=false
var arena
var world
var hero
var sound
var core_body:StaticBody3D
var layers={}
var life=100
var hp=MAX_HP
var health_ease=1.
var boss_ease=1.
var clock=.0
var age=.0
var ended=false
var outcome=""
var since_end=.0
var turn=-1
var move_start=FIRST
var offset=0
var azimuth=.0
var pulses={}
var shake=.0
var shake_time=.0
var shake_max=.0
var hit_time=-10.
var chain_hits=0
var next_warning=-10.
var hurt_time=-10.
var dodge_time=-10.
var repel_time=-10.
var blocked_time=-10.
var launch_count=0
var label=""
var logs=[]
var sources=false
var demo=true
var last_power=0
var rounds=0
var peak_radius=0.
var shot_fx=-10.
var decay=.0
var film=false
var until_next=0.
var results=[]
var ending_start=[]
var selected=-1
var extra_intro=false
var returned=false
var foot_light:OmniLight3D
var rim_light:OmniLight3D
var answer=""
var responses=0
var repeat0=0
var time_after=.0
var hp_taken=0
var reset_id=0
var exposure=0.
func build(w,a,p,s):
	world=w;arena=a;hero=p;sound=s;arena.flower=self
	position=O;basis=Basis(X,UP,Z).orthonormalized()
	add_child(garden);garden.configure();add_child(fx);fx.configure()
	add_child(gears);gears.configure(garden);chimes.setup(self)
	add_child(domain);domain.configure(fx,RADIUS);moves.configure(self)
	foot_light=fx.make_light(Color("#fae3bb"),5.723)
	rim_light=fx.make_light(Color("#aaf8ff"),5.541)
	core_body=StaticBody3D.new()
	core_body.name="LotusHeart"
	core_body.collision_layer=0;core_body.collision_mask=0
	var hit=CollisionShape3D.new()
	var ball=SphereShape3D.new()
	ball.radius=1.105;hit.shape=ball;core_body.add_child(hit);add_child(core_body)
	for k in range(SOURCE_BEGIN,SOURCE_END):
		var b=world.blocks[k]
		layers[k]=[b.mi.visible,b.hit.collision_layer if b.hit else 0]
	add_child(eclipse);eclipse.configure(self)
	light()
	reset()
func light():
	world.env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	world.env.glow_intensity=.284
	world.env.glow_strength=.842
	world.env.glow_hdr_threshold=1.179
	world.env.glow_hdr_scale=1.27
func audit(tag,detail):
	var row=[snappedf(sound.clock,.001),tag,detail]
	if film or logs.size()<3900:logs.append(row)
	if film and tag not in ["shot","gather","ember_hit"]:print("EVENT ",JSON.stringify(row))
func source_state(use_original):
	if use_original and is_instance_valid(arena.ruins):
		# Leave visibility and physics disabled until atlas.restore(), with
		# the original layers ready for a single normal sandbox reset.
		for k in layers:
			var part=world.blocks[k]
			if part.hit:part.hit.collision_layer=layers[k][1]
		sources=false
		return
	for k in layers:
		var tile=world.blocks[k]
		var visible_now=layers[k][0] if use_original else false
		if tile.mi.visible!=visible_now or sources!=use_original:
			tile.mi.visible=visible_now
			world.water.sync(k)
		if tile.hit:tile.hit.collision_layer=layers[k][1] if use_original else 0
		if "opaque_map" in world and world.opaque_map.has(k):world.opaque_map[k].visible=use_original
	sources=use_original
func reset():
	phase=1;eclipse.reset();domain.heat(.0)
	core_body.get_child(0).shape.radius=1.105
	source_state(true)
	foot_light.light_energy=.0;rim_light.light_energy=.0;repeat0=0
	full_clear()
	garden.hide();domain.reset();fx.reset()
	core_body.collision_layer=0
	active=false
	clock=0.;turn=-1;move_start=FIRST;offset=0;selected=-1
	pulses.clear();logs.clear();launch_count=0;peak_radius=0.
	garden.clear();moves.reset();results.clear()
	for p in garden.petals:p.node.visible=true
	garden.light.light_color=Color("#ffac4b")
	garden.heart.mesh.material.albedo_color=Color("#ff991c")
	garden.heart.mesh.material.emission=Color("#ff991c")
	world.env.tonemap_exposure=1.035
	world.lights.light_energy=2.863
	world.env.ambient_light_energy=.49
	world.lights.light_color=Color("#ffc28a")
	world.env.background_energy_multiplier=1.
	world.env.fog_light_color=Color("#eacab2")
	world.env.ambient_light_color=Color("#ccd4dd")
func full_clear():
	gears.hide();chimes.reset()
	cadence.start(combat_seed)
	until_next=0.;elapsed_move=0.;bridge_amount=0.;exposure=0.
	life=100;hp=MAX_HP;health_ease=1.;boss_ease=1.;answer="";time_after=.0
	ended=false;outcome="";since_end=0.;age=0.;hp_taken=0
	shake=0.;shake_time=0.;hit_time=-10.;chain_hits=0;next_warning=-10.;hurt_time=-10.;dodge_time=-10.;repel_time=-10.;blocked_time=-10.
	shot_fx=-10.;last_power=0;azimuth=.0;rounds=0;ending_start.clear()
func awaken(point,group,k):
	if active or not arena.enabled:return
	active=true;launch_count+=1
	source_state(false)
	garden.show();garden.arrange(0.,0.,0.);garden.display()
	fx.time=0.
	fx.explode(to_local(point),fx.ICE,1.11,36)
	sound.play("pull",-2.4)
	splash(to_local(point),1.135)
	tremor(.089,.27)
	audit("awaken",[group,k,arena.atlas.broken,arena.shots])
	audit("initiative",[str(cadence.seed_value),scripted])
func splash(at,force):
	at.y=.345
	world.water.splash(to_global(at),force,-99.,true)
func tremor(power,duration):
	shake=maxf(shake,power);shake_time=duration;shake_max=duration
func screen_motion():
	var a=clock*72.
	return Vector3(sin(a)*.643+cos(a*2.713)*.28,sin(a*1.4+.918),cos(a*1.16)*.307)*shake
func response_window():
	# Don't let a hit reaction steal the final cut or the next move.
	if moves.step==7 and moves.cycle%2==0 and not moves.status.has("cut_call"):
		# The queued reaction can run in progress() one tick before the
		# cutter consumes its cue in paint(). Reserve the cue on that tick.
		return maxf(0.,minf(until_next,Moves.DASHES[2]-1.035-age))
	return until_next
func reaction(names):
	if phase==2:return
	if clock<FIRST or ended:return
	if sound.clock<sound.next_reaction:return
	answer=names;time_after=clock+.057
	if sound.react(names,response_window()):answer=""
func hurt(damage):
	if net.dead or net.is_seeking or ended or life<=0 or clock-hurt_time<.796:return
	life=maxi(0,life-damage)
	hp_taken+=damage;hurt_time=clock;last_power=damage
	tremor(.165,.29)
	var point=to_local(hero.global_position)+UP*.737
	fx.explode(point,fx.FIRE,1.16,26)
	sound.play("wallhit",-4.3,.884)
	if life<=0:
		if net.shared:net.fall()
		else:finish("down")
	else:reaction("hit")
func perfect():
	dodge_time=clock
	if moves.step in [1,2,3,4] and moves.fail_count==1:reaction("evade miss")
func strike(energy,point):
	if not active or ended or net.dead:return
	if phase==2:
		eclipse.damage(energy,point)
		return
	if clock<FIRST-.11:return
	chain_hits=chain_hits+1 if clock-hit_time<=.427 else 1
	hit_time=clock
	var n=mini(hp,energy)
	if net.shared:net.hits+=1
	else:hp-=n
	var p=to_local(point)
	fx.explode(p,fx.PEARL,.702,12)
	if clock-shot_fx>.42:
		sound.play("lock",-16.7,1.21+sin(clock)*.18);shot_fx=clock
	audit("shot",[moves.step,n,hp])
	if hp<=0:finish("shift")
	elif chain_hits>=7 and clock>=next_warning and not ended:
		if sound.react("fury stagger hurt",response_window()):
			next_warning=clock+15.;chain_hits=0;answer=""
	elif (n>=80 or hp%240==0) and chain_hits<7:reaction("stagger hurt")
func finish(why):
	if ended:return
	if phase==2:
		eclipse.resolve(why=="clear")
		return
	if why=="shift":
		eclipse.enter()
		return
	gears.hide()
	ended=true;outcome=why;since_end=.0
	core_body.collision_layer=0
	sound.play("return",-6.,.788)
	sound.looping=false;sound.finished=true
	if sound.clock>=sound.busy:sound.say(why)
	domain.impact_age=100.
	tremor(.207,.36)
	fx.explode(garden.center,fx.GOLD,1.81,93)
	ending_start.clear()
	for p in garden.petals:ending_start.append(p.pose)
	audit("finish",[why,hp,life,arena.shots,launch_count])
func frame_end(cam,dt):
	since_end+=dt
	if not pulses.has("endvoice") and sound.clock>=sound.busy and sound.playing_speech!=outcome and since_end<5.4:
		sound.say(outcome);pulses.endvoice=true
	var f=smoothstep(.085,2.18,since_end)
	fx.begin(clock,cam)
	garden.arrange(clock,.01,.0,azimuth);garden.display()
	domain.paint(clock,dt,garden,.0,f)
	fx.end()
func clamp_position():
	if not active or ended or net.dead:return
	var pos=to_local(hero.position)
	var horizontal=Moves.plane(pos);var r=horizontal.length()
	var dir=horizontal.normalized() if r>.001 else Vector3.BACK
	var outer=RADIUS-.452 if clock>=6.353 else RADIUS+4.35
	if r>outer or r<SPACE:
		var limit=clampf(r,SPACE,outer)
		var v=global_basis.inverse()*hero.velocity
		var component=dir.dot(v)
		if (r>outer and component>.0) or (r<SPACE and component<.0):v-=dir*component
		if r>outer and clock>=6.353 and clock-repel_time>1.06:
			repel_time=clock
			domain.rebound(pos)
			sound.play("wallhit",-3.,1.)
			fx.explode(dir*outer+UP*1.176,fx.ICE,1.18,36)
			tremor(.093,.21);v-=dir*3.611
			reaction("repel deflect")
			audit("ward",[r,outer])
		hero.velocity=global_basis*v
		hero.position=to_global(dir*limit+UP*pos.y)
	if clock>6.394:peak_radius=maxf(peak_radius,Moves.plane(to_local(hero.position)).length())
func once(k,t):
	if clock+.0001>=t and not pulses.has(k):
		if net.is_seeking and clock-t>.165:pulses[k]=true;return false
		pulses[k]=true;return true
	return false
func entry():
	if once("voice",.148):sound.say("rebirth" if returned else ("arrive_b" if extra_intro else "arrival"))
	if once("start",1.986):
		sound.play("eruption",-2.75)
		tremor(.236,.62)
		fx.explode(UP*1.74,fx.PEARL,2.03,117);fx.pulse(UP*.986,fx.ICE,1.78)
		for i in 8:splash(Moves.circle(TAU*i/8.)*4.337,1.461)
	if once("surge",3.101):
		sound.play("open",-1.612);sound.play("sweep",-3.73,1.53);tremor(.15,.41)
		fx.explode(garden.center,fx.GOLD,1.73,114);fx.pulse(garden.center,fx.GOLD,1.35)
	if once("stitch",5.334):
		sound.play("impact",-6.816,.824);tremor(.187,.361)
		fx.explode(garden.hub.position,fx.PEARL,1.29,72)
	if once("seal",5.626 if not extra_intro else 6.229):
		sound.say("wall")
	if once("ward",5.716):
		sound.play("barrier",-1.74)
		tremor(.157,.525);fx.explode(UP*1.244,fx.ICE,1.26,48)
	if once("ready",FIRST-.21):core_body.collision_layer=2
func join(index):
	if not active:return
	for p in garden.petals:p.node.visible=true
	garden.light.light_color=Color("#ffac4b")
	garden.heart.mesh.material.albedo_color=Color("#ff991c")
	garden.heart.mesh.material.emission=Color("#ff991c")
	full_clear();moves.reset();domain.reset();fx.reset()
	pulses={"stitch":true,"ready":true,"voice":true,"start":true,"surge":true,"seal":true,"ward":true}
	core_body.collision_layer=2
	clock=FIRST;turn=-1;move_start=FIRST;offset=index;selected=index;scripted=false
	sound.clear_chapter()
func take_control():
	demo=false
	if phase==2:
		eclipse.take_control()
		return
	# Never jump the current animation or refill health when F is pressed.
	# A fixed screening becomes a shuffled encounter on its next handoff.
	if selected<0 and scripted:
		scripted=false
		cadence.peek()
func begin_turn():
	if turn>=0:
		move_start+=cadence.length
		results.append([moves.step,moves.hit_count,moves.fail_count])
		audit("cycle",results[-1])
	turn+=1;answer=""
	var index:int
	var take:int
	if selected>=0:
		index=selected;take=turn+repeat0
		cadence.remember(index);cadence.next_move=index
	elif scripted:
		index=(offset+turn)%Moves.LENGTHS.size()
		take=cadence.plays[index]
		cadence.remember(index)
		cadence.next_move=(index+1)%Moves.LENGTHS.size()
	else:
		index=cadence.draw()
		take=cadence.plays[index]-1
	var sequence_round=turn+repeat0 if selected>=0 else floori(float(turn)/Moves.LENGTHS.size())
	if sequence_round>rounds and selected<0 and not demo and not net.dead:life=mini(100,life+16)
	rounds=sequence_round
	cadence.plan(index,Moves.LENGTHS[index],net.pressure(turn) if net.shared else float(hp)/MAX_HP,not scripted)
	moves.begin(index,take)
	audit("tempo",[index,snappedf(cadence.length,.001),snappedf(cadence.recovery,.001),cadence.next_move,hp])
func flow():
	# Only the recovery accelerates. All targeting, jumps, damage, locks
	# and barriers keep their original seconds on the physics clock.
	elapsed_move=maxf(.0,clock-move_start)
	age=cadence.pose_time(elapsed_move)
	until_next=cadence.remaining_time(elapsed_move)
	bridge_amount=cadence.bridge(elapsed_move)
	if bridge_amount>.042 and not cadence.announced:
		cadence.announced=true
		sound.play("pawls",-15.2,1.18+cadence.pressure*.21)
		audit("link",[moves.step,cadence.next_move,snappedf(until_next,.001)])
func link_light():
	# A non-damaging white/gold glint connects two moves at the lotus core.
	var t=bridge_amount
	if t<=.0 or t>=1.:return
	var core=garden.hub.position
	var a=sin(PI*t)
	var co=fx.ICE if cadence.next_move in [1,3,6] else fx.GOLD
	for d in [-1.,1.]:
		var r=1.01+(1.-t)*1.17
		fx.arc(core,garden.tilt.x,garden.tilt.z,r,clock*1.8+d*PI*.5+t*1.14,1.04+a*1.25,.032+.018*a,co,a*.8,26)
	fx.flare(core,1.08+.22*a,co,.61*a)
func progress(dt):
	if not active:return
	clock+=dt
	shake_time=maxf(0.,shake_time-dt)
	shake*=pow(.018,dt/maxf(shake_max,.01))
	if shake_time<=0.:shake=0.
	health_ease=move_toward(health_ease,float(life)/100.,dt*.376)
	boss_ease=move_toward(boss_ease,float(hp)/(eclipse.MAXIMUM if phase==2 else MAX_HP),dt*.223)
	var actor=to_local(hero.position)
	azimuth=lerp_angle(azimuth,atan2(actor.x,actor.z),1.-exp(-dt*4.5))
	if phase==2:
		eclipse.progress(dt)
		return
	if ended:return
	entry()
	if clock>=FIRST:
		moves.frame_dt=dt
		if turn<0 or clock-move_start+.00004>=cadence.length:begin_turn()
		flow()
	if answer!="" and clock>=time_after:
		if clock-time_after>.76 or until_next<.38 or sound.react(answer,response_window()):answer=""
	exposure=moves.charge(moves.step,age)
	garden.arrange(clock,exposure,exp(-maxf(0.,clock-hit_time)*13.)*.142,azimuth*smoothstep(2.8,4.66,clock))
	if moves.step==7:moves.rotor(age,actor)
	core_body.position=garden.hub.position
func paint(dt,cam):
	if not active:return
	if not is_instance_valid(arena.ruins):source_state(false)
	var pos=to_local(hero.position)
	var u=Moves.plane(pos).normalized()
	foot_light.position=pos+u*1.73+UP*2.94-UP.cross(u)*1.067
	rim_light.position=pos-u*1.343+UP*2.43+UP.cross(u)*1.45
	foot_light.light_energy=3.229*smoothstep(.123,1.744,clock)*(1.-smoothstep(.5,3.,since_end))
	rim_light.light_energy=2.468*smoothstep(.123,1.744,clock)*(1.-smoothstep(.5,3.,since_end))
	if phase==2:
		eclipse.paint(dt,cam)
		return
	if ended:
		frame_end(cam,dt)
		return
	fx.begin(clock,cam)
	fx.bloom(garden.center,garden.tilt,garden.reveal,exposure,moves.saw_data.get("mix",.0))
	fx.fan_out(garden)
	domain.paint(clock,dt,garden,exposure if moves.step in [2,3,5] else .0,.0)
	if turn>=0:
		moves.run(age,to_local(hero.position))
		link_light()
	gears.pose(clock)
	chimes.sample(dt)
	garden.display(cam if net.sight.engaged else null)
	fx.end()
