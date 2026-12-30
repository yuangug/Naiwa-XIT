extends Node
var runner
var g
var room
var net
var role=""

func ok(label,v,info=null):
	runner.test_status[label]={"passed":bool(v),"info":info}
	print("CHECK ",label," ",bool(v)," ",str(info).left(128))
	return bool(v)

func until(probe,ms=16000):
	var deadline=Time.get_ticks_msec()+ms
	while not probe.call():
		if Time.get_ticks_msec()>deadline:return false
		await get_tree().process_frame
	return true

func settled():
	return room.active and room.wire and not room.wire.replaying and room.wire.pending.is_empty() and room.incoming.is_empty() and g.arena.atlas.dirty.is_empty()

func verify_panels(label):
	await get_tree().create_timer(.97 if (role=="partyhost")== (label=="first") else 1.64).timeout
	await until(settled)
	var ids=PackedInt32Array()
	var buf=g.arena.atlas.removed
	for i in buf.size():
		if buf[i]:ids.append(i)
	var digest=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(ids.to_byte_array())
	ok(label+"_settled",ids.size()==g.arena.atlas.broken and not ids.is_empty(),[ids.size(),digest.finish().hex_encode()])
func run(q,plan):
	runner=q;g=q.g;room=g.room;role=plan
	g.dispatch("mode0")
	await q.snap("solo_home")
	g.handle_key(KEY_F2)
	await q.snap("rooms")
	ok("F2",g.show=="rooms" and room.wire==null and not room.active)
	var initial_server=room.server
	if room.choices.size()>1:
		room.room_key(KEY_TAB)
		ok("switch",room.server!=initial_server and room.entry.is_empty() and room.wire==null)
		await q.snap("alternate")
		room.paste(initial_server+"?room=Abcd3467")
		ok("recognize_origin",room.server==initial_server and room.entry=="ABCD3467" and room.wire==null)
		g.dispatch("room_clear")
		room.paste(initial_server.trim_suffix("/")+".example.invalid/?room=Abcd3467")
		ok("wrong_host",room.server==initial_server and room.entry.is_empty())
	room.room_key(KEY_I)
	g.dispatch("room_join")
	ok("invalid",room.wire==null and not room.hint.is_empty())
	room.paste("https://example.invalid/?room=Abcd-3467")
	ok("foreign",room.entry.is_empty() and not room.hint.is_empty())
	room.paste(room.server+"?room=Abcd-3467")
	ok("parse",room.entry=="ABCD3467")
	g.handle_key(KEY_BACKSPACE)
	ok("backspace",room.entry=="ABCD346")
	g.dispatch("room_clear")
	g.dispatch("room_new")
	g.handle_key(KEY_ESCAPE)
	ok("cancel",room.wire==null and not room.active and g.show=="home")
	g.dispatch("room_menu")
	var entry=OS.get_environment("XIT_CHECK_CODE").strip_edges()
	var via=OS.get_environment("XIT_CHECK_LIST")
	if via in ["public","row","pages"]:
		if not ok("directory",await until(func():return room.got_rows and room.finder==null,12500)):return
		await q.snap("directory")
		room.room_key(KEY_F5)
		ok("refresh",await until(func():return room.finder==null and room.message.is_empty(),12500))
	if via=="pages":
		if not ok("many",room.total>4):return
		room.room_key(KEY_PAGEDOWN)
		if not ok("second_page",await until(func():return room.got_rows and room.page==1,12000)):return
		await q.snap("page2")
		for row in room.directory:
			if row.count==4:
				g.dispatch("room_pick_"+row.code)
				ok("full_disabled",room.wire==null)
		room.room_key(KEY_PAGEUP)
		ok("back_to_first",await until(func():return room.got_rows and room.page==0,12000))
		room.room_key(KEY_DOWN)
		ok("key_select",room.can_join(room.selected))
		g.handle_key(KEY_ENTER)
	elif via=="row":
		var id=room.Wire.parse_code(entry)
		if not ok("available",room.can_join(id)):return
		g.dispatch("room_pick_"+id)
	elif entry!="":
		room.paste(entry)
		if not ok("paste",room.entry.length()==8):return
		await q.snap("code")
		g.handle_key(KEY_ENTER)
	else:
		g.dispatch("room_public" if via=="public" else "room_new")
	await q.snap("joining")
	var ready=await until(func():return settled() or not room.hint.is_empty(),25000)
	if plan=="partyfull":
		ok("full",ready and not room.active and room.hint.contains("满"),room.hint)
		g.handle_key(KEY_ESCAPE)
		return
	if not ok("joined",ready and room.active and g.arena.enabled and room.wire.alive,room.hint):return
	net=room.wire
	if via in ["public","row","pages"]:ok("visible",net.listed and not net.room_name.is_empty())
	elif entry.is_empty():ok("private",not net.listed)
	var out=FileAccess.open(q.directory+"/invite.txt",FileAccess.WRITE)
	out.store_string(net.invite());out.close()
	if OS.get_environment("XIT_CHECK_WEATHER")=="1" and plan=="partyhost":
		if not ok("weather_owner",g.weather.room_host):return
		for key_code in [KEY_T,KEY_T,KEY_T,KEY_T]:g.handle_key(key_code)
		if not ok("night_rain",await until(func():return g.weather.room_sky==7 and g.weather.pool>.98)):return
	print("ROOM_READY ",room.seat," rtt ",net.rtt)
	g.present("pause");await q.snap("room_pause")
	g.dispatch("room_share")
	ok("invite",g.show=="" and room.copied and room.Wire.parse_code(net.invite())==net.code)
	g.handle_key(KEY_TAB)
	ok("room_sandbox",g.arena.enabled and room.active)
	await q.snap("in_room")
	if plan in ["partyhost","partyclient"]:
		if not ok("peer",await until(func():return not room.people.is_empty(),220000)):return
		await q.hold(32)
		await q.snap("together")
		if plan=="partyhost":
			g.pulse()
			if not ok("fire",await until(func():return g.arena.atlas.broken>0 and settled()),g.arena.atlas.broken):return
			await verify_panels("first")
			await q.snap("blast")
			if not ok("receive_R",await until(func():return g.arena.atlas.broken==0),g.arena.atlas.broken):return
			if not ok("receive_impact",await until(func():return g.arena.atlas.broken>0 and settled()),g.arena.atlas.broken):return
			await verify_panels("second")
			if OS.get_environment("XIT_CHECK_WEATHER")=="1":
				if not ok("rain_after_R",g.weather.room_sky==7):return
				g.handle_key(KEY_COMMA)
				if not ok("drying",await until(func():return g.weather.room_sky==3 and g.weather.pool<.76) and g.weather.pool>.0):return
			g.handle_key(KEY_R)
			if not ok("send_R",await until(func():return g.arena.atlas.broken==0 and settled())):return
			await q.hold(63)
			g.arena.green.fell(51,Vector3.FORWARD,0,.94)
			var c=g.arena.crates[0]
			g.arena.break_crate(c,c.global_position,Vector3.FORWARD)
			if not ok("objects",await until(func():return not g.campus.fallen_trees.is_empty() and g.arena.broken_crates>0 and settled())):return
			if not ok("objects_R",await until(func():return g.campus.fallen_trees.is_empty() and g.arena.broken_crates==0)):return
		else:
			if not ok("receive_impact",await until(func():return g.arena.atlas.broken>0 and settled()),g.arena.atlas.broken):return
			await verify_panels("first")
			await q.snap("blast")
			g.handle_key(KEY_R)
			if not ok("send_R",await until(func():return g.arena.atlas.broken==0 and settled())):return
			await q.hold(69)
			g.pulse()
			if not ok("fire",await until(func():return g.arena.atlas.broken>0 and settled()),g.arena.atlas.broken):return
			await verify_panels("second")
			if not ok("receive_R",await until(func():return g.arena.atlas.broken==0),g.arena.atlas.broken):return
			if not ok("objects",await until(func():return not g.campus.fallen_trees.is_empty() and g.arena.broken_crates>0 and settled())):return
			g.handle_key(KEY_R)
			if not ok("objects_R",await until(func():return g.campus.fallen_trees.is_empty() and g.arena.broken_crates==0 and settled())):return
		g.handle_key(KEY_2)
		var start=g.player.position
		g.move_data={x=0.,z=1.,view=g.cam.yaw,jump=false,fast=false,brake=false,rise=0.}
		await q.hold(78)
		g.move_data.clear()
		ok("drive_local",g.player.mode==1 and g.player.position.distance_to(start)>1.,g.player.position.distance_to(start))
		var peer_car=func():
			for rec in room.people.values():
				if rec.body.mode==1 and absf(rec.target.z-171.)>1.:return true
			return false
		ok("drive_peer",await until(peer_car,14000))
		await q.snap("peer_car")
		await q.hold(117)
	else:
		g.pulse()
		ok("shot",await until(func():return settled() and g.arena.atlas.broken>0),g.arena.atlas.broken)
		var ack=net.acked
		net.link.close()
		net.failed("offline")
		net.failed("offline")
		var id=net.player
		g.handle_key(KEY_R)
		ok("reconnect",await until(func():return settled() and net.retries==0 and net.acked>ack and g.arena.atlas.broken==0 and net.player==id),net.acked)
		g.handle_key(KEY_2)
		await q.hold(34)
		await q.snap("car_room")
	ok("connection",room.active and net.acked>0,{"seat":room.seat,"acks":net.acked,"sent":net.sent_syncs,"responses":net.recv_syncs,"rtt":net.rtt,"pending":net.pending.size()})
	g.dispatch("home")
	ok("leave",await until(func():return room.retiring.is_empty() and room.wire==null,6500) and room.people.is_empty() and not room.active and not g.preferred)
	g.dispatch("start")
	await q.hold(12)
	ok("solo",g.show=="" and not g.arena.enabled and not room.active and g.arena.atlas.broken==0)
