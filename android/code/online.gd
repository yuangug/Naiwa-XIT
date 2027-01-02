extends RefCounted
# The local player and all local contacts use 3.7.1 untouched. The wire only
# transports poses and the component ids actually removed by that simulation.
const Hero=preload("res://code/player.gd")
const COLORS=["#ffd45f","#8bf8d7","#93ccff","#ff9eab"]
const NAMES=["一号","二号","三号","四号"]
var game
var active=false
var seat=-1
var people={}
var applying=false
var last_pose=0
var mode_before=false
var incoming=[]

# The Web and Windows builds share the identical player renderer and event decoder.
const Wire=preload("res://code/room_wire.gd")
var wire
var retiring=[]
var entry=""
var hint=""
var sent_roster=-1
var copied=false
var inviting=false
var last_count=0
var server=Wire.BASE
var choices=[]

# The directory has its own non-blocking request. Listing never takes a seat.
var finder
var directory=[]
var page=0
var total=0
var selected=""
var message=""
var due=0
var got_rows=false
var public_create=false

func stop_listing():
	if finder:
		finder.close()
		finder=null

func clear_listing():
	stop_listing()
	directory.clear();selected="";page=0;total=0
	got_rows=false;message="";due=0

func reload_list():
	if game.show!="rooms" or wire or active or finder:return
	if server==Wire.PREVIOUS or server.is_empty():return
	message=""
	finder=Wire.new()
	finder.configure(server)
	finder.read_directory(page)

func paginate(delta:int):
	var target=clampi(page+delta,0,maxi(0,ceili(float(total)/4.)-1))
	if target==page:return
	stop_listing()
	page=target;selected="";directory=[];got_rows=false
	reload_list()

func directory_step():
	if game.show!="rooms" or wire or active:
		stop_listing();return
	if server==Wire.PREVIOUS or server.is_empty():return
	var now=Time.get_ticks_msec()
	if not finder:
		if now>=due:reload_list()
		return
	finder.pump()
	if not finder.error_message.is_empty():
		message="刷新失败，按 F5 重试" if not finder.error_message.contains("流量") else finder.error_message
		due=now+15000
		stop_listing();return
	if finder.listing==null:return
	var data=finder.listing
	stop_listing()
	total=data.total
	if page>0 and page*4>=total:
		page=maxi(0,ceili(float(total)/4.)-1)
		directory=[];got_rows=false;selected="";due=0
		return
	got_rows=true
	directory=data.rooms
	message=""
	if not selected.is_empty() and not can_join(selected):
		selected=""
		hint="已选房间不在当前列表，请重新选择"
	due=now+7500

func can_join(room_id:String):
	for info in directory:
		if info.code==room_id and info.count<4:return true
	return false

func pick(room_id:String):
	if wire or active:return
	if not can_join(room_id):
		hint="房间已满或关闭，请刷新后重试";reload_list();return
	entry=room_id;selected=room_id
	run_session(false)

func select_step(way:int):
	var codes=[]
	for row in directory:
		if row.count<4:codes.append(row.code)
	if codes.is_empty():return
	var pos=codes.find(selected)
	if pos==-1:pos=-1 if way>0 else 0
	selected=codes[posmod(pos+way,codes.size())]
	hint="按 Enter 加入选中的房间"

func attach(g):
	game=g
	game.arena.room=self
	server=Wire.setting()
	choices=Wire.hosts()
	if not server.is_empty() and server not in choices:choices.push_front(server)

func server_name()->String:
	if server==Wire.BASE:return "香港服"
	if server==Wire.PREVIOUS:return "原站"
	if server=="":return "配置异常"
	return server.get_slice("/",2).left(22)

func swap_host():
	if wire or active or choices.is_empty():return
	server=choices[(choices.find(server)+1)%choices.size()]
	clear_listing()
	entry=""
	hint="已切到"+server_name()+"，请和房主使用相同的服务器"

func open_lobby(reason=""):
	if active:return
	game.present("rooms")
	clear_listing()
	reload_list()
	hint=reason
	copied=false
	inviting=false

func run_session(create:bool,visible=false):
	if wire or active:return
	if not create and game.battle.redeem(entry):
		hint=game.battle.unlock_text
		entry=""
		return
	if server.is_empty():
		hint="请检查游戏目录里的联机服务器.txt"
		return
	if not create and Wire.parse_code(entry)=="":
		hint="请输入 8 位房间码，或粘贴邀请链接"
		return
	hint=""
	stop_listing()
	inviting=create
	public_create=visible and create and server!=Wire.PREVIOUS
	wire=Wire.new()
	wire.climate=game.weather
	wire.lotus=game.lotus
	wire.configure(server)
	wire.begin("" if create else Wire.parse_code(entry),game.player.avatar.index,public_create)

func paste(value:String):
	if wire or active:return
	var dest=server
	if value.contains("://"):
		dest=""
		for candidate in choices:
			if value.strip_edges().to_lower().begins_with(candidate+"?room="):
				dest=candidate
				break
		if dest=="":
			hint="邀请来自未知服务器，请核对网址"
			return
	var code=Wire.parse_code(value)
	if code.is_empty():
		hint="没有找到有效的 8 位房间码"
		return
	entry=code;hint="";selected=""
	if dest!=server:
		server=dest
		clear_listing()
		hint="邀请来自"+server_name()+"，已切换，按回车加入"

func copy_invite():
	if not active or not wire:return
	var url=wire.invite()
	if game.qa=="":
		DisplayServer.clipboard_set(url)
		copied=DisplayServer.clipboard_get()==url
	else:copied=true
	game.ui.notice("已复制邀请链接，发给朋友即可一起玩" if copied else "房间码  "+wire.code+"    ·    可手动分享",2.8)
	if game.show=="pause":game.present("")

func room_key(code:int,ctrl=false,character=0):
	if game.show=="home" and code==KEY_F2:
		open_lobby();return true
	if active and code in [KEY_F2,KEY_INSERT] and game.show in ["","pause"]:
		copy_invite();return true
	if game.show!="rooms":return false
	if code==KEY_F11:game.dispatch("full");return true
	if code==KEY_ESCAPE:click("room_cancel");return true
	if wire:return true
	if code in [KEY_ENTER,KEY_KP_ENTER]:
		if not selected.is_empty():pick(selected)
		elif not entry.is_empty():run_session(false)
		else:hint="请选建房方式，或按上下方向键选择公开房间"
	elif code==KEY_F5:reload_list()
	elif code==KEY_PAGEUP:paginate(-1)
	elif code==KEY_PAGEDOWN:paginate(1)
	elif code in [KEY_UP,KEY_DOWN]:select_step(-1 if code==KEY_UP else 1)
	elif (ctrl and code==KEY_V) or code==KEY_INSERT:
		paste(DisplayServer.clipboard_get())
	elif code in [KEY_DELETE,KEY_BACKSPACE]:
		selected=""
		entry="" if ctrl or code==KEY_DELETE else entry.left(maxi(0,entry.length()-1))
		hint=""
	elif code==KEY_TAB:
		swap_host()
	else:
		var ch=""
		if character>0 and character<128:ch=String.chr(character).to_upper()
		elif code>=KEY_KP_0 and code<=KEY_KP_9:ch=str(code-KEY_KP_0)
		elif code>=KEY_0 and code<=KEY_Z:ch=String.chr(code).to_upper()
		if ch!="" and Wire.ALPHABET.contains(ch):
			selected=""
			if entry.length()<8:entry+=ch
			hint=""
		elif ch in ["0","1","I","O"]:hint="房间码不含数字 0、1 或字母 I、O"
	return true

func click(cmd):
	if cmd.begins_with("room_pick_"):
		pick(cmd.trim_prefix("room_pick_"));return
	match cmd:
		"room_public":run_session(true,true)
		"room_refresh":reload_list()
		"room_prev":paginate(-1)
		"room_next":paginate(1)
		"room_menu":open_lobby()
		"room_server":swap_host()
		"room_cancel":
			if wire:retire()
			clear_listing()
			game.present("home")
		"room_new":run_session(true)
		"room_join":run_session(false)
		"room_paste":
			if not wire:paste(DisplayServer.clipboard_get())
		"room_clear":
			if not wire:entry="";hint="";selected=""
		"room_share":copy_invite()

func retire():
	if not wire:return
	wire.close()
	if not wire.channel.is_empty():retiring.append(wire)
	wire=null

func leaving_step():
	for w in retiring.duplicate():
		w.pump()
		if w.channel.is_empty():retiring.erase(w)

func leave():
	clear_listing()
	retire()
	if not active:return
	game.lotus.reset_room()
	game.weather.disconnect_room()
	active=false;seat=-1
	for rec in people.values():rec.body.queue_free()
	people.clear();incoming.clear()
	game.preferred=mode_before
	sent_roster=-1
	last_count=0
	entry=""
	copied=false

func publish(event):
	if active and wire and not applying:wire.publish(event)

func step(dt):
	directory_step()
	if not retiring.is_empty():leaving_step()
	if not wire:return
	var now=Time.get_ticks_msec()
	if active and now-last_pose>=44:
		send_pose()
		last_pose=now
	wire.pump()
	if not wire.error_message.is_empty():
		var reason=wire.error_message
		if active:game.home()
		else:retire()
		open_lobby(reason)
		return
	if not wire.alive:return
	if not active:
		join(wire.seat)
		sent_roster=-1
		last_count=1
		return
	if wire.jumped:
		wire.jumped=false
		seat=wire.seat
	if wire.recv_syncs!=sent_roster:
		sent_roster=wire.recv_syncs
		# A web visitor reserves a seat before campus data is ready. The
		# bootstrap pose is not a spawn point and must not become a ghost.
		var ready=[]
		for row in wire.roster:
			if row[2][0]==86.44 and row[2][1]==-2.85 and row[2][2]==183.81:continue
			ready.append(row)
		sync_people(ready)
		if not wire.notice.is_empty():
			game.ui.notice(wire.notice,2.15)
			wire.notice=""
		elif ready.size()+1!=last_count and sent_roster>0:
			game.ui.notice(("同伴已加入" if ready.size()+1>last_count else "同伴已离开")+"    ·    %d / 4 人"%(1+ready.size()),1.6)
		last_count=ready.size()+1
	if not wire.inbox.is_empty():
		for item in wire.inbox:
			if int(item[0][0])==0:incoming.clear()
			incoming.append(item)
		wire.inbox.clear()
	if not incoming.is_empty():
		var start=Time.get_ticks_usec()
		applying=true
		while not incoming.is_empty():
			var record=incoming.pop_front()
			apply_event(record[0],bool(record[1]))
			if Time.get_ticks_usec()-start>3900:break
		applying=false
	motion(dt)
	if game.show!="" and game.arena.enabled:game.arena.background_work()

func join(index):
	if active:return
	seat=index
	active=true
	mode_before=game.preferred
	game.preferred=true
	game.start_game()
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
	game.ui.notice(NAMES[seat]+"玩家　·　F2 邀请朋友，R 一起复原校园",3.28)
	last_pose=0
	send_pose()

func send_pose():
	var h=game.player
	var p=h.rig.global_position
	var r=h.rig.global_rotation
	var pose=[p.x,p.y,p.z,r.y,r.x,r.z,h.mode,h.avatar.index,h.speed,h.steering,h.blade.rotation.x if h.mode==2 else h.velocity.y,game.arena.weapon]
	wire.frame_pose=pose

func panels(ids,at:Vector3,dir:Vector3,power:float,kind:int,normal:Vector3,radius:float):
	if not active or applying or not wire:return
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


func climate_changed():
	if wire:
		wire.next_sync=0
		wire.last_moved=Time.get_ticks_msec()
