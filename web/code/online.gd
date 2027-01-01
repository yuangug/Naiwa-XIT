extends RefCounted
# The local player and all local contacts use 3.7.1 untouched. The wire only
# transports poses and the component ids actually removed by that simulation.
const Hero=preload("res://code/player.gd")
const COLORS=["#ffd45f","#8bf8d7","#93ccff","#ff9eab"]
const NAMES=["一号","二号","三号","四号"]
var js
var game
var active=false
var seat=-1
var people={}
var applying=false
var last_pose=0
var last_state=""
var last_data=""
var mode_before=false
var incoming=[]
var next_report=0
var look_at_ground=Vector3.INF
var aim_sample_ms=0
var aim_anchor=Vector3.INF
var previous_weapon=-1

# A short dwell avoids downloading scenery as a fast car passes it.
# The authoritative shot still uses the normal sweep and collision mask.
func stage_target():
	var time=Time.get_ticks_msec()
	if time<aim_sample_ms:return
	aim_sample_ms=time+205
	var arena=game.arena
	if not arena.enabled or game.show!="" or game.player.mode in [2,4] or not arena.atlas.dirty.is_empty():return
	if absf(game.player.speed)>7. or not arena.atlas.read_tasks.is_empty():return
	var cam=game.cam
	var origin=cam.global_position
	var dir=-cam.global_basis.z
	var hit=game.campus.cast(origin,origin+dir*245.,1|2|4|1024|2048|(4096 if dir.y<0. else 0))
	if not hit:
		aim_anchor=Vector3.INF
		return
	var spot:Vector3=hit.position
	if aim_anchor.distance_squared_to(spot)>3.24:
		aim_anchor=spot
		return
	if look_at_ground.distance_squared_to(spot)<6.25 and previous_weapon==arena.weapon:return
	previous_weapon=arena.weapon
	look_at_ground=spot
	if hit.collider.has_meta("panel"):arena.atlas.prime(int(hit.collider.get_meta("panel")))
	arena.atlas.prime_point(spot,[6.05,1.62,7.8][arena.weapon])
	aim_sample_ms=time+960

func attach(g):
	game=g
	js=JavaScriptBridge.get_interface("xit")
	if not js:return
	game.arena.room=self
	js.ready()

func join(index):
	if active:leave(false)
	seat=index
	mode_before=game.preferred
	game.preferred=true
	game.start_game()
	active=true
	var hero=game.player
	var forward=Hero.forward(hero.heading)
	var across=forward.cross(Vector3.UP)
	var delta=across*[0.,2.98,-2.98,0.][index]+forward*[0.,1.25,1.25,4.45][index]
	if index!=0:
		var spot=hero.position+delta
		var ray=game.campus.cast(spot+Vector3.UP*2.,spot+Vector3.DOWN*4.,Hero.MASK)
		if ray and absf(ray.position.y-hero.position.y)<.68:spot.y=ray.position.y+.04
		hero.position=spot
		game.cam.step(.016,true)
	game.ui.notice(NAMES[seat]+"玩家　·　同房开车，按 R 一起复原校园",3.28)
	last_pose=0
	send_pose()

func leave(notify=true):
	if notify and js:js.leaveGame()
	game.lotus.reset_room()
	game.weather.disconnect_room()
	active=false;seat=-1
	for rec in people.values():rec.body.queue_free()
	people.clear()
	incoming.clear()
	game.preferred=mode_before

func send_pose():
	var h=game.player
	var p=h.rig.global_position
	var r=h.rig.global_rotation
	var pose=[p.x,p.y,p.z,r.y,r.x,r.z,h.mode,h.avatar.index,h.speed,h.steering,h.blade.rotation.x if h.mode==2 else h.velocity.y,game.arena.weapon]
	js.pose(JSON.stringify(pose))
	js.lotus(JSON.stringify(game.lotus.report()))

func publish(event):
	if active and not applying:js.publish(JSON.stringify(event))

func panels(ids,at:Vector3,dir:Vector3,power:float,kind:int,normal:Vector3,radius:float):
	if not active or applying:return
	var packet=[1,at.x,at.y,at.z,dir.x,dir.y,dir.z,power,kind,normal.x,normal.y,normal.z,radius,1]
	for i in range(0,maxi(1,ids.size()),160):
		packet[13]=1 if i==0 else 0
		publish(packet+ids.slice(i,i+160))

func sync_people(rows:Array):
	var seen={}
	for row in rows:
		var slot=int(row[0])
		var key=row[1]
		var pose=row[2]
		seen[key]=true
		if not people.has(key):
			var body=Hero.new()
			game.add_child(body)
			body.build(game.campus,int(pose[7]))
			body.collision_layer=0
			body.collision_mask=0
			for shape in body.shapes:shape.disabled=true
			body.visible=false
			people[key]={"body":body,"slot":slot,"tick":-1,"now":0,"delta":.15,"start":Vector3.ZERO,"target":Vector3.ZERO,"speed":Vector3.ZERO}
		var rec=people[key]
		if rec.tick==int(row[3]):continue
		var body=rec.body
		var dest=vec(pose,0)
		var rot=Quaternion.from_euler(Vector3(float(pose[4]),float(pose[3]),float(pose[5])))
		var now=Time.get_ticks_msec()
		# Use the time between actual seat updates, so network jitter cannot
		# accelerate the replica during a late response.
		var stamp=int(row[5]) if row.size()>5 else now
		var dt=clampf((stamp-int(rec.get("stamp",stamp-145)))/1000.,.058,.65)
		var gap=clampf((now-rec.now)/1000.,.063,.65) if rec.now!=0 else .134
		rec.stamp=stamp
		var jump=rec.now==0 or body.position.distance_to(dest)>maxf(11.,absf(pose[8])*dt*2.3+4.) or body.mode!=int(pose[6])
		if body.mode!=int(pose[6]):
			body.change(int(pose[6]),true)
			body.collision_layer=0;body.collision_mask=0
			for shape in body.shapes:shape.disabled=true
		if body.avatar.index!=int(pose[7]):body.avatar.select(int(pose[7]))
		if jump:
			body.position=dest;body.quaternion=rot
		if rec.now==0:body.visible=true
		var travel=dest-rec.target
		if not jump and travel.length_squared()<.000025 and rec.speed.is_zero_approx() and rec.rot.is_equal_approx(rot) and body.position.is_equal_approx(dest):
			rec.pose=pose;rec.tick=int(row[3]);rec.now=now;rec.fixed=true
			continue
		rec.fixed=false
		rec.speed=(travel/dt if not jump else Vector3.ZERO).limit_length(absf(pose[8])*1.12+6.)
		rec.start=body.position;rec.target=dest
		rec.from_rot=body.quaternion;rec.rot=rot
		rec.pose=pose;rec.now=now;rec.tick=int(row[3]);rec.slot=slot
		rec.delta=clampf(lerpf(rec.delta,gap*.57+dt*.43,.33),.075,.42)
		rec.lead=minf(.155,rec.delta*.58)
		rec.stop=rec.speed.length_squared()<.015
		rec.fixed=jump
	for key in people.keys():
		if not seen.has(key):
			people[key].body.queue_free()
			people.erase(key)

func motion(delta):
	var clock=Time.get_ticks_msec()
	for rec in people.values():
		var body=rec.body
		var age=(clock-rec.now)/1000.
		var pose=rec.pose
		var speed=float(pose[8])
		var turn=float(pose[9])
		var mode=body.mode
		if not rec.fixed:
			var t=clampf(age/rec.delta,0.,1.)
			var lead=clampf((age-rec.delta)/rec.lead,0.,1.)
			# Short coasting arc tapers to zero when a connection pauses.
			body.position=rec.start.lerp(rec.target,t)+rec.speed*rec.lead*(lead-.5*lead*lead)
			body.quaternion=rec.from_rot.slerp(rec.rot,t)
			if t>=1. and (rec.stop or lead>=1.):rec.fixed=true
		body.avatar.update_pose(delta,absf(speed),float(pose[10]),turn,1 if mode in [1,2,4] else 2 if mode==3 else 0)
		if body.beam.visible!=(game.campus.time_id==3):body.beam.visible=game.campus.time_id==3
		if mode in [1,2] and (absf(speed)>.001 or rec.get("wheel_tick",-1)!=rec.tick):
			rec.wheel_tick=rec.tick
			body.plate=wrapf(body.plate-speed*delta/(.367 if mode==1 else .454),-PI,PI)
			for wheel in (body.tires if mode==1 else body.rollers):
				wheel.rotation=Vector3(body.plate,-turn*.467 if wheel.name.ends_with("F") else 0.,0.)
			if mode==2:
				body.blade.rotation.x=float(pose[10])
				body.blade.position.z=-.412+sin(body.blade.rotation.x)*.082

# Remote avatars have no collision on this client. A peer can therefore
# overlap the chase camera. Cull only its local render while the lens is
# in that peer; replicated motion and controls keep running uninterrupted.
const LENS_HALF=[Vector3(.59,1.07,.61),Vector3(1.23,1.32,2.44),Vector3(1.64,1.73,2.91),Vector3(.73,1.14,.79),Vector3(2.54,2.46,8.46)]
const LENS_Y=[.87,.95,1.4,1.02,.38]
func clear_lens(eye:Vector3):
	for rec in people.values():
		var body=rec.body
		var index=int(body.mode)
		var p:Vector3=body.to_local(eye)
		p.y-=LENS_Y[index]
		if index==2:p.z+=.22
		var gap:Vector3=p.abs()-LENS_HALF[index]
		var blocked=maxf(gap.x,maxf(gap.y,gap.z))<(.16 if not body.visible else .035)
		if body.visible==blocked:body.visible=not blocked

func labels(ui):
	var cam=game.cam
	for rec in people.values():
		var body=rec.body
		if not is_instance_valid(body) or not body.visible:continue
		var distance=body.position.distance_to(game.player.position)
		var top=body.position+Vector3.UP*([2.03,2.29,3.42,2.29,4.93][body.mode]+minf(5.,distance*.021))
		if cam.is_position_behind(top):continue
		var xy=(cam.unproject_position(top)-ui.origin)/ui.scaler
		if xy.x<36. or xy.y<38. or xy.x>1564. or xy.y>857.:continue
		var c=Color(COLORS[rec.slot])
		ui.box(xy.x-55,xy.y-16,110,32,Color(.017,.084,.077,.86),13.,Color(c,.47))
		ui.label(NAMES[rec.slot]+"  "+str(roundi(distance))+"m",xy.x,xy.y,16,c)

func vec(a,i):
	return Vector3(float(a[i]),float(a[i+1]),float(a[i+2]))

func apply_event(a,silent:bool):
	var arena=game.arena
	var atlas=arena.atlas
	var tag=int(a[0])
	if tag==0:
		var inside=atlas.inside_changed_building(game.player.position)
		arena.reset(false)
		game.restore_player(inside)
		if not silent:
			game.ui.notice("同伴已复原校园",2.2)
			game.sound.play("return",-16.)
		return
	if tag==2:
		var plant=int(a[1])
		if plant<0 or plant>=game.campus.trunk_index.size():return
		if silent:game.campus.release_tree(plant)
		else:arena.green.fell(plant,vec(a,2),int(a[5]),float(a[6]))
	elif tag==3:
		var key=int(a[1])
		if key<0 or key>=arena.crates.size():return
		var c=arena.crates[key]
		if not is_instance_valid(c) or not c.visible:return
		if silent:
			c.visible=false;c.collision_layer=0;arena.broken_crates+=1
		else:arena.break_crate(c,vec(a,2),vec(a,5))
	elif tag==1:
		var point=vec(a,1)
		var dir=vec(a,4).normalized()
		var power=float(a[7])
		var kind=int(a[8])
		var n=vec(a,9).normalized()
		var radius=float(a[12])
		var first=int(a[13])==1
		var ids=[]
		var pond_burst=false
		var painted={}
		for i in range(14,a.size()):
			var k=int(a[i])
			if k<0 or k>=atlas.removed.size() or atlas.removed[k]:continue
			if k>=247711 and k<247845:pond_burst=true;continue
			atlas.remove_panel(k)
			ids.append(k)
			if kind<0:continue
			for link in range(atlas.tile_offsets[k],atlas.tile_offsets[k+1]):
				var t=atlas.links[link]
				if painted.has(t):continue
				var mi=game.campus.blocks[t].mi
				if atlas.burns.has(t):mi.set_instance_shader_parameter("scorch_b",atlas.burns[t])
				var patch=Vector4(point.x,point.y,point.z,radius*1.176+.371)
				mi.set_instance_shader_parameter("scorch_a",patch)
				painted[t]=true;atlas.burns[t]=patch
		if kind!=-2 and not pond_burst:arena.marks.stamp(point,radius,ids,atlas,kind==-1)
		if not silent and point.distance_to(game.player.position)<226.:
			if not ids.is_empty():arena.release(ids,point,dir,power,kind)
			if first and kind!=-2:
				arena.flash(point,n,power,"#ffd17f" if kind<0 else arena.TINT[kind],kind)
				if kind in [0,2]:arena.positioned.emit(point,"eruption",-11.,.89 if kind==2 else .99)
				if not ids.is_empty():arena.surface_cue(point,ids,kind==-1,0)
	arena.counter=atlas.broken+arena.broken_crates+game.campus.fallen_trees.size()

func step(dt):
	if js:stage_target()
	if not js:return
	var key=game.show+("!" if game.photo else "")
	if key!=last_state:
		last_state=key
		js.screen(key)
	var raw=js.take()
	if raw:
		var bundle=JSON.parse_string(raw)
		if bundle:
			if bundle.has("battle") and game.show=="home":
				game.battle.typed=game.battle.net.filter(str(bundle.battle))
				game.battle.open(not game.battle.typed.is_empty())
			if bundle.has("join"):join(int(bundle.join))
			if bundle.has("reseat") and active:seat=int(bundle.reseat)
			if bundle.has("exit") and active:
				leave(false);game.home()
			if bundle.has("message"):game.ui.notice(str(bundle.message),2.65)
			if active and bundle.has("lotus"):game.lotus.receive(bundle.lotus,bundle.get("lotusLag",0))
			if active and bundle.has("wx"):game.weather.receive_room(bundle.wx)
			if active and bundle.has("others"):sync_people(bundle.others)
			if active and bundle.has("events"):
				for record in bundle.events:
					if int(record[0][0])==0:incoming.clear()
					incoming.append(record)
	if active:
		var start=Time.get_ticks_usec()
		applying=true
		while not incoming.is_empty():
			var record=incoming.pop_front()
			apply_event(record[0],bool(record[1]))
			if Time.get_ticks_usec()-start>3900:break
		applying=false
		motion(dt)
		if Time.get_ticks_msec()-last_pose>=46:
			send_pose()
			last_pose=Time.get_ticks_msec()
		if game.show!="" and game.arena.enabled:game.arena.background_work()
	if Time.get_ticks_msec()>next_report:
		next_report=Time.get_ticks_msec()+420
		var box=game.arena
		var atlas=box.atlas
		var sample=[game.show,game.player.mode,game.chosen_actor,atlas.broken,game.campus.fallen_trees.size(),box.broken_crates,atlas.dirty.size(),atlas.rebuilds,atlas.file_errors,box.real_shards,people.size(),seat,Engine.get_frames_per_second(),game.active_time,box.enabled,game.player.position.x,game.player.position.z]
		if game.battle.in_mode and game.battle.sim:
			var sim=game.battle.sim;var me=sim.self_state()
			sample.append([sim.local,sim.gun(me),sim.alive,sim.winner,int(sim.elapsed*10.),me.clips[me.slot],sim.online,sim.count,me.car,sim.last_revision,me.skin,me.seat,me.kills,me.deaths,me.hp,sim.mode])

		var climate=game.weather
		sample.append({host=climate.room_host,sky=game.campus.time_id+(4 if climate.enabled else 0),revision=climate.room_rev,wet=roundi(climate.wet*100),pool=roundi(climate.pool*100)})
		if game.lotus.running:sample.append(game.lotus.status())
		var stats=JSON.stringify(sample)
		if stats!=last_data:js.report(stats);last_data=stats

func climate_changed():
	if active and js:js.weather(game.weather.room_rev,game.weather.requested)
