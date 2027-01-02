extends RefCounted
# Touch state is sampled with simulation updates. It never sends raw UI events to other players.
var g
var bridge
var stick=Vector2.ZERO
var hold=0
var watch=0
var installed=0
var saved={}
var last_hud=""
var ground_high=false
var stream_errors=0
var peak=0
var elapsed=0.
var quality=1
var action_keys={"walk":KEY_1,"car":KEY_2,"dozer":KEY_3,"glide":KEY_4,"plane":KEY_8,
	"wep0":KEY_5,"wep1":KEY_6,"wep2":KEY_7,"mode":KEY_TAB,"map":KEY_M,
	"actors":KEY_C,"jump":KEY_SPACE,"blade":KEY_B,"gear":KEY_G,"flap":KEY_B,
	"life":KEY_O,"use":KEY_U,"hour":KEY_T,"view":KEY_V,"pause":KEY_ESCAPE,
	"reset":KEY_R,"recover":KEY_G,"first":KEY_H,"help":KEY_F1,"headlight":KEY_L,
	"eat":KEY_X,"read":KEY_Z,"chat":KEY_Y,"visit":KEY_L,"exit":KEY_ESCAPE,"start":KEY_ENTER,"prev":KEY_LEFT,"next":KEY_RIGHT,"tour":KEY_I,
	"music":KEY_F2,"runway":KEY_9,"air":KEY_8,"airstrip":KEY_0,"time":KEY_Y,"destination":KEY_N}

func attach(main):
	g=main
	bridge=JavaScriptBridge.get_interface("xit")
	if not bridge:return
	quality=clampi(int(bridge.tier),0,2)
	g.campus.settings(quality)
	Engine.max_fps=[30,30,45][quality]
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func get_res(tile:int,bytes:PackedByteArray,tag:String):
	if bytes.size()<16 or bytes.slice(0,4).get_string_from_ascii()!="RSCC":return null
	var filename="/tmp/xit_"+str(tile)+tag+".res"
	var handle=FileAccess.open(filename,FileAccess.WRITE)
	if handle==null:return null
	handle.store_buffer(bytes)
	handle.close()
	var resource=ResourceLoader.load(filename,"",ResourceLoader.CACHE_MODE_IGNORE)
	DirAccess.remove_absolute(filename)
	return resource

func replace_detail(id:int):
	var tile=absi(id)
	var atlas=g.arena.atlas
	if not g.campus.blocks.has(tile) or atlas.damaged.has(tile) or atlas.dirty.has(tile):return false
	var rec=g.campus.blocks[tile]
	if id<0:
		if saved.has(tile):
			var old=saved[tile]
			rec.original=old[0];rec.mi.mesh=old[0]
			if rec.collider and old[1]:
				rec.shape=old[1];rec.collider.shape=old[1]
			saved.erase(tile)
		return true
	if saved.has(tile):return true
	var buffer=bridge.high(tile)
	if not buffer:return false
	var raw=JavaScriptBridge.js_buffer_to_packed_byte_array(buffer)
	if raw.size()<24:return false
	var end=int(raw.decode_u32(0))+4
	if end>raw.size():return false
	var m=get_res(tile,raw.slice(4,end),"m")
	if not m is ArrayMesh:
		stream_errors+=1;return false
	for k in m.get_surface_count():
		var mat=int(m.surface_get_name(k))
		if mat<0 or mat>=g.campus.lm.size():return false
		m.surface_set_material(k,g.campus.lm[mat])
	if g.campus.Apron.active(tile,g.campus.apron_tiles):m=g.campus.Apron.mesh(m)
	g.campus.space.base_for_detail(tile)
	saved[tile]=[rec.original,rec.shape]
	rec.original=m;rec.mi.mesh=m
	if rec.collider and end<raw.size():
		var shape=get_res(tile,raw.slice(end),"p")
		if shape is Shape3D:
			if g.campus.Apron.active(tile,g.campus.apron_tiles):shape=g.campus.Apron.shape(shape)
			rec.collider.shape=shape;rec.shape=shape
	installed+=1
	return true

func sample(d):
	if hold&1:d.fast=true
	if hold&2:d.brake=true
	if hold&4:d.rise=1.
	if hold&8:d.rise=-1.
	if hold&32:d.gun=true
	if hold&64:d.rudder=-1.
	if hold&128:d.rudder=1.
	if hold&256:d.stick=-1.
	if hold&512:d.stick=1.
	if absf(stick.x)>.01 or absf(stick.y)>.01:
		d.x=stick.x;d.z=stick.y
	if hold&16:
		g.wait_release=false
		g.pulse()
	return d

func touch_step(dt):
	if not bridge:return
	elapsed+=dt
	g.campus.space.follow(g.player.position)
	g.campus.space.pump()
	var desired_far=[275.,389.,546.][quality]+clampf(g.cam.position.y-9.,0.,655.)*3.2
	if g.player.mode==4:desired_far=maxf(1150.,desired_far)
	if not g.lotus.running and absf(g.cam.far-desired_far)>16.:g.cam.far=desired_far
	var raw=bridge.controls()
	if raw:
		var msg=JSON.parse_string(raw)
		if msg is Array and msg.size()==6:
			stick=Vector2(msg[0],msg[1]).limit_length()
			hold=int(msg[2])
			if g.lotus.running:
				g.lotus.drag(Vector2(msg[3],msg[4]))
			elif g.show=="":
				var delta=Vector2(msg[3],msg[4])
				if delta.length_squared()>0.:
					if g.player.mode==4 and not (hold&2048):
						g.player.wing.pitch_input(delta.y)
					else:
						if g.life.track.active:g.life.track.turn_free=1.28
						if g.battle.in_mode:g.battle.rotate(delta)
						else:g.cam.steer(delta)
				g.cam.focus_aim=bool(hold&1024)
			for cmd in msg[5]:
				if g.lotus.running:g.lotus.tap(cmd)
				elif cmd=="battle":g.battle.open()
				elif cmd.begins_with("br/") and g.battle.in_mode:
					var op=cmd.get_slice("/",1)
					if op=="pause":g.battle.pause()
					elif op=="score":g.battle.scores()
					elif op=="map":g.battle.show_map()
					elif op=="focus":g.battle.focus=true
					elif op=="drag":g.battle.rotate(Vector2(float(cmd.get_slice("/",2)),float(cmd.get_slice("/",3))))
					elif op in ["use","reload","med","swap","inspect","jump","back"]:g.battle.key({"use":KEY_F,"reload":KEY_R,"med":KEY_H,"swap":KEY_Q,"inspect":KEY_I,"jump":KEY_SPACE,"back":KEY_ESCAPE}[op])
				elif cmd=="suspend" and g.show=="":
					if g.battle.active:g.battle.pause()
					else:g.present("pause")
				elif cmd=="fire" and g.show=="":
					g.wait_release=false;g.pulse()
				elif cmd in ["home","mode0","mode1","damp","about","city","start","actors","sound","tour","map","back"]:
					if cmd in ["mode0","mode1","start"] and g.show!="home":continue
					g.dispatch(cmd)
				elif cmd=="gun_tap" and g.show=="" and g.player.mode==4:
					g.gun_tap=true
				elif cmd in ["t0","t1","t2"]:
					quality=int(cmd[1]);g.campus.settings(quality)
					Engine.max_fps=[30,30,45][quality]
				elif cmd.begins_with("site/") and g.show=="map":
					var stop=cmd.trim_prefix("site/")
					if stop in g.tour.TRAIL.slice(0,25):g.tour.go(g,stop)
				elif cmd.begins_with("chair/") and g.show=="" and g.life.seats.enabled:
					var key={"chair/l":KEY_LEFT,"chair/r":KEY_RIGHT,"chair/u":KEY_UP,"chair/d":KEY_DOWN}.get(cmd)
					if key!=null:g.life.key(key)
				elif cmd.begins_with("go/") and g.show=="map":
					var slot=int(cmd.trim_prefix("go/"))
					if slot>=0 and slot<g.route.spots.size():g.dispatch("goto"+str(slot))
				elif cmd.begins_with("actor/") and g.show=="actors":
					var slot=int(cmd.trim_prefix("actor/"))
					if slot>=0 and slot<g.player.avatar.avatars.size():g.dispatch("pick"+str(slot))
				elif cmd.begins_with("tap/") and g.show!="":
					var parts=cmd.split("/")
					if parts.size()==3:
						g.ui.handle_mouse(g.ui.size*Vector2(float(parts[1]),float(parts[2])))
				elif action_keys.has(cmd):g.handle_key(action_keys[cmd])
	if g.show!="":stick=Vector2.ZERO;hold=0
	if elapsed>.125:
		elapsed=0.
		var p=g.player
		var mode=p.mode
		var a=g.arena
		var place=g.route.near_name
		if g.route.on_gate_apron(p.position):place=g.route.spots[g.route.GATE].title
		elif not g.campus.city.inside(p.position):place=g.campus.city.street.left(12) if g.campus.city.street!="" else "集美 · 校外"
		var hud=JSON.stringify([g.show,mode,a.enabled,a.weapon,(4 if g.weather.enabled and g.campus.time_id!=3 else 5 if g.weather.enabled else g.campus.time_id),place,roundi(absf(p.speed)*3.6),roundi(p.air_height) if mode==3 else roundi(p.position.y),a.atlas.broken+a.broken_crates,g.campus.fallen_trees.size(),Engine.get_frames_per_second(),saved.size(),installed,stream_errors,g.player.avatar.index,roundi(Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.),roundi(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),roundi(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),roundi(p.boost),p.wing.gear_down if mode==4 else false,roundi(p.position.x),roundi(p.position.z),g.preferred,roundi(g.cam.yaw*57.2958),g.room.active,g.life.panel,g.cam.focus_aim,g.slow_motion,p.avatar.title,g.sound.muted,roundi(maxf(0.,p.air_height)) if mode==4 else 0,a.shots,g.cam.reduce,p.wing.flap_level if mode==4 else 0,g.campus.space.active.size(),g.campus.space.loads,g.campus.space.frees,g.campus.space.city_visible,g.campus.space.failures,g.life.here,not g.life.meal.is_empty(),g.life.loan>=0 or g.life.seats.enabled,g.life.action_label() if g.life.here!="" else "",g.ui.alert if g.ui.alert_time>0. else ""])
		if g.lotus.running:
			var state=["lotus",g.lotus.boss.phase,g.lotus.paused,g.lotus.dead or g.lotus.boss.ended]
			hud=hud.left(-1)+","+JSON.stringify(state)+"]"
		elif g.battle.in_mode:
			var extra=[1,g.battle.active,g.battle.watching, g.battle.sim.local if g.battle.sim else -1]
			hud=hud.left(-1)+","+JSON.stringify(extra)+"]"
		if hud!=last_hud:bridge.hud(hud);last_hud=hud
		if g.show in ["","home"]:bridge.nearby(p.position.x,p.position.y,p.position.z,mode,quality)
	if g.show in ["","home"] and g.arena.atlas.dirty.is_empty():
		var id=int(bridge.detail())
		if id:
			var ok=replace_detail(id)
			bridge.installed(id,ok)
