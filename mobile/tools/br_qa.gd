extends Node
var g
var b
var dir
var id
var fps=[]
func pause(n):
	for k in n:await get_tree().process_frame
func check(name):
	await pause(3)
	await RenderingServer.frame_post_draw
	var pix=get_viewport().get_texture().get_image()
	pix.save_jpg(dir+"/"+name+".jpg",.958)
	print("VIEW ",name," ",g.show," ",Engine.get_frames_per_second()," fps / ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," calls "," ",roundi(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
func finish():
	if b.in_mode:b.quit(false)
	await pause(5)
	print("BR_WINDOW_OK ",id)
	get_tree().quit()
func run(game,kind):
	g=game;b=g.battle;id=kind
	dir=OS.get_environment("XIT_PREVIEW")
	if not dir.is_absolute_path() or not DirAccess.dir_exists_absolute(dir) or OS.has_feature("web"):
		print("BR_QA_DISABLED");get_tree().quit();return
	if kind.begins_with("br_net_") and (not b.net.local_test or not ("test"+OS.get_environment("XIT_CHANNEL")).is_valid_identifier()):
		print("LOCAL_ONLY");get_tree().quit();return
	await pause(10)
	if kind=="br_net_host" or kind=="br_net_peer":
		await network(kind=="br_net_host");return
	if kind=="br_core":await check("Menu380")
	g.dispatch("br_open")
	b.net.next=Time.get_ticks_msec()+300000
	b.net.socket_down();b.net.planned="";b.net.available=true
	await pause(5)
	if kind=="br_looks":
		b.mode=4;b.prepare()
		for code in ["66666666","86868686"]:
			b.redeem(code)
		for j in [0,3,5,7,9,10]:
			b.act("br_skin_"+str(j))
			await pause(9);await check("Look"+str(j))
		await finish();return
	if kind=="br_core":
		await check("Lobby380")
		g.dispatch("br_gear")
		for j in [0,4,1,2,3,5]:
			b.set_gear(j);b.auto_spin=false;b.stage.hand.yaw=.17
			for n in 220:
				await pause(1)
				if b.stage.rack.active==j:break
			await check("Bench"+str(j))
		g.dispatch("br_return")
		b.mode=4
		b.prepare()
		await pause(8)
		await check("Team380")
		b.act("br_mode_3")
		b.act("br_skin_3")
		b.act("br_seat_3")
		await pause(6)
		await check("Trio380")
		b.act("br_mode_1")
		b.act("br_skin_7")
		b.act("br_seat_0")
		await pause(5)
		await check("TeamLarge")
	if kind=="br_core" or kind=="br_lens":b.redeem("86868686")
	b.area=0;b.random_area=false
	b.new_game()
	b.sim.bots=false
	b.sim.elapsed=-2.7
	await pause(4)
	await check("Arrival")
	b.sim.elapsed=.1
	var own=b.sim.self_state()
	var item=b.sim.field.loot[0]
	item.kind=0
	b.field.inventory_timer=.0
	await pause(12)
	print("SPAWN POINT ",g.player.position," vs ",item.pos," prompt ",b.prompt)
	await check("Drop")
	g.handle_key(KEY_F)
	if b.sim.gun(own)<0:
		print("FIRST PICK FAIL ",item)
		b.sim.take(own,0)
	print("GUN ",b.sim.gun(own))
	for j in 190:
		await pause(1)
		if b.stage.rack.active==0 and j>38:break
	g.cam.pitch=-.065;g.cam.yaw=.404
	var bot=b.sim.seats[1]
	bot.pos=b.sim.settle(own.pos+b.sim.direction(g.cam.yaw,0.)*6.4,2.)
	bot.yaw=g.cam.yaw+PI-.778
	bot.weapons[0]=1
	bot.clips[0]=30
	await pause(25)
	if kind=="br_lens":
		await lens(own);await finish();return
	print("SKIN ",own.skin," hand ",b.stage.hand.glove.skin)
	await check("Carry")
	b.inspect()
	var time=Time.get_ticks_msec()
	while b.stage.hand.look>2.67 and Time.get_ticks_msec()-time<1500:await pause(1)
	await check("Look")
	g.cam.focus_aim=true;await pause(25)
	await check("ADS")
	g.cam.focus_aim=false;await pause(21)
	b.fire();await pause(2)
	for rival in b.sim.seats:
		if rival.team==own.team:continue
		rival.pos=b.sim.settle(own.pos+Vector3(24.,0.,28.),2.)
		rival.slot=0;rival.weapons[0]=1;rival.clips[0]=20
		rival.car=-1;rival.heal=0.;rival.swap=0.;rival.reload=0.;rival.cool=0.
		b.sim.shoot(rival,false);b.feedback()
		print("MAP_REPORT ",b.reports.has(rival.id)," self ",b.now-b.own_report<.82)
		break
	b.stage.hand.pulse=.004
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(dir+"/Shot381.jpg",.97)
	await pause(4)
	await check("Audio381")
	print("SHOT: ",own.clips, " pitch ",g.cam.pitch)
	g.handle_key(KEY_R)
	await pause(14)
	await check("Loading")
	print("RELOAD: ",own.reload)
	b.show_map();await check("Map380")
	b.show_map();b.pause();await check("Pause380");b.pause()
	var car=b.sim.field.parking[0]
	own.pos=car.pos+Vector3.RIGHT*2.
	g.player.set_spawn(own.pos,car.yaw,0)
	b.sim.cmd(5,0);await pause(12)
	await check("Seat380")
	print("BEFORE DRIVE ",own.pos," mode ",g.player.mode)
	g.move_data={x=0.,z=1.,view=g.cam.yaw,fast=false,brake=false,rise=0.,jump=false}
	await pause(54)
	print("DRIVE ",own.pos," speed ",own.speed)
	g.move_data={}
	b.sim.cmd(6)
	await pause(10)
	print("EXIT ",own.pos," ",own.car)
	if b.sim.field.parking.size()>1:
		car=b.sim.field.parking[1]
		own.pos=car.pos+Vector3.RIGHT*2.
		g.player.set_spawn(own.pos,car.yaw,0)
		b.sim.cmd(5,1);await pause(20)
		await check("Dozer381")
		b.sim.cmd(6);await pause(10)
		print("DOZER_EXIT ",own.car)
	b.sim.hurt(own,999.,4)
	await pause(55)
	await check("Down380")
	while own.hp<=0. and b.sim.elapsed<35.:await pause(2)
	print("REVIVED ",own.hp," ",own.deaths," ",own.guard," ",b.watching," ",own.weapons)
	await check("Back380")
	for rival in b.sim.seats:
		if rival.team!=own.team:b.sim.retire(rival,own.id)
	b.scores();await check("Board380");b.scores()
	b.sim.elapsed=299.95
	await pause(55)
	if g.show!="br_result":b.panel("br_result")
	await check("Result380")
	b.quit(false)
	await pause(5)
	print("RETURN ",g.show," visible ",g.player.rig.visible," avatar ",g.player.avatar.visible)
	await finish()
func network(primary):
	b.open()
	var deadline=Time.get_ticks_msec()+116000
	var signal_path=dir+"/test"+OS.get_environment("XIT_CHANNEL")+".code"
	if primary:
		b.mode=4;b.skin=9 if OS.get_environment("XIT_CHANNEL").begins_with("webfish") else 2;b.net.create(4,0,false)
		while not b.net.joined and Time.get_ticks_msec()<deadline:await pause(1)
		if not b.net.joined:print("NET_FAIL_CREATE ",b.net.message);await finish();return
		var handle=FileAccess.open(signal_path,FileAccess.WRITE)
		handle.store_string(b.net.room);handle.close()
		while b.net.count<2 and Time.get_ticks_msec()<deadline:await pause(3)
		if b.net.count<2:print("NET_FAIL_COUNT ",b.net.message);await finish();return
		print("NET_COUNT ",b.net.count," stats ",g.presence.online," ",g.presence.visits," ",g.presence.starts)
		await pause(342 if OS.get_environment("XIT_CHANNEL").begins_with("web") else 132)
		b.net.start()
	else:
		while not FileAccess.file_exists(signal_path) and Time.get_ticks_msec()<deadline:await pause(1)
		var code=FileAccess.get_file_as_string(signal_path)
		b.skin=7;b.net.join(code)
		while not b.net.joined and Time.get_ticks_msec()<deadline:await pause(1)
		b.net.select({seat=4,skin=5})
	while not b.active and Time.get_ticks_msec()<deadline:await pause(2)
	if not b.active:print("NET_FAIL_START ",b.net.message);await finish();return
	print("NET_STARTED ",b.net.slot," ",b.net.count," ",b.net.people," ",b.sim.roster)
	if primary:b.sim.bots=false
	while b.sim.elapsed<.37 and Time.get_ticks_msec()<deadline:await pause(1)
	b.interact()
	var my=b.sim.self_state()
	while b.sim.gun(my)<0 and Time.get_ticks_msec()<deadline-30000:await pause(1)
	if b.sim.gun(my)<0:print("PICK_FAIL ",b.prompt," ",b.net.message)
	else:print("NET_PICK ",b.sim.gun(my)," at ",my.pos)
	while b.sim.elapsed<2. and Time.get_ticks_msec()<deadline:await pause(1)
	b.fire()
	await pause(28);b.use(3)
	await check("NetworkHost" if primary else "NetworkPeer")
	while b.sim.elapsed<(13. if OS.get_environment("XIT_CHANNEL").begins_with("web") else 6.) and Time.get_ticks_msec()<deadline:await pause(1)
	print("GLOBAL_STATS ",g.presence.online," ",g.presence.visits," ",g.presence.starts)
	print("NET_ARMED ",b.sim.seats[0].weapons," ",b.sim.seats[1].weapons," ",b.sim.seats[0].clips," ",b.sim.seats[1].clips," ",b.net.message," ",b.sim.last_revision)
	if primary and b.sim.gun(b.sim.seats[1])>=0:
		var slot=b.sim.seats[1]
		b.sim.retire(slot,0 if slot.team!=my.team else 4)
		while slot.hp<=0. and Time.get_ticks_msec()<deadline:await pause(1)
		print("NET_SPAWN ",slot.hp," ",slot.deaths," ",slot.guard," ",slot.weapons)
		await pause(124)
		for enemy in b.sim.seats:
			if enemy.team!=my.team:b.sim.retire(enemy,0)
		b.sim.elapsed=299.94
	while not b.sim.finished and Time.get_ticks_msec()<deadline:await pause(2)
	print("NET_DONE ",b.sim.finished," ",b.sim.winner," ",b.sim.alive," ",b.sim.event_id," ",b.net.message," ",b.sim.scores," deaths ",my.deaths)
	await pause(69)
	await finish()

func lens(own):
	var board=Image.create_empty(4*400,6*225,false,Image.FORMAT_RGB8)
	for j in 6:
		own.weapons[0]=j;own.clips[0]=3;own.reload=.0;own.ammo[0]=64
		g.cam.focus_aim=false;g.cam.pitch=-.04
		await pause(9)
		for step in 212:
			await pause(1)
			if b.stage.rack.active==j and step>22:break
		for shot in 4:
			if shot==1:
				g.cam.focus_aim=true;await pause(21)
			if shot==2:
				g.cam.focus_aim=false;await pause(20)
				b.inspect();await pause(40)
			if shot==3:
				b.stage.hand.look=.0
				g.handle_key(KEY_R);await pause(29)
			await RenderingServer.frame_post_draw
			var pix=get_viewport().get_texture().get_image()
			pix.save_jpg(dir+"/Lens"+str(j)+str(shot)+".jpg",.96)
			pix.convert(Image.FORMAT_RGB8)
			pix.resize(400,225,Image.INTERPOLATE_LANCZOS)
			board.blit_rect(pix,Rect2i(0,0,400,225),Vector2i(400*shot,225*j))
		print("LENS ",j," ",b.stage.rack.active," ",b.stage.hand.last)
	board.save_jpg(dir+"/LensAll.jpg",.961)
