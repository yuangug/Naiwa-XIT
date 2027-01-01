extends Node3D
var presence=preload("res://code/br_presence.gd").new()
var battle=preload("res://code/br_match.gd").new()

var updates=preload("res://code/release_check.gd").new()
var life=preload("res://code/campus_life.gd").new()
var tour=preload("res://code/walk_tour.gd").new()
const Campus = preload("res://code/campus.gd")
const Hero = preload("res://code/player.gd")
const Chase = preload("res://code/chase.gd")
const Arena = preload("res://lotus_battle/arena.gd")
var lotus=preload("res://lotus_battle/director.gd").new()
const Route = preload("res://code/exploration.gd")
const HUD = preload("res://interfaces/display.gd")
const Audio=preload("res://code/audio.gd")

var campus
var player
var cam
var arena
var route
var ui
var sound
var show="home"
var origin_panel="home"
var room=preload("res://code/online.gd").new()
var preferred=false
var coach=0.
var photo=false
var qa=""
var metrics=false
var elapsed=0.
var loaded=false
var jumped=false
var active_slot=0
var city_start=-1
var chosen_actor=0
var active_time=0
var weather=preload("res://code/weather.gd").new()
var detail=1
var home_i=0
var auto_timer=0.
var last_impact=0.
var mute=false
var shake_off=false
var visits={}
var move_data={}
var active_key=""
var was_mode=0
var recovery=0.
var initial_mouse=false
var wait_release=false
var wait_drive=false
var slow_motion=false
var ctrl_down=false
var gun_tap=false
var roll_tap=0.
var test_real_input=false
var fps_sum=0
var last_msec=0
var start_ms=Time.get_ticks_msec()
var entry_caption=""
var home_positions=[
	[Vector3(86.44,-2.8575,183.81),-.625],
	[Vector3(-555.41,-7.234,99.22),.958],
	[Vector3(-157.16,.172,39.09),.956],
	[Vector3(-32.514,.155,13.09),-2.158],
	[Vector3(-184.32,1.742,27.995),.964]]
func _ready():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa="):qa=arg.trim_prefix("--qa=")
	if qa=="":restore()
	get_tree().auto_accept_quit=false
	var sheet=CanvasLayer.new()
	add_child(sheet);ui=HUD.new();sheet.add_child(ui)
	ui.setup(self);ui.progress=.081;ui.progress_label="准备校园地形"
	ui.command.connect(dispatch)
	if qa=="" and DisplayServer.get_name()!="headless":
		var rect=DisplayServer.screen_get_usable_rect()
		var w=mini(1560,int(rect.size.x*.931))
		var h=mini(roundi(w*9./16.),int(rect.size.y*.89))
		DisplayServer.window_set_size(Vector2i(mini(w,roundi(h*16./9.)),h))
		DisplayServer.window_set_position(rect.position+(rect.size-DisplayServer.window_get_size())/2)
	await get_tree().process_frame
	await get_tree().process_frame
	campus=Campus.new();add_child(campus)
	ui.progress=.266;ui.progress_label="加载建筑、道路和坡地"
	await get_tree().process_frame
	campus.build()
	add_child(weather)
	weather.setup(self)
	tour.setup(campus)
	campus.settings(detail)
	ui.progress=.721;ui.progress_label="准备奶蛙和载具"
	await get_tree().process_frame
	player=Hero.new();add_child(player);player.build(campus,chosen_actor)
	cam=Chase.new();add_child(cam);cam.setup(campus,player)
	cam.reduce=shake_off
	arena=Arena.new();add_child(arena);arena.build(campus)
	arena.wing_gun.build(arena,player)
	route=Route.new();add_child(route);route.gains=visits
	sound=Audio.new();add_child(sound)
	sound.setup();sound.mute(mute)
	ui.progress=.914;ui.progress_label="核对起点和校园地图"
	await get_tree().physics_frame
	route.init(campus,player)
	add_child(life);life.build(self)
	player.bump.connect(bump);player.footstep.connect(sound.footstep)
	player.trunk_contact.connect(on_trunk_contact)
	player.wing.cue.connect(sound.play)
	player.wing.collision_burst.connect(on_collision_burst)
	player.wing.reentered.connect(on_air_restart)
	cam.orbs=arena.sky
	player.sweep_body.connect(arena.sweep_vehicle)
	arena.action.connect(hits);arena.status.connect(ui.notice);arena.sound.connect(sound.play)
	arena.positioned.connect(sound.at)
	campus.water.acoustic.connect(sound.at)
	arena.quiet_scene.connect(sound.silence_debris)
	route.stamped.connect(stamped)
	arena.place_props()
	ui.progress=1.;ui.progress_label="准备完成"
	home()
	for n in 4:await get_tree().process_frame
	ui.connect_scene()
	loaded=true
	add_child(lotus);lotus.attach(self)
	room.attach(self)
	add_child(presence);presence.setup(self)
	add_child(battle);battle.setup(self,false)
	updates.attach(self)
	if "--lotus-local" in OS.get_cmdline_user_args() and qa=="":
		room.open_lobby()
		for option in OS.get_cmdline_user_args():
			if option.begins_with("--join-room="):
				room.entry=option.trim_prefix("--join-room=").strip_edges().to_upper()
				room.run_session(false)
				break
	print("PLAYABLE in ",Time.get_ticks_msec()-start_ms," ms | ",RenderingServer.get_video_adapter_name())
	if qa in ["rain383","stormfilm","stormtest"]:
		var runner=load("res://tools/rain_qa.gd" if qa=="rain383" else "res://tools/flight.gd").new()
		add_child(runner)
		await runner.run(self,qa)
		return
	if qa!="":
		var runner=load("res://tools/br_qa.gd" if qa.begins_with("br_") else "res://tools/qa.gd").new()
		add_child(runner);runner.run(self,qa)

func restore():
	var f=ConfigFile.new()
	if f.load("user://profile.cfg")!=OK:return
	chosen_actor=clampi(int(f.get_value("settings","actor",0)),0,19)
	detail=clampi(int(f.get_value("settings","quality",1)),0,2)
	mute=f.get_value("settings","mute",false)
	shake_off=f.get_value("settings","shake_off",false)
	preferred=f.get_value("settings","sandbox",false)
	var v=f.get_value("local","visits",{})
	if v is Dictionary:visits=v
	life.restore_from(f)
func save():
	if qa!="" or not loaded:return
	var f=ConfigFile.new()
	f.set_value("settings","actor",player.avatar.index)
	f.set_value("settings","quality",campus.quality)
	f.set_value("settings","mute",sound.muted)
	f.set_value("settings","shake_off",cam.reduce)
	f.set_value("settings","sandbox",room.mode_before if room.active else preferred)
	f.set_value("local","visits",route.gains)
	life.store_to(f)
	f.save("user://profile.cfg")

func cursor(open):
	if qa!="":return
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	initial_mouse=not open
	wait_release=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
func pace(slow:bool):
	slow_motion=slow and arena.enabled
	Engine.time_scale=.35 if slow_motion else 1.
	AudioServer.playback_speed_scale=.765 if slow_motion else 1.
func present(panel):
	if panel!="" or not arena.enabled:pace(false)
	show=panel
	cam.focus_aim=false
	ctrl_down=false;gun_tap=false;roll_tap=0.
	if panel!="":photo=false
	cursor(panel!="")
	if is_instance_valid(arena):
		for group in arena.fragments:
			if is_instance_valid(group[0]):group[0].freeze=not panel.is_empty()
	ui.queue_redraw()
func home():
	if lotus.game:lotus.reset_room()
	if room.active or room.wire:room.leave()
	life.leave_world_action()
	pace(false)
	arena.set_mode(false);cam.sandbox=false
	weather.disconnect_room()
	weather.set_rain(false)
	campus.set_light(0)
	present("home")
	photo=false
	home_scene(home_i)
func home_scene(idx):
	home_i=posmod(idx,home_positions.size())
	var setting=home_positions[home_i]
	var loc=setting[0];var dn=setting[1]
	var hit=campus.cast(loc+Vector3.UP*.804,loc+Vector3.DOWN*3.,1)
	if hit:loc.y=hit.position.y+.008
	player.set_spawn(loc,dn+PI+.387,0)
	cam.orbit_hero(loc,dn,elapsed)
func start_game():
	arena.set_mode(preferred)
	cam.sandbox=arena.enabled
	present("")
	warp(Route.GATE if preferred else Route.WEST)
	sound.play("resume",-17.)
	save()
func warp(index):
	life.leave_world_action()
	tour.active=""
	if player.mode==4:arena.sky.cancel(player)
	city_start=-1
	active_slot=index
	photo=false
	var s=route.spots[index]
	route.land(index)
	var pitch=-.162
	if index==Route.GATE:pitch=.153 if arena.enabled else .031
	elif index==Route.LIBRARY:pitch=.494 if arena.enabled else .251
	elif index in [7,22]:pitch=-.184 if index==7 else -.41
	elif index in [8,12,13,14,23,24,25,28]:pitch=-.129
	elif index==21:pitch=.018
	var yaw=s.yaw
	if index==22:yaw+=.716
	cam.align(yaw,pitch)
	coach=6.2
	jumped=false
	recovery=0.
	ui.notice(s.title+"　·　"+s.tip,3.25)
	if index==16 and arena.enabled:
		# Stand at the normal 白莲 marker. Account for the right shoulder of the sandbox camera.
		# No hit is fired here, and the first person battle never tracks its target for you.
		var center=Vector3(35.512314,-1.456,109.45903)
		var delta=center-player.position
		var distance=maxf(2.,Vector2(delta.x,delta.z).length())
		var eye=player.avatar.height*.816+.181
		var side=.986+(.39 if cam.alternate==1 else 0.)
		cam.align(Hero.yaw_to(delta)-asin(side/distance),atan2(delta.y-eye,distance))
		cam.step(.016,true)
		ui.notice("白莲　·　击碎莲池或白莲，开启挑战",3.74)
	if arena.enabled and index in [Route.GATE,Route.LIBRARY]:
		if index==Route.GATE:cam.yaw-=.052
		cam.pitch=.151 if index==Route.GATE else .511
		cam.step(.016,true)
	print("SPAWN ",index," ",s.title," ",player.position)
func toggle():
	if room.active:
		ui.notice("正在与同伴共享沙盒，退出房间后可选日常漫游",2.5)
		return
	life.leave_world_action()
	var inside=arena.atlas.inside_changed_building(player.position) if arena.enabled else ""
	preferred=not arena.enabled
	arena.set_mode(preferred)
	cam.sandbox=preferred
	restore_player(inside)
	present("")
	if player.mode!=4 and active_slot in [Route.GATE,Route.LIBRARY]:
		cam.pitch=(.151 if active_slot==Route.GATE else .511) if preferred else -.096
	if preferred:
		# A stack may appear at the exact switch location.
		var hit=campus.cast(player.position+Vector3.UP*4.,player.position-Vector3.UP*.23,4)
		if hit:player.position.y=maxf(player.position.y,hit.position.y+.02)
	var line="破坏沙盒　·　击碎莲花池，挑战白莲与魔丸"
	if player.mode==4:line="夜鸢　·　左键连投，Ctrl 机枪，右键俯视，5–7 换弹"
	ui.notice(line if preferred else "日常漫游　·　所有构件已复原",3.1)
	sound.play("switch",-15.)
	save()
func actor_index(idx):
	player.avatar.select(idx)
	cam.bump=.0
	sound.play("switch",-16.,.962+player.avatar.index*.006)
	if show=="":ui.notice("切换到 "+player.avatar.title,1.513)
	save()
func ride(i,entry=0):
	life.leave_world_action()
	gun_tap=false;roll_tap=0.
	var old=player.mode
	if old==4:
		arena.sky.cancel(player)
		arena.wing_gun.cancel()
		wait_release=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if i==3 and (absf(player.position.x-70.)>760. or absf(player.position.z+55.)>519.):
			ride(0)
			ride(3)
			return
		if i==3:player.position.y=minf(140.,player.position.y)
	if old==4 and i in [0,1,2]:
		player.change(0,true)
		if not player.recover_road():warp(active_slot)
		player.previous_mode=4
		if i>0 and not player.change(i):
			ui.notice("夜鸢已回收，这段路较窄，已切至步行",2.15)
			cam.align(player.heading,-.156)
			return
		cam.focus_aim=false
		cam.align(player.heading,-.206)
		ui.notice("夜鸢已回收　·　已返回附近道路",1.74)
		sound.play("return",-18.)
		coach=4.52;jumped=false
		return
	if not player.change(i):
		ui.notice("这里空间不足，移到开阔路面再切换",2.075)
		sound.play("bump",-23.)
		return
	cam.focus_aim=false
	if i==4:
		if entry!=0:player.wing.launch(player,entry)
		elif old==4:
			var point=player.wing.arrive(player)
			if point!=null:player.position=point
			player.wing.launch(player)
		cam.align(player.heading,-.217 if entry==0 else -.117)
		cam.delay=.24
		if old!=4:
			sound.play("aether_rise",-13.)
			wait_release=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			player.wing.hint_timer=3.
		ui.notice(["夜鸢 08　·　鼠标前推低头，后拉抬头","09 跑道　·　W 加油，达到抬轮速度后轻拉鼠标","09 进近　·　对正跑道，接地后 S 收油，空格刹车"][entry],3.27)
		coach=6.517;jumped=false
		return
	cam.align(player.heading,-.181 if i==0 else -.211)
	coach=5.9
	ui.notice(Hero.WALKS[i],1.533)
	sound.play("switch",-17.,.891)
	jumped=false
func set_time():
	weather.advance()
func back():
	if show=="rooms":
		room.click("room_cancel");return
	if show=="pause":
		present("")
	elif show=="home":
		return
	elif show=="":
		if photo:photo=false
		else:present("pause")
	else:
		present(origin_panel)
func drive_gate(i,arrive=false):
	life.leave_world_action()
	tour.active=""
	if i<0 or i>=campus.city.gates.size():return
	var gate=campus.city.gates[i]
	var origin=gate.enter if arrive else gate.ex
	var p=Vector3(origin.spawn[0],51.,origin.spawn[1])
	var ray=campus.cast(p,p+Vector3.DOWN*94.,64)
	if not ray:ray=campus.cast(p,p+Vector3.DOWN*94.,32)
	if not ray:return
	if show=="home" or (show=="city" and origin_panel=="home"):
		arena.set_mode(preferred)
		cam.sandbox=preferred
	present("")
	var best=INF
	for k in route.scene_floor.size():
		var d=route.scene_floor[k].distance_to(ray.position)
		if d<best:best=d;active_slot=k
	city_start=i+4*int(arrive)
	photo=false;coach=0.;jumped=false;recovery=0.
	if player.mode==4:arena.sky.cancel(player)
	player.set_spawn(ray.position+Vector3.UP*.051,origin.yaw,1)
	cam.align(origin.yaw,-.192)
	cam.step(.016,true)
	campus.recenter(player.position)
	ui.notice(("从 "+gate.road+" 驶向 "+gate.name if arrive else gate.name+" 出发  ·  "+gate.road)+"    /    J 路网",3.08)
	sound.play("resume",-18.)
func return_start():
	if not tour.active.is_empty():tour.go(self,tour.active)
	elif city_start>=0:drive_gate(city_start%4,city_start>=4)
	else:warp(active_slot)
func dispatch(action:String):
	if not loaded:return
	if updates.opened=="" and battle.act(action):return
	if action.begins_with("launch_"):
		updates.run(action.trim_prefix("launch_"));return
	if updates.opened!="" and action!="full":return
	if action.begins_with("room_"):
		room.click(action)
		return
	if show=="rooms" and action!="full":return
	if action.begins_with("life_"):life.click(action.trim_prefix("life_"));return
	if action=="campus_trail":
		if show in ["home","pause","tour",""]:tour.visit_trail(self)
		return
	if action=="live_street":
		if show in ["home","pause","tour",""]:tour.visit_street(self)
		return
	if action=="district":
		if show in ["home","pause","tour",""]:tour.visit_precinct(self)
		return
	if action=="scenery" and show in ["tour","map","home","pause",""]:
		if show in ["home","pause",""]:origin_panel=show
		tour.column=13;tour.row=0
		present("tour")
		sound.play("select",-23.)
		return
	if action=="tourpage" and show=="tour":
		tour.switch_page()
		sound.play("select",-23.)
		return
	if action=="foodside":
		if show not in ["home","pause","tour",""]:return
		var at_home=show=="home" or (show=="tour" and origin_panel=="home")
		var east=at_home or tour.active!="k_aeast"
		var stop_key="k_aeast" if east else "k_cross"
		if tour.go(self,stop_key,true):
			cam.on_foot_eyes=true
			if not east:cam.pitch=.084
			cam.step(.016,true)
			var info="A 餐厅东侧    ·    F4 看 B 餐厅" if east else "学生街东口    ·    F4 看 A 餐厅"
			ui.notice(info+"    /    H 跟随视角",2.6)
		return
	if action.begins_with("visit_"):
		tour.go(self,action.trim_prefix("visit_"))
		return
	if action.begins_with("road_"):
		var opt=int(action.trim_prefix("road_"))
		drive_gate(opt%4,opt>=4)
		return
	if action in ["map","city","actors","about","help","tour"]:
		if show in ["home","pause",""]:origin_panel=show
		if show==action:back();return
		if action=="help":ui.flight_help=player.mode==4
		if action=="map":ui.page=clampi(int(route.closest/10),0,2)
		present(action);sound.play("select",-23.);return
	if action.begins_with("goto"):
		present("");warp(int(action.substr(4)));sound.play("resume",-17.);return
	if action.begins_with("select"):actor_index(int(action.substr(6)));return
	if action.begins_with("pick"):actor_index(int(action.substr(4)));back();return
	if action.begins_with("quality"):
		campus.settings(int(action.substr(7)))
		save();return
	match action:
		"start":start_game()
		"flight_help":ui.flight_help=not ui.flight_help
		"taxi","approach":
			if origin_panel=="home":start_game()
			present("")
			ride(4,1 if action=="taxi" else 2)
		"toggle":toggle()
		"mode0","mode1":
			preferred=action=="mode1"
			sound.play("select",-19.);save()
		"next":actor_index(player.avatar.index+1)
		"previous":actor_index(player.avatar.index-1)
		"pageR":ui.page=posmod(ui.page+1,3)
		"pageL":ui.page=posmod(ui.page-1,3)
		"back":back()
		"home":home()
		"full":
			var full=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		"sound":
			sound.mute(not sound.muted);sound.play("select",-20.);save()
		"time":set_time()
		"weather":weather.toggle()
		"damp":cam.reduce=not cam.reduce;save()
		"quit":quit_game()

func stamped(i):
	if show=="" and not arena.enabled:
		var count=route.gains.size()
		if count==route.total:ui.notice("收集完成！已点亮全校 "+str(route.total)+" 枚印章",4.)
		elif coach<4.97:ui.notice("打卡成功　·　"+route.spots[i].title+"   "+str(count)+" / "+str(route.total),2.)
		sound.play("stamp",-18.,1.)
		save()
func hits(point,power,count):
	var distance=point.distance_to(player.position)
	if count<0:
		ui.notice(arena.last_impact+"　·　"+str(-count)+" 株",1.076)
	elif count>0:
		var caption=("建筑拆解" if arena.last_impact=="" else arena.last_impact)
		ui.notice(caption+"　·　脱落 "+str(count)+" 块",1.164)
	cam.hit(clampf(power*(1.07 if count else .474)/(1.+distance*.031),.062,.88))
func on_collision_burst(at:Vector3,normal:Vector3,velocity:Vector3,obstacle):
	pace(false)
	gun_tap=false;ctrl_down=false;roll_tap=0.
	arena.sky.cancel(player)
	arena.wing_gun.cancel()
	wait_release=true
	cam.frame_burst(at,normal)
	arena.crash_fx(at,normal,velocity,obstacle)
	ui.alert_time=0.

func on_air_restart():
	gun_tap=false;ctrl_down=false;roll_tap=0.
	wait_release=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	arena.wing_gun.cancel()
	cam.focus_aim=false
	cam.align(player.heading,-.218,false)
	cam.delay=.37
	ui.notice("夜鸢已回到空中　·　平飞恢复",1.63)

func on_trunk_contact(point:Vector3,energy:float,id:int,shake:bool):
	arena.green.foley.trunk(point,energy,id,player.mode)
	if shake:cam.hit(minf(.88,energy*.052))
func bump(point,energy,obj):
	if arena.enabled and player.mode in [1,2] and (player.mode==2 or energy>11.46 or obj.has_meta("crate")):
		if obj.has_meta("crate") or obj.has_meta("panel"):
			var result=arena.impact(point,Hero.forward(player.heading)*signf(player.speed),obj,clampf(energy*.081,.43,1.167),-1)
			if result>0:
				if player.mode==2:player.speed=signf(player.speed)*maxf(absf(player.speed),2.32)
				return
	# A blade can hit another face of the same wall on the next frame.
	if not (arena.enabled and player.mode in [1,2] and arena.solid_cooldown>0.):
		sound.play("bump",-18.,randf_range(.77,1.117))
	cam.hit(minf(.88,energy*.052))
func pulse():
	if battle.in_mode:battle.fire();return
	if arena.enabled and arena.pulse_time<=0. and not wait_release:
		if player.mode==4 and (arena.sky.charge>0. or not arena.sky.can_release(player)):return
		arena.shoot(cam,player)
		cam.hit(.053 if player.mode==4 else [.314,.104,.427][arena.weapon])
func rescue():
	life.leave_world_action()
	if player.mode==4:
		ride(0)
		return
	if player.recover_road():
		cam.align(player.heading,-.197)
		ui.notice("已移到附近的空车道",2.25)
		sound.play("return",-17.)
	else:warp(active_slot)
func restore_player(inside=""):
	cam.bump=0.
	cam.shake=0.
	if player.mode==4:
		player.wing.reset_bay()
		if not player.grounded and player.wing.crash_left<=0. and not player.wing.free_box(player,player.position,player.heading):
			var place=player.wing.arrive(player,true)
			if place!=null:
				player.position=place
				player.wing.launch(player)
			else:rescue()
		return
	var enclosed=not inside.is_empty()
	if enclosed and player.mode==0 and tour.keep_inside(self,inside):return
	if enclosed:
		# A closed outer shell can surround the character without touching the capsule.
		# Leave a player in a genuinely open passage at their present position.
		var centre=player.position+Vector3.UP*1.085
		for k in 24:
			var d=Hero.forward(k*TAU/24.)
			var hit=campus.cast(centre,centre+d*168.,256)
			if hit.is_empty():
				enclosed=false
				break
			var loc=hit.position
			var tag=campus.world_info.labels[inside]
			if loc.distance_to(centre)>Vector2(tag.size[0],tag.size[1]).length()+3.:
				enclosed=false
				break
	if enclosed or player.intersects_building() or campus.cast(player.position+Vector3.UP*2.25,player.position,4):
		rescue()
func quit_game():
	presence.leave()
	if battle.in_mode:battle.quit(false)
	room.leave()
	pace(false)
	save()
	loaded=false
	sound.stop_all()
	var until=Time.get_ticks_msec()+900
	while (not room.retiring.is_empty() or (presence.leaving and Time.get_ticks_msec()<until-600)) and Time.get_ticks_msec()<until:
		room.leaving_step()
		await get_tree().process_frame
	for i in 6:await get_tree().process_frame
	get_tree().quit()
func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and loaded and lotus.running:
		lotus.pause_combat(true)
		return
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and loaded and show=="" and qa=="":
		if battle.active:battle.pause()
		else:present("pause")
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		if loaded:quit_game()
		elif not is_instance_valid(sound):get_tree().quit()
func _unhandled_input(e):
	if loaded and lotus.running:
		lotus.control(e)
		return
	if not loaded or (qa!="" and not test_real_input):return
	if battle.in_mode and battle.input(e):return
	if show=="" and player.mode==4 and player.wing.air_restart and (e is InputEventMouseMotion or e is InputEventMouseButton):return
	if e is InputEventKey:ctrl_down=e.ctrl_pressed
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and (arena.enabled or player.mode==4):cam.focus_aim=e.pressed and show==""
	if e is InputEventMouseMotion and show=="":
		if life.track.active:life.track.turn_free=1.28
		if initial_mouse:initial_mouse=false
		elif player.mode==4 and not e.alt_pressed and not pressed(KEY_ALT):
			player.wing.pitch_input(e.relative.y)
		else:cam.steer(e.relative)
	if e is InputEventMouseButton and e.pressed and show=="":
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var direction=1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if arena.enabled:arena.choose(arena.weapon+direction)
			else:cam.zoom_to(1.141 if direction>0 else .88)
		if e.button_index==MOUSE_BUTTON_RIGHT and not arena.enabled and player.mode!=4:cam.alternate=(cam.alternate+1)%3
		if e.button_index==MOUSE_BUTTON_LEFT:
			initial_mouse=false
			wait_release=false
			if player.mode==4 and not arena.enabled:ui.notice("日常漫游　·　按 Tab 进入沙盒可使用机枪和连投",1.827)
			pulse()
	if e is InputEventKey and e.pressed and not e.echo:
		var code=e.physical_keycode if e.physical_keycode!=0 else e.keycode
		if updates.key(code,e.shift_pressed):return
		if room.room_key(code,e.ctrl_pressed or e.meta_pressed,e.unicode):return
		if code==KEY_F4 and (e.alt_pressed or e.meta_pressed or e.ctrl_pressed):return
		# Preserve a quick tap between physics ticks, notably during slow motion.
		if show=="" and player.mode==4 and not player.grounded:
			if code==KEY_CTRL and arena.enabled and arena.sky.can_release(player):gun_tap=true
			if (e.shift_pressed or pressed(KEY_SHIFT)) and code in [KEY_A,KEY_D]:
				roll_tap=-1. if code==KEY_A else 1.
		handle_key(code)

func handle_key(code):
	if lotus.running:lotus.key_press(code);return
	if updates.key(code):return
	if battle.key(code):return
	if show=="home" and code==KEY_U:updates.run("check");return
	if room.room_key(code):return
	if life.key(code):return
	if show=="" and player.mode==4 and player.wing.air_restart and code in [KEY_B,KEY_G,KEY_Y,KEY_V,KEY_8,KEY_9,KEY_0,KEY_KP_8,KEY_KP_9,KEY_KP_0]:return
	match code:
		KEY_ESCAPE:back();return
		KEY_F11:dispatch("full");return
		KEY_F3:metrics=not metrics;return
		KEY_F4:dispatch("foodside");return
		KEY_F9:dispatch("district");return
		KEY_F10:dispatch("live_street");return
		KEY_F12:dispatch("campus_trail");return
		KEY_F1:dispatch("help");return
		KEY_F2:dispatch("sound");return
		KEY_F5,KEY_F6,KEY_F7,KEY_F8:drive_gate(code-KEY_F5);return
		KEY_J:dispatch("city");return
		KEY_I:dispatch("tour");return
	if show=="tour":
		if code==KEY_TAB:dispatch("tourpage");return
		if code in [KEY_LEFT,KEY_A]:tour.navigate(-1,0)
		if code in [KEY_RIGHT,KEY_D]:tour.navigate(1,0)
		if code in [KEY_UP,KEY_W]:tour.navigate(0,-1)
		if code in [KEY_DOWN,KEY_S]:tour.navigate(0,1)
		if code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:tour.go(self,tour.key_at())
		if code==KEY_M:dispatch("map")
		ui.queue_redraw()
		return
	if show=="home" and code==KEY_M:dispatch("map");return
	if show in ["actors","home"]:
		if code in [KEY_RIGHT,KEY_D,KEY_Q]:dispatch("next")
		if code in [KEY_LEFT,KEY_A]:dispatch("previous")
		if code==KEY_UP and show=="actors":actor_index(player.avatar.index-5)
		if code==KEY_DOWN and show=="actors":actor_index(player.avatar.index+5)
		if code in [KEY_UP,KEY_DOWN,KEY_TAB] and show=="home":dispatch("mode0" if preferred else "mode1")
		if code==KEY_C:dispatch("actors")
		if code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:dispatch("start" if show=="home" else "back")
		return
	if show=="city":
		if code==KEY_M:dispatch("map")
		return
	if show=="map":
		if code==KEY_M:back()
		if code in [KEY_LEFT,KEY_A]:dispatch("pageL")
		if code in [KEY_RIGHT,KEY_D]:dispatch("pageR")
		return
	if show=="pause":
		if code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:back()
		if code==KEY_M:dispatch("map")
		if code==KEY_C:dispatch("actors")
		return
	if show!="":return
	match code:
		KEY_C:dispatch("actors")
		KEY_Q:
			if player.mode!=4:dispatch("next")
		KEY_M:dispatch("map")
		KEY_K:
			if player.mode==0 and not arena.enabled:
				tour.plans.enabled=not tour.plans.enabled
				ui.notice("进入室内时自动显示楼层图" if tour.plans.enabled else "使用校园小地图    ·    K 恢复楼层图",1.74)
		KEY_H:
			if player.mode==0:
				cam.on_foot_eyes=not cam.on_foot_eyes
				cam.step(.016,true)
				ui.notice("人眼视角    ·    H 返回跟随" if cam.on_foot_eyes else "跟随视角",1.64)
		KEY_N:
			route.goal=route.next_goal(route.goal+1)
			if route.goal>=0:ui.notice("下一个地点　·　"+route.spots[route.goal].title,1.56)
		KEY_1:ride(0)
		KEY_2:ride(1)
		KEY_3:ride(2)
		KEY_4:ride(3)
		KEY_8,KEY_KP_8:ride(4)
		KEY_9,KEY_KP_9:ride(4,1)
		KEY_0,KEY_KP_0:ride(4,2)
		KEY_5,KEY_6,KEY_7:
			if arena.enabled:arena.choose(code-KEY_5)
			else:ui.notice("按 Tab 进入破坏沙盒后即可切换武器",2.1)
		KEY_Y:
			if arena.enabled:
				pace(not slow_motion)
				ui.notice("慢动作  0.35×    ·    再按 Y 恢复" if slow_motion else "已恢复正常速度",.619 if slow_motion else 1.06)
			else:ui.notice("按 Tab 进入破坏沙盒后可用慢动作",1.63)
		KEY_G:
			if player.mode==4:
				var was_down=player.wing.gear_down
				ui.notice(player.wing.toggle_gear(player),1.64)
				if player.wing.gear_down!=was_down:sound.play("wing_actuator",-16.,1.017)
			else:rescue()
		KEY_F:ride(0 if player.mode==3 else 3)
		KEY_E:
			if player.mode!=4:ride(0 if player.mode>0 else player.previous_mode)
		KEY_B:
			if player.mode==4:
				ui.notice(player.wing.cycle_flap(),1.54)
				sound.play("wing_flap",-23.,1.121)
			else:jumped=player.mode==2
		KEY_TAB:toggle()
		KEY_SPACE:
			if player.mode==0:
				jumped=true
				if player.grounded:sound.play("hop",-21.)
		KEY_T:set_time()
		KEY_COMMA:weather.toggle()
		KEY_L:player.headlight=not player.headlight
		KEY_R:
			if arena.enabled:
				if player.mode in [1,2]:player.clear_motion()
				var inside=arena.atlas.inside_changed_building(player.position)
				pace(false)
				arena.reset();gun_tap=false
				if player.mode==4:player.wing.reset_bay()
				wait_release=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
				wait_drive=player.mode in [1,2] and (pressed(KEY_W) or pressed(KEY_S))
				sound.play("return",-14.)
				restore_player(inside)
			else:return_start()
		KEY_HOME:return_start()
		KEY_P:
			photo=not photo
			if not photo:ui.notice("返回游戏界面",1.06)
		KEY_V:
			cam.on_foot_eyes=false
			cam.alternate=(cam.alternate+1)%3
			if player.mode==4:ui.notice(["追随视角","广角跟随","机首视角"][cam.alternate],1.25)

func pressed(k):return Input.is_physical_key_pressed(k) or Input.is_key_pressed(k)
func input_state():
	var x=float(pressed(KEY_D))-float(pressed(KEY_A))
	var z=float(pressed(KEY_W))-float(pressed(KEY_S))
	var descend=pressed(KEY_X) or pressed(KEY_DOWN) or pressed(KEY_CTRL) or ctrl_down
	var ascend=pressed(KEY_SPACE) or pressed(KEY_Z) or pressed(KEY_UP)
	var rise=-1. if descend else 1. if ascend else 0.
	var chord=player.mode==4 and roll_tap!=0.
	return {x=roll_tap if chord else x,z=z,view=cam.yaw,jump=jumped,fast=chord or pressed(KEY_SHIFT),brake=pressed(KEY_SPACE),rise=rise,
		gun=gun_tap or pressed(KEY_CTRL) or ctrl_down,rudder=float(pressed(KEY_E))-float(pressed(KEY_Q)),stick=float(pressed(KEY_DOWN))-float(pressed(KEY_UP))}
func read_input():
	if qa!="" and not test_real_input:
		return move_data if not move_data.is_empty() else {x=0.,z=0.,view=cam.yaw,jump=jumped,fast=false,brake=false,rise=0.}
	return input_state()
func _physics_process(dt):
	if loaded and not battle.in_mode and lotus.tick(dt):return
	if loaded and battle.in_mode:battle.physics(dt);return
	if not loaded or show!="":return
	var d=read_input()
	gun_tap=false;roll_tap=0.
	if wait_drive:
		if player.mode not in [1,2] or (not pressed(KEY_W) and not pressed(KEY_S)):
			wait_drive=false
		else:
			d=d.duplicate()
			d.z=0.;d.brake=true
	if player.mode==2 and arena.enabled:arena.plow(player,dt,d.z)
	if life.track.active:d=life.track.input_for(d,dt)
	if life.seats.enabled and (absf(d.x)+absf(d.z)>.01 or d.jump):
		life.leave_seat()
	if life.stay>0. and (absf(d.x)+absf(d.z)>.01 or d.jump):life.end_study(false)
	if life.seats.enabled:
		life.seats.idle(dt)
	else:
		tour.walkway.tick(player,dt,d.jump)
		player.tick(dt,d)
	life.tick(dt)
	arena.wing_gun.tick(arena,player,dt,d.get("gun",false))
	jumped=false
	arena.tick(dt)
	campus.water.tick(dt,player,arena)
	route.update(dt,not arena.enabled and player.mode!=4)
	if qa=="" or test_real_input:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):wait_release=false
		elif arena.enabled and player.mode!=4 and not wait_release and not initial_mouse:pulse()
	coach=maxf(0.,coach-dt)
func _process(dt):
	if not loaded:return
	updates.tick()
	room.step(dt)
	elapsed+=dt
	if lotus.running:
		return
	if battle.in_mode:
		battle.frame(dt)
		return
	life.tick_panel(dt)
	if show=="":
		cam.step(dt)
		if room.active:room.clear_lens(cam.global_position)
		campus.passers.tick(dt)
		arena.pose(cam,player,dt)
	elif show in ["home","rooms"] or (origin_panel=="home" and show in ["actors","about","help"]):
		player.avatar.update_pose(dt,0.,0.,0.,0)
		cam.orbit_hero(player.position,home_positions[home_i][1],elapsed)
	if show in ["","home","rooms"]:
		tour.illuminate(cam.position)
		campus.water.draw(cam)
	sound.cycle(player,show=="",dt)
