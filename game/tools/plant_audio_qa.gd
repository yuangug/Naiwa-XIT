extends "res://tools/actions.gd"
# End-to-end test in the same world and mixer as the player. It records only the
# game mix (Master), never the microphone. Run with --audio-driver Dummy.
var tape=AudioEffectRecord.new()
var events:Array=[]
var collisions=0
var started=0
var trunk_id=-1
var shrub=-1
var trunk_point:Vector3
var shrub_point:Vector3
var approach=Vector3(.834,0.,-.551).normalized()
var loudest_nudge=-80.
var tree_angle=0.
var case_name=""
var reports=[]
var physical_hits:=0
var stream_errors:=0
var hard_contacts=[]
var surfaces=[]

func on_voice(point:Vector3,id:String,gain:float,pitch:float):
	var chan=g.sound.scene_voices[posmod(g.sound.voice-1,g.sound.scene_voices.size())]
	if chan.stream!=g.sound.sample(id) or chan.position.distance_to(point)>.01:stream_errors+=1
	events.append({"id":id,"ms":Time.get_ticks_msec()-started,"t":shop.green.foley.clock,"gain":gain,"rate":pitch,"p":pos(point),"speed":hero.speed*3.6})

func on_bump(_p,_v,object):
	collisions+=1
	hard_contacts.append([object.name,object.get_meta("family","unclassified"),object.collision_layer])
func on_destruction(_p,_power,total):
	if total>0:surfaces.append([shop.last_impact,total])
func on_tree(_p,_v,_id,_shake):
	physical_hits+=1
func count_kind(family):
	var n=0
	for e in events:
		if e.id==family or e.id.begins_with(family+"_"):n+=1
	return n
func first_kind(family,key):
	for e in events:
		if e.id==family or e.id.begins_with(family+"_"):return e[key]
	return -80.
func clean():
	return collisions==0 and count_kind("shatter")==0 and count_kind("rubble")==0 and count_kind("eruption")==0
func begin_capture(label):
	case_name=label
	events.clear();collisions=0;physical_hits=0;surfaces.clear();hard_contacts.clear()
	started=Time.get_ticks_msec()
	tape.set_recording_active(true)
func finish_capture():
	stop();hero.speed=0.;hero.lateral=0.
	tape.set_recording_active(false)
	var clip=tape.get_recording()
	var result=ERR_UNAVAILABLE
	var length=0.
	if clip:
		length=clip.get_length()
		result=clip.save_to_wav(qa.directory+"/"+case_name+".wav")
	var obs={"name":case_name,"sec":length,"events":events.duplicate(true),"wall":collisions,"solids":hard_contacts.duplicate(true),"objects":surfaces.duplicate(true),"trunk_contact_steps":physical_hits,"end":pos(hero.position)}
	reports.append(obs)
	print("MIX ",case_name," ",length," s ",JSON.stringify(events).left(820)," generic=",collisions," trunk_steps=",physical_hits," p=",hero.position)
	verify("audio_"+case_name,result==OK and length>.4,{"seconds":length,"events":events.size()})
	await hold(7)

func locate(p:Vector3):
	for i in school.tree_trunks.size():
		if school.tree_trunks[i].distance_squared_to(p)<.0006 and not school.plant_info[i].tree:return i
	return -1

func shrub_pass(mode:int,label:String,breaks:bool):
	stop()
	var axis=Vector3(0.,0.,1.)
	place(shrub_point+axis*(1.97 if mode==0 else 4.11),0.,mode)
	await hold(16)
	begin_capture(label)
	drive(1.)
	var entered=false
	for i in 100:
		await hold(1)
		if count_kind("leaves")>0:entered=true
		if entered and hero.position.distance_to(shrub_point)<.395:break
	stop();hero.speed=0.;hero.velocity=Vector3.ZERO
	var begin_idle=count_kind("leaves")
	await hold(46)
	verify(label+"_one_shrub",begin_idle==1 and count_kind("leaves")==1 and clean() and not count_kind("bark") and not count_kind("wood_snap") and (plant_missing(shrub) if breaks else plant_intact(shrub)),{id=shrub,n=begin_idle,distance=hero.position.distance_to(shrub_point),intact=plant_intact(shrub),wall=collisions})
	await finish_capture()

func intact(label:String,dist:float):
	place(trunk_point+approach*dist,tree_angle,1)
	await hold(19)
	begin_capture(label)
	drive(1.)
	for i in 90:
		await hold(1)
		if physical_hits>0:break
	await hold(24)
	stop();hero.speed=0.
	await hold(33)
	var db=first_kind("bark","gain")
	verify(label+"_one_trunk",physical_hits>1 and count_kind("bark")==1 and not count_kind("wood_snap") and plant_intact(trunk_id) and clean(),{held=physical_hits,n=count_kind("bark"),db=db,bump=collisions})
	if label=="nudge":loudest_nudge=db
	if label=="intact_speed":
		verify("normal_energy",db>loudest_nudge+1.6 and db<=-10.,{light=loudest_nudge,fast=db})
	if label=="nudge":
		drive(-1.)
		await hold(24)
		hero.speed=0.;drive(1.)
		for i in 58:
			await hold(1)
			if count_kind("bark")>1:break
		stop();hero.speed=0.;await hold(31)
		verify("reverse_recontact",count_kind("bark")==2 and clean() and events[0].id!=events[-1].id,{cues=count_kind("bark"),wall=collisions})
	await finish_capture()

func break_tree(mode:int,label:String):
	g.handle_key(KEY_R);await hold(19)
	place(trunk_point+approach*(3.525 if mode==2 else 8.31),tree_angle,mode)
	await hold(20)
	begin_capture(label)
	drive(1.)
	for t in 103:
		await hold(1)
		if plant_missing(trunk_id):break
	stop();hero.speed=0.
	await hold(246)
	var crack=first_kind("wood_snap","t")
	var delay=first_kind("branches","t")-crack
	verify(label+"_break",plant_missing(trunk_id) and clean() and count_kind("bark")==0 and count_kind("wood_snap")==1 and (shop.green.last_tree_kmh>=30. if mode==1 else shop.green.last_tree_kmh<30.),{db=first_kind("wood_snap","gain"),kmh=shop.green.last_tree_kmh,broken=shop.green.tree_count})
	# Ground, elevated planters and adjoining structures are all possible first hits.
	# Independently intersect the actual surface at the sound position in six directions.
	var surface_distance=100.
	var actual_surface=""
	for e in events:
		if not e.id.begins_with("branches"):continue
		var p=Vector3(e.p[0],e.p[1],e.p[2])
		# A corner is often between the three axes after rounding the logged point
		# to millimetres. Probe a 6 cm ball as well as the independent rays.
		var check=PhysicsShapeQueryParameters3D.new()
		var shape=SphereShape3D.new()
		shape.radius=.06
		check.shape=shape
		check.collision_mask=1
		check.transform=Transform3D(Basis.IDENTITY,p)
		var hit=school.get_world_3d().direct_space_state.get_rest_info(check)
		if hit:
			surface_distance=hit.point.distance_to(p)
			var body=instance_from_id(hit.collider_id)
			if is_instance_valid(body):actual_surface=body.name
		for axis in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD]:
			var wall=school.cast(p+axis*.18,p-axis*.18,1)
			if wall and wall.position.distance_to(p)<surface_distance:
				surface_distance=wall.position.distance_to(p)
				actual_surface=wall.collider.name
	verify(label+"_fall",count_kind("branches")==1 and delay>.22 and shop.green.landings==1 and surface_distance<.08,{offset=delay,count=shop.green.landings,surface=actual_surface,error=surface_distance})
	await finish_capture()

func clearance_test():
	for mode in [1,3]:
		var pos0=shrub_point+Vector3(2.84 if mode==1 else 0.,0.,4.11)
		place(pos0,0.,mode,-.16,4.3 if mode==3 else 0.)
		await hold(9)
		events.clear()
		drive(1.)
		for i in 92:
			await hold(1)
			if hero.position.z<shrub_point.z-2.7:break
		stop();hero.velocity=Vector3.ZERO;hero.speed=0.
		verify("flyover_silent" if mode==3 else "near_miss_silent",hero.position.z<shrub_point.z-2.6 and not count_kind("leaves") and plant_intact(shrub),{end=pos(hero.position),leaves=count_kind("leaves")})
		await hold(9)

func dense_test():
	for pair in [[Vector3(-230.2093,1.773,60.2464),Vector3(-.82,0,.573)],[Vector3(-173.03105,.263,52.95037),Vector3(-.867,0,.499)]]:
		stop();g.handle_key(KEY_R);await hold(18)
		var dir=pair[1].normalized()
		var tag="hedge_row"+str(int(absf(pair[0].x)))
		place(pair[0]-dir*8.27,Hero.yaw_to(dir),2)
		await hold(12)
		begin_capture(tag)
		drive(1.)
		await hold(154)
		stop();hero.speed=0.;await hold(40)
		var prev=-10.;var gap=100.
		var recent=""
		var repeats=0
		for event in events:
			if event.id.begins_with("leaves"):
				gap=minf(gap,event.t-prev)
				prev=event.t
				if recent==event.id:repeats+=1
				recent=event.id
		var max_stone=0.
		var previous_stone=-10.
		var solid_gap=10.
		for event in events:
			if event.id.begins_with("masonry") or event.id=="shatter":
				solid_gap=minf(solid_gap,event.t-previous_stone)
				previous_stone=event.t
				max_stone+=1.
		verify(tag+"_solids",solid_gap>=.28 and max_stone<=surfaces.size() and (count_kind("shatter")==0 if tag=="hedge_row173" else true),{impact_gap=solid_gap,hard_cues=max_stone,broken=surfaces.size(),glass=count_kind("shatter"),landings=count_kind("grit")})
		verify(tag+"_limit",shop.green.bushes>=8 and count_kind("leaves")>=2 and count_kind("leaves")<shop.green.bushes and gap>=.233 and repeats==0,{plants=shop.green.bushes,cues=count_kind("leaves"),interval=gap,repeats=repeats,wall=collisions})
		await finish_capture()

func material_check():
	var panes=[];var opaque=[]
	for k in shop.atlas.shade.size():
		if (shop.atlas.shade[k]>>24)==1:
			if panes.size()<5:panes.append(k)
		elif opaque.size()<9:opaque.append(k)
		if panes.size()==5 and opaque.size()==9:break
	events.clear()
	var p=hero.position+Vector3.UP
	shop.surface_cue(p,opaque,true,0)
	shop.surface_cue(p,opaque,true,0)
	verify("concrete_not_glass",opaque.size()==9 and count_kind("masonry")==1 and not count_kind("shatter"))
	shop.solid_cooldown=0.
	shop.surface_cue(p,panes,true,0)
	verify("glass_control",panes.size()==5 and count_kind("shatter")==1)
	g.sound.silence_debris()
	shop.solid_cooldown=0.
	await hold(8)

func wall_check():
	find_fronts()
	var targets=data.fronts["HOUDE"]
	data.erase("fronts")
	if targets.is_empty():verify("solid_wall",false);return
	var row=targets[0]
	place(school.v(row[1]),row[2],1)
	await hold(16)
	begin_capture("wall")
	drive(1.)
	for i in 127:
		await hold(1)
		if collisions:break
	stop();hero.speed=0.
	await hold(32)
	verify("solid_wall",collisions==1 and count_kind("bark")==0 and count_kind("wood_snap")==0 and hard_contacts[0][2]&128,{solid=hard_contacts.duplicate(true)})
	await finish_capture()

func cluster_hit():
	stop();g.handle_key(KEY_R);await hold(19)
	place(trunk_point+approach*10.27,tree_angle,0,-.023)
	kit(0);await hold(14)
	aim_world(trunk_point+Vector3.UP*1.43);await hold(10)
	begin_capture("cluster")
	g.pulse();await hold(135)
	verify("group_impact",plant_missing(trunk_id) and shop.green.tree_count>=2 and count_kind("wood_snap")==1 and count_kind("bark")==0 and count_kind("eruption")==1,{trees=shop.green.tree_count,bushes=shop.green.bushes,cracks=count_kind("wood_snap"),explosion=count_kind("eruption")})
	await finish_capture()

func run(parent,plan):
	qa=parent;g=qa.g;hero=g.player;shop=g.arena;cam=g.cam;school=g.campus;data=qa.test_status
	g.dispatch("mode0");g.start_game()
	await hold(18)
	trunk_id=sample_tree_id()
	shrub=locate(Vector3(-17.0535,-2.91567,155.614))
	verify("anchors",trunk_id>=0 and shrub>=0,{tree=trunk_id,shrub=shrub})
	if shrub<0 or trunk_id<0:return
	trunk_point=school.tree_trunks[trunk_id];shrub_point=school.tree_trunks[shrub]
	tree_angle=Hero.yaw_to(-approach)
	verify("bus_ready",not g.sound.muted and not AudioServer.is_bus_mute(0),{driver=AudioServer.get_driver_name(),rate=AudioServer.get_mix_rate()})
	tape.format=AudioStreamWAV.FORMAT_16_BITS
	g.sound.spatial_cue.connect(on_voice)
	shop.action.connect(on_destruction)
	hero.bump.connect(on_bump)
	hero.trunk_contact.connect(on_tree)
	AudioServer.add_bus_effect(0,tape)
	await hold(14)
	await material_check()
	await wall_check()
	await intact("parking",2.57)
	await intact("nudge",3.082)
	await intact("intact_speed",8.31)
	await shrub_pass(1,"roam_car",false)
	await shrub_pass(0,"roam_foot",false)
	await clearance_test()
	g.handle_key(KEY_TAB);await hold(22)
	verify("switched",shop.enabled)
	await shrub_pass(2,"plow_bush",true)
	g.handle_key(KEY_R);await hold(22)
	await shrub_pass(1,"sandbox_car",true)
	await dense_test()
	await break_tree(1,"sport_snap")
	await break_tree(2,"blade_snap")
	await cluster_hit()
	g.handle_key(KEY_R);await hold(15)
	verify("restore_voices",plant_intact(shrub) and plant_intact(trunk_id) and shop.green.foley.requests.is_empty() and shop.green.foley.contact.is_empty() and g.sound.scene_voices.all(func(v):return not v.playing))
	verify("spatial",stream_errors==0,{errors=stream_errors})
	g.sound.mute(true)
	var before=AudioServer.is_bus_mute(0)
	var unchanged=true
	for group in shop.green.foley.TAKES.values():
		for id in group:
			var src=g.sound.sample(id)
			if not src or src.loop_mode!=AudioStreamWAV.LOOP_DISABLED or src.stereo or src.mix_rate!=44100:unchanged=false
	g.sound.mute(false)
	verify("master_mute",before and not AudioServer.is_bus_mute(0))
	verify("mono_oneshots",unchanged)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	var f=FileAccess.open(qa.directory+"/audio.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(reports,"  "));f.close()
