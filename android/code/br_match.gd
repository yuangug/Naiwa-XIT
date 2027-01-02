extends Node
const Rules=preload("res://code/br_rules.gd")
const A=preload("res://code/br_arsenal.gd")
const Stage=preload("res://code/br_stage.gd")
const Field=preload("res://code/br_fieldview.gd")
const Network=preload("res://code/br_net.gd")
const Screen=preload("res://code/br_screen.gd")
var g
var net
var screen
var phone=false
var in_mode=false
var active=false
var stage
var field
var sim
var pair=false
var area=0
var random_area=true
var previous_area=-1
func pick_area():
	if not random_area:return area
	var count=Rules.Map.REGIONS.size()
	var chosen=randi_range(0,count-1 if previous_area<0 else count-2)
	if previous_area>=0 and chosen>=previous_area:chosen+=1
	return chosen
var public_room=true
var gear=0
var typed=""
var focus=false
var drag=false
var tracking=0.
var sampled=.0
var hint=""
var hint_timer=.0
var last_event=0
var prompt=[]
var toast=""
var toast_time=.0
var feed=[]
var reports={}
var own_report=-10.
var flash=.0
var tag=.0
var critical=false
var dmg=0
var sting=.0
var watching=0
var spectate=.0
var result_wait=.0
var last_car=-1
var view_lag=.0
var near_at=.0
var travelled=.0
var walk=.0
var kickback=.0
var aim=false
var sprinting=false
var world_time=.0
var airborne=false
var touch_fire=false
var opened=.0
var now=.0
const Formats=preload("res://code/br_modes.gd")
const Portrait=preload("res://code/br_portrait.gd")
var previous_mask=-1
var mode=4
var seat=0
var skin=0
var unlocked=0
var available_skins=range(9)
var unlock_text=""
var unlock_until=.0
func restore_unlocks():
	var mask=0
	if net.bridge:
		mask=int(Engine.get_singleton("JavaScriptBridge").eval("(()=>{try{return Number(localStorage.getItem('xit-br-looks-v1'))||0}catch{return 0}})()",true))
	elif FileAccess.file_exists("user://looks380.cfg"):
		var f=FileAccess.open("user://looks380.cfg",FileAccess.READ)
		if f:mask=int(f.get_as_text())
	unlocked=mask&3
	rebuild_choices()
func rebuild_choices():
	available_skins=range(9)
	for i in 2:
		if unlocked&(1<<i):available_skins.append(9+i)
func redeem(code):
	var key=["66666666","86868686"].find(str(code).strip_edges())
	if key<0:return false
	var had=unlocked&(1<<key)
	unlocked|=1<<key
	skin=9+key;rebuild_choices()
	var stored=false
	if net.bridge:
		stored=bool(Engine.get_singleton("JavaScriptBridge").eval("(()=>{try{localStorage.setItem('xit-br-looks-v1','"+str(unlocked)+"');return true}catch{return false}})()",true))
	elif g.qa=="" or OS.get_environment("XIT_LOOK_TEST")=="1":
		var f=FileAccess.open("user://looks380.cfg",FileAccess.WRITE)
		if f:f.store_string(str(unlocked));f.close();stored=true
	typed="";focus=false
	unlock_text=("已选择  " if had else "已解锁  ")+Formats.MODELS[skin]+("    ·    组队准备中可选" if stored else "    ·    本次有效")
	unlock_until=now+5.
	g.sound.play("stamp",-14.,1.2)
	return true
var portrait
var score_from=""
var active_life=0
var was_down=false
var last_alive_time=0.
var private_prep=false
var format_open=false
var take_ready=false
var next_scroll=0
var dropheight=.0
var checking=false
var safe=true
var input_fire=false
var auto_spin=true
var watchdog=.0
var vehicle_heading=0.
var car_view=.0
var remote_notice=false
var quality=0
var fall_wait=.0
var last_pose=.0
var key_timer=.0
var last_ready=false
var last_med=.0
var sfx_pending=[]
var impact_point=Vector3.ZERO
var rejected=false
var direct=""
func setup(game,handheld=false):
	g=game;phone=handheld
	screen=Screen.new();screen.b=self
	net=Network.new();add_child(net);net.setup(g);restore_unlocks()
	if OS.has_feature("web") and net.bridge:
		if net.invited!="":
			typed=net.invited;call_deferred("open",true)
		elif str(net.bridge.location.search).contains("survival=1"):call_deferred("open",false)
func open(invite=false):
	if in_mode or g.room.active or not g.loaded or g.show!="home":return
	in_mode=true
	opened=now
	focus=false;last_ready=false;auto_spin=true
	g.life.leave_world_action();g.tour.active=""
	g.present("br_lobby");g.sound.play("select",-17.)
	net.fresh()
	if net.bridge:
		restore_unlocks()
		var local_key=Engine.get_singleton("JavaScriptBridge").eval("(()=>{const k=window.__brReward||'';window.__brReward='';return k})()",true)
		if local_key:redeem(local_key)
	if invite and typed.length()==6:net.join(typed)
	else:net.directory()
func equip_stage():
	if stage:return
	stage=Stage.new();add_child(stage);stage.init(g,phone)
func clear_stage():
	if not stage:return
	stage.toggle(false);stage.queue_free();stage=null
	if previous_mask>=0:
		g.cam.cull_mask=previous_mask;previous_mask=-1
func cue(text,seconds=1.86):
	toast=text;toast_time=seconds
func quit(to_lobby=true):
	net.leave()
	if field:field.queue_free();field=null
	clear_stage()
	sim=null;active=false;in_mode=false
	g.cam.near=.051;g.cam.focus_aim=false;g.cam.fov=61.5
	g.campus.set_activity(false);g.campus.passers.visible=true
	g.player.avatar.visible=true;g.player.rig.visible=true;g.player.visible=true
	g.cam.sandbox=false
	typed="";focus=false;drag=false;input_fire=false;last_car=-1
	private_prep=false;format_open=false;remove_portrait()
	g.jumped=false;g.ui.alert_time=.0
	g.home()
	if to_lobby:open()
func new_game(online=false):
	if active:return
	var seed_id=net.match_seed if online else randi_range(1,900000000)
	area=net.zone if online else pick_area()
	previous_area=area
	mode=net.mode if online else mode
	pair=Formats.SIZE[mode]>1
	private_prep=false;format_open=false;remove_portrait()
	seat=clampi(seat,0,Formats.LIMIT[mode]-1)
	active_life=0;was_down=false;score_from=""
	if not online:net.leave()
	var slot=net.slot if online else 0
	gear=0;last_event=0;last_car=-1;aim=false;input_fire=false
	reports.clear();own_report=-10.;feed=[];prompt=[];toast="";toast_time=.0;result_wait=.0;touch_fire=false
	flash=0.;sting=0.;tag=0.;dmg=0;near_at=.0;watchdog=.0;spectate=.0;remote_notice=false;key_timer=0.
	sfx_pending=[];tracking=.0;fall_wait=.0;walk=0.
	in_mode=true;active=true
	sim=Rules.new()
	sim.init(g.campus,seed_id,area,pair,net.count if online else 1,slot,not online or net.leader,online,mode,net.people if online else [[seat,skin]])
	watching=slot;take_ready=false
	g.arena.set_mode(false);g.cam.sandbox=false
	g.campus.set_light(g.weather.room_sky%4 if online and g.weather.room_rev>=0 else 0);g.campus.set_activity(true);g.campus.passers.visible=false
	g.cam.near=.034;g.present("");g.jumped=false
	g.ui.alert_time=0.
	var me=sim.self_state()
	g.player.set_spawn(me.pos,me.yaw,0)
	g.player.avatar.visible=false;g.player.rig.visible=false;g.player.contact.visible=false
	g.cam.align(me.yaw,-.449)
	me.pitch=g.cam.pitch
	equip_stage()
	field=Field.new();add_child(field)
	field.setup(g,sim,stage.rack,phone)
	g.sound.play("resume",-16.)
	set_camera(.016)
func watch_next():
	if not active:return
	var self_s=sim.self_state()
	for t in 2:
		for j in range(1,sim.N+1):
			var id=posmod(watching+j,sim.N)
			var s=sim.seats[id]
			if s.hp<=0.:continue
			if t==0 and s.team!=self_s.team:continue
			watching=id;g.cam.align(s.yaw,s.pitch)
			stage.hand.look=0.;stage.hand.aim=0.
			return
func prepare():
	private_prep=true;format_open=false
	seat=clampi(seat,0,Formats.LIMIT[mode]-1)
	net.leave();g.present("br_wait")
func remove_portrait():
	if portrait:portrait.queue_free();portrait=null
func scores():
	if not active:return
	if g.show=="br_scores":panel(score_from);return
	if g.show not in ["","br_result","br_pause"]:return
	score_from=g.show;panel("br_scores")
func respawn_camera():
	var own=sim.self_state()
	if own.hp<=0.:
		was_down=true
		return
	if was_down or active_life!=own.deaths:
		was_down=false;active_life=own.deaths;watching=sim.local
		spectate=.0;prompt=[];near_at=.0;last_car=-1;take_ready=false;walk=.0
		last_alive_time=now;input_fire=false;aim=false;touch_fire=false;tag=.0;sting=.0;kickback=.0
		g.cam.focus_aim=false;g.jumped=false;g.wait_release=false
		g.cam.align(own.yaw,own.pitch);g.player.set_spawn(own.pos,own.yaw,0)
		g.player.avatar.visible=false;g.player.rig.visible=false;g.player.contact.visible=false
		g.player.visible=true;stage.hand.look=.0;stage.hand.aim=.0;stage.hand.kick=.0
		stage.hand.switching=.24;stage.hand.pulse=10.
		g.sound.play("resume",-15.)
func show_map():
	if active and g.show in ["","br_map"]:panel("" if g.show=="br_map" else "br_map")
func panel(name):
	input_fire=false;touch_fire=false;aim=false;g.jumped=false
	g.present(name)
	if name!="" and stage and stage.hand:stage.hand.look=.0
func pause():
	if not active:return
	if g.show=="" or g.show=="br_map":panel("br_pause")
	elif g.show=="br_pause":panel("")
func key(code,ctrl=false,unicode=0):
	if not in_mode:
		if g.show=="home" and code==KEY_B:open();return true
		return false
	if code==KEY_F11:return false
	if g.show=="br_lobby":
		if code==KEY_ESCAPE:quit(false)
		elif code==KEY_BACKSPACE:typed=typed.left(maxi(0,typed.length()-1));focus=true
		elif code==KEY_ENTER or code==KEY_KP_ENTER:
			if focus and typed!="":act("br_join")
			elif not net.opening:prepare()
		elif ctrl and code==KEY_V:
			typed=net.filter(DisplayServer.clipboard_get(),true);focus=true
		elif focus and unicode>0 and unicode<128:typed=net.filter(typed+String.chr(unicode),true)
		elif code==KEY_I:act("br_gear")
		return true
	if g.show=="br_gear":
		if code in [KEY_ESCAPE,KEY_BACKSPACE]:act("br_return")
		elif code in [KEY_A,KEY_LEFT]:set_gear(posmod(gear-1,6))
		elif code in [KEY_D,KEY_RIGHT]:set_gear(posmod(gear+1,6))
		elif code>=KEY_1 and code<=KEY_6:set_gear(code-KEY_1)
		elif code==KEY_SPACE:act("br_center")
		return true
	if g.show=="br_wait":
		if format_open:
			if code==KEY_ESCAPE:format_open=false
			return true
		if code==KEY_ESCAPE:act("br_leave")
		elif code==KEY_ENTER:act("br_start")
		elif code==KEY_C:act("br_copy")
		elif code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:act("br_skin_"+str(available_skins[posmod(available_skins.find(skin)+(-1 if code in [KEY_LEFT,KEY_A] else 1),available_skins.size())]))
		return true
	if active and code==KEY_TAB:scores();return true
	if g.show=="br_scores":
		if code in [KEY_ESCAPE,KEY_ENTER]:scores()
		return true
	if g.show=="br_result":
		if code==KEY_ESCAPE:quit(false)
		elif code==KEY_ENTER:act("br_again")
		return true
	if not active:return true
	if code==KEY_ESCAPE:
		if remote_notice:quit(true)
		elif g.show=="br_map":show_map()
		else:pause()
		return true
	if code==KEY_M:show_map();return true
	if g.show!="":return true
	if sim.online and code==KEY_T:g.weather.advance();return true
	if sim.online and code==KEY_COMMA:g.weather.toggle();return true
	if code==KEY_F2 and sim.online:act("br_copy");return true
	if sim.self_state().hp<=0.:
		if code==KEY_SPACE:watch_next()
		return true
	match code:
		KEY_SPACE:g.jumped=true
		KEY_F,KEY_E:interact()
		KEY_1:use(Rules.EQUIP,0)
		KEY_2:use(Rules.EQUIP,1)
		KEY_Q:use(Rules.CYCLE)
		KEY_R:use(Rules.FILL)
		KEY_H,KEY_3:use(Rules.USE)
		KEY_I,KEY_V:inspect()
	return true
func use(op,arg=0):
	if not active or g.show!="" or sim.finished:return false
	var accepted=sim.cmd(op,arg)
	if accepted:
		stage.hand.look=.0
		return true
	if sim.elapsed<0.:return false
	var p=sim.self_state()
	if op==Rules.FILL and sim.gun(p)>=0 and p.reload<=0.:
		cue("弹药已用完" if p.ammo[p.slot]<=0 else "弹匣已满",1.13)
	elif op==Rules.USE and p.heal<=0.:cue("没有急救包" if p.med==0 else "当前无需治疗")
	elif op==Rules.PICK:cue("暂时无法拾取，检查弹药和背包余量")
	elif op==Rules.EXIT:cue("车门旁空间不足，请先移动车辆")
	return false
func inspect():
	if not active or g.show!="":return
	var s=sim.self_state()
	if sim.gun(s)<0:cue("先点拾取，装备地上的武器" if phone else "先靠近地上的枪械，按 F 拾取");return
	if s.car<0 and s.reload<=0. and s.heal<=0. and not aim:
		stage.hand.check()
		g.sound.play("swish",-21.,.76)
func interact():
	if sim.elapsed<0.:
		if sim.elapsed> -1.35:take_ready=true
		return
	var what=sim.near(sim.self_state())
	if what.is_empty():cue("靠近物资或停放的载具再使用",1.21)
	else:use(what[0],what[1])
func fire():
	if not active or g.show!="" or sim.finished or sim.elapsed<0.:return
	var s=sim.self_state()
	if s.hp<=0. or s.car>=0:return
	if sim.gun(s)<0:
		if toast_time<=0.:cue("靠近光点后点拾取" if phone else "靠近光点，按 F 拾取武器")
		return
	if s.clips[s.slot]==0:
		if s.reload<=0. and s.ammo[s.slot]>0:sim.cmd(Rules.FILL)
		elif s.ammo[s.slot]==0 and toast_time<=0.:cue("弹药耗尽，请切枪" if phone else "弹药耗尽，按 Q 切换武器")
		return
	if not sim.cmd(Rules.FIRE,int(aim)):return
	if not sim.host:shot_local(sim.gun(s),s.clips[s.slot]-1)
func shot_local(id,clip):
	own_report=now
	stage.hand.take(id)
	stage.hand.launch(clip)
	var recoil=A.KICK[id]*(.54 if g.cam.reduce else 1.)*(.78 if aim else 1.)
	kickback+=recoil*.72
	g.cam.pitch=minf(g.cam.pitch+recoil,1.204)
	g.cam.yaw+=sin(stage.hand.shots*1.839)*recoil*.31
	g.sound.play("br_fire"+str(id),-8.,.98+sin(stage.hand.shots*5.3)*.024)
func set_gear(n):
	gear=posmod(n,6)
	stage.hand.yaw=0.;stage.hand.lift=0.;stage.hand.zoom=1.
	auto_spin=true;sampled=now
	g.sound.play("select",-18.)
func act(command):
	if command=="br_open":open();return true
	if not in_mode:return false
	if command=="full":return false
	if command=="br_weather" and active and sim.online:g.weather.advance();return true
	if command=="br_resume":panel("");return true
	if command=="br_quit":quit(false);return true
	if command=="br_leave":quit(true);return true
	if command=="br_map":show_map();return true
	if command=="br_mute":g.mute=not g.sound.muted;g.sound.mute(g.mute);g.save();return true
	if command=="br_copy":
		if net.joined:net.copy();cue("已复制邀请链接 · 房间 "+net.room)
		return true
	if command=="br_again":
		var offline=not sim.online
		quit(true)
		if offline:prepare()
		return true
	if format_open and not (command=="br_choose" or command.begins_with("br_mode_")):return true
	if command=="br_start":
		if private_prep:new_game()
		elif net.leader:net.start()
		return true
	if command=="br_scores":scores();return true
	if command=="br_choose":
		if g.show=="br_wait" and (private_prep or net.leader):format_open=not format_open
		return true
	if command.begins_with("br_mode_"):
		var value=clampi(int(command.get_slice("_",2)),0,8)
		if g.show=="br_lobby" or private_prep:
			mode=value;seat=mini(seat,Formats.LIMIT[mode]-1);pair=Formats.SIZE[mode]>1
		elif net.leader:net.select({mode=value})
		format_open=false;return true
	if g.show=="br_wait":
		if command.begins_with("br_seat_"):
			var index=clampi(int(command.get_slice("_",2)),0,Formats.LIMIT[mode]-1)
			if private_prep:seat=index
			else:net.select({seat=index})
		elif command.begins_with("br_skin_"):
			var selected=int(command.get_slice("_",2))
			if not selected in available_skins:return true
			skin=selected
			if net.joined:net.select({skin=skin})
		elif command=="br_turn":
			if portrait:portrait.spin=not portrait.spin
		return true
	if command=="br_return":
		clear_stage();g.present("br_lobby");drag=false;return true
	if command.begins_with("br_weapon_"):set_gear(int(command.get_slice("_",2)));return true
	if command=="br_center":set_gear(gear);return true
	if command=="br_spin":auto_spin=not auto_spin;return true
	if command=="br_zoom_in":stage.hand.zoom=minf(1.76,stage.hand.zoom*1.12);return true
	if command=="br_zoom_out":stage.hand.zoom=maxf(.62,stage.hand.zoom/1.12);return true
	if command=="br_watch":watch_next();return true
	if g.show!="br_lobby" or net.opening:return true
	focus=command=="br_code"
	if command=="br_random":random_area=true
	if command.begins_with("br_zone_"):
		random_area=false
		area=clampi(int(command.get_slice("_",2)),0,5)
	if command.begins_with("br_room_"):typed=command.get_slice("_",2);net.join(typed)
	match command:
		"br_gear":
			equip_stage();g.present("br_gear");set_gear(gear)
			previous_mask=g.cam.cull_mask;g.cam.cull_mask=0
		"br_solo":prepare()
		"br_code":
			if phone and net.bridge:
				var code=net.bridge.prompt("输入六位房间码或邀请链接",typed)
				if code!=null:typed=net.filter(str(code),true)
		"br_join":
			if not redeem(typed):net.join(typed)
		"br_create":net.create(mode,pick_area(),public_room)
		"br_public":public_room=not public_room
		"br_ffa":pair=false
		"br_pair":pair=true
		"br_refresh":net.directory();next_scroll=0
		"br_scroll":next_scroll=0 if next_scroll+3>=net.listed.size() else next_scroll+3
	return true
func rotate(delta):
	if active and g.show=="":
		var scale=(.235 if sim.gun(sim.self_state())==4 else .55) if aim else 1.
		g.cam.steer(delta*scale)
		stage.hand.turn=(stage.hand.turn+delta*.012).limit_length(.94)
		if sim.self_state().car>=0:car_view=1.5
	elif g.show=="br_gear" and stage:
		stage.hand.yaw+=delta.x*.0085
		stage.hand.lift=clampf(stage.hand.lift+delta.y*.0093,-1.45,1.45)
		auto_spin=false
func input(e):
	if not in_mode:return false
	if e is InputEventKey and e.pressed and not e.echo:
		var code=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		return key(code,e.ctrl_pressed or e.meta_pressed,e.unicode)
	if e is InputEventMouseMotion:
		if g.show=="br_gear" and drag:rotate(e.relative)
		elif g.show=="br_wait" and drag and portrait:portrait.rotate_by(e.relative.x)
		elif g.show=="":
			if g.initial_mouse:g.initial_mouse=false
			else:rotate(e.relative)
	elif e is InputEventMouseButton:
		if g.show=="br_gear":
			if e.button_index==MOUSE_BUTTON_LEFT:drag=e.pressed
			if e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_UP:act("br_zoom_in")
			if e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_DOWN:act("br_zoom_out")
		if g.show=="br_wait" and e.button_index==MOUSE_BUTTON_LEFT:
			var point=(e.position-g.ui.origin)/g.ui.scaler
			drag=e.pressed and point.x>1020. and point.y<530.
		if active and g.show=="":
			if e.button_index==MOUSE_BUTTON_RIGHT:g.cam.focus_aim=e.pressed
			if e.button_index==MOUSE_BUTTON_LEFT:
				input_fire=e.pressed
				if input_fire:g.initial_mouse=false;g.wait_release=false;fire()
			if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:use(Rules.CYCLE)
	return true
func sound_later(code,delay,pitch=1.):
	sfx_pending.append([code,now+delay,pitch])
func feedback():
	for item in sim.events:
		if item[0]<=last_event:continue
		last_event=item[0]
		var id=item[2];var value=item[3]
		var mine=id==sim.local
		var actor=sim.seats[id] if id>=0 and id<sim.N else null
		match item[1]:
			1:
				if mine:
					cue("已拾取   "+A.NAMES[value],1.36)
					g.sound.play("br_pick",-11.)
					near_at=0.
			2:
				if mine:g.sound.play("br_pick",-15.,.87)
			3:
				if mine:
					g.sound.play("br_release",-10.)
					sound_later("br_insert",A.RELOAD[value]*.692,.9+.043*value)
			4:
				if mine:g.sound.play("swish",-16.)
			5,6:
				if mine:g.sound.play("switch",-14.);near_at=0.
			7:
				if actor and id!=watching and actor.pos.distance_to(sim.seats[watching].pos)<=115.:
					reports[id]=[actor.pos,now,actor.team==sim.seats[watching].team]
				if mine and sim.host:shot_local(value,item[4])
				elif not mine and actor:
					if id==watching and stage.hand.id==value:stage.hand.launch(item[4])
					var dist=actor.pos.distance_to(g.cam.position)
					if dist<104.:
						g.sound.at(sim.eye(actor),"br_fire"+str(value),-13.-clampf(dist*.24,1.,28.),.923+sin(id*9.)*.04)
				if actor and field:
					var hit=Vector3(item[5],item[6],item[7])*.05
					if not mine or not aim:field.trace(sim.barrel(actor)+sim.direction(actor.yaw,actor.pitch)*.3,hit)
			8:
				if mine:
					tag=.255;dmg=item[4];critical=bool(item[5])
					g.sound.play("br_hit",-12.,1.263 if critical else 1.)
				if value==sim.local:
					sting=.37
					if actor:impact_point=actor.pos
					g.sound.play("bump",-18.,1.35)
			9:
				feed.push_front([sim.label(id),sim.label(value),id==sim.local,value==sim.local,4.9])
				if feed.size()>3:feed.pop_back()
				if mine:
					cue("击杀   "+sim.label(value)+"   +1",1.34);g.sound.play("stamp",-16.)
				if value==sim.local:
					spectate=.71
					if g.show=="" or g.show=="br_map":panel("")
					input_fire=false;g.player.visible=false
			10:
				if sim.self_state().rank==1:g.sound.play("stamp",-10.)
			11:
				if mine:g.sound.play("br_lock",-12.)
			12:
				if mine:g.sound.play("stamp",-17.,1.26)
			13:
				cue("玩家 %02d 离线，电脑已接管"%(id+1))
	for k in range(sfx_pending.size()-1,-1,-1):
		var fx=sfx_pending[k]
		if sim.self_state().reload<=0. or sim.self_state().hp<=0.:sfx_pending.remove_at(k);continue
		if now>=fx[1]:
			g.sound.play(fx[0],-11.,fx[2]);sfx_pending.remove_at(k)
func physics(dt):
	if not active or sim==null or sim.finished:return
	if not sim.online and (g.show=="br_pause" or g.show=="br_scores" and score_from=="br_pause"):return
	sim.step(dt)
	feedback();respawn_camera()
	var me=sim.self_state()
	if sim.finished or sim.elapsed<0. or me.hp<=0.:return
	if take_ready:take_ready=false;interact()
	var p=g.player
	var cam=g.cam
	if me.car!=last_car or p.position.distance_to(me.pos)> (12.5 if me.car>=0 else 4.72):
		var version=sim.field.parking[me.car].type if me.car>=0 else 0
		p.set_spawn(me.pos,me.yaw,version);cam.align(me.yaw,me.pitch)
		last_car=me.car;car_view=.0;g.jumped=false
		g.cam.focus_aim=false;aim=false
	var input_active=g.show==""
	var d=g.read_input().duplicate() if input_active else {x=0.,z=0.,view=cam.yaw,jump=false,fast=false,brake=true,rise=0.}
	g.jumped=false
	aim=input_active and cam.focus_aim and me.car<0 and sim.gun(me)>=0 and me.heal<=0. and me.reload<=0.
	if aim or me.heal>0.:
		d.fast=false
		d.x*=.55;d.z*=.55
	if me.heal>0.:d.jump=false
	var heading_before=p.heading
	p.tick(dt,d)
	p.avatar.visible=false;p.rig.visible=me.car>=0;p.contact.visible=me.car>=0
	if me.car>=0:field.cockpit.drive(cam,p,dt,car_view,heading_before)
	var speed=Vector2(p.velocity.x,p.velocity.z).length() if me.car<0 else p.speed
	sprinting=me.car<0 and d.fast and speed>4. and not aim
	walk+=dt*speed*1.84
	var view_yaw=p.heading if me.car>=0 else cam.yaw
	sim.move_seat(me,p.position,view_yaw,cam.pitch,speed,aim)
	g.campus.water.tick(dt,p,g.arena)
	near_at-=dt
	if near_at<=0.:prompt=sim.near(me);near_at=.085
	if not g.test_real_input and g.qa!="":input_fire=false
	if input_active and input_fire and not g.wait_release:fire()
	if kickback>.0001:
		var delta=kickback*(1.-exp(-dt*7.1))
		cam.pitch=clampf(cam.pitch-delta,-1.27,1.204);kickback-=delta
func set_camera(dt):
	var s=sim.seats[watching]
	var cam=g.cam;var p=g.player
	var fp=watching==sim.local
	var behind=sim.elapsed<0.
	var seated=s.car>=0
	if not fp:
		cam.yaw=lerp_angle(cam.yaw,s.yaw,1.-exp(-dt*11.))
		cam.pitch=lerpf(cam.pitch,s.pitch,1.-exp(-dt*11.))
	var pos=s.pos
	if not fp and field:pos=field.models[s.id].at
	var lens=pos+Vector3.UP*1.57
	var pitch=cam.pitch
	var yaw=cam.yaw
	if seated:
		var seat_view=field.cockpit.view(cam,p,s,fp,pos)
		lens=seat_view.origin
		var orientation=seat_view.basis.get_euler()
		pitch=orientation.x;yaw=-orientation.y
	elif not behind and not g.cam.reduce and s.hp>0.:
		lens.y+=.004*sin(now*1.41)+clampf(absf(s.speed)*.16,0.,1.)*sin(walk*2.)*(.004 if aim else .018)
		if fp:lens.y+=p.visual_step
	if behind:
		var a=smoothstep(.0,1.,-sim.elapsed/Rules.START)
		dropheight=33.*a
		lens+=Vector3.UP*dropheight-sim.direction(yaw,0.)*(8.3*a)
		pitch=lerpf(pitch,-1.22,a)
	elif s.hp<=0.:
		lens.y-=.44
	if not fp and not behind and not seated and cam.position.distance_squared_to(lens)<12.:
		lens=cam.position.lerp(lens,1.-exp(-dt*22.))
	cam.position=lens
	cam.rotation=Vector3(pitch,-yaw,0.)
	cam.aim=-cam.global_basis.z
	var ads=aim if fp else s.ads
	var target=67. if not seated else 66.
	if behind:target=72.
	if ads and not seated and not behind:target=17. if sim.gun(s)==4 else 41.
	cam.fov=lerpf(cam.fov,target,1.-exp(-dt*16.))
	g.campus.follow_target(lens,pos+Vector3.UP*1.36,p.mode)
	g.campus.recenter(lens)
	var use_arms=not seated and not behind and s.hp>0. and g.show in ["","br_pause"] and not sim.finished
	if use_arms:
		var id=sim.gun(s)
		var ratio=(1.-s.reload/A.RELOAD[id]) if id>=0 and s.reload>0. else .0
		var heal=(1.-s.heal/Rules.HEAL) if s.heal>0. else .0
		stage.display(dt,{gun=id,skin=s.skin,speed=absf(s.speed),run=sprinting and fp and not input_fire,med=sin(heal*PI),reload=ratio,ads=ads},false)
		if stage.hand.a_scope:stage.plane.visible=false
		else:stage.plane.visible=true
	else:stage.toggle(false);stage.rack.tick()
func frame(dt):
	now+=dt
	toast_time=maxf(.0,toast_time-dt)
	tag=maxf(0.,tag-dt);sting=maxf(0.,sting-dt);car_view=maxf(0.,car_view-dt)
	for n in range(feed.size()-1,-1,-1):
		feed[n][4]-=dt
		if feed[n][4]<=0.:feed.remove_at(n)
	net.poll(g.show=="br_lobby")
	if net.begin:
		net.begin=false;new_game(true)
	elif net.joined and not active and g.show!="br_wait":g.present("br_wait")
	if net.stopped:
		if not active:
			g.present("br_lobby");net.stopped=false
		elif not remote_notice and not sim.finished:
			remote_notice=true;cue(net.message,5.);panel("br_pause")
	if not active:
		if g.show=="br_wait":
			if not portrait:
				portrait=Portrait.new();add_child(portrait);portrait.setup(g)
			portrait.frame(skin,dt,now)
		elif portrait:remove_portrait()
		if g.show=="br_gear" and stage:
			if auto_spin:stage.hand.yaw=.12+.284*sin((now-sampled)*.74)
			stage.display(dt,{gun=gear,skin=skin,speed=.0,run=false,ads=false,med=.0,reload=.0},true)
		else:
			g.cam.orbit_hero(g.player.position,g.home_positions[g.home_i][1],g.elapsed)
			g.player.avatar.update_pose(dt,.0,.0,.0,0)
		g.sound.cycle(g.player,false,dt)
		return
	if sim==null:return
	feedback();respawn_camera()
	if sim.finished:
		result_wait+=dt
		if result_wait>.69 and g.show!="br_result" and not (g.show=="br_scores" and score_from=="br_result"):panel("br_result")
	elif sim.seats[watching].hp<=0.:
		spectate-=dt
		if spectate<=0.:watch_next()
	if sim.self_state().bot and not remote_notice and sim.online:
		remote_notice=true;panel("br_pause")
	if not sim.online and (g.show=="br_pause" or g.show=="br_scores" and score_from=="br_pause"):return
	set_camera(dt)
	field.frame(dt,g.cam.position)
	g.campus.water.draw(g.cam)
	g.tour.illuminate(g.cam.position)
	g.sound.cycle(g.player,g.show=="" and sim.self_state().hp>0.,dt)
func draw(ui):
	screen.draw(ui)
