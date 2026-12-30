extends Node
# QA path called only from --qa=red382, never mutates the local player profile.
const P=preload("res://code/life_places.gd")
var q
var g
var checks={}
var fails=[]
var shots={}
func verify(k,v,extra=null):
	checks[k]=[v,extra]
	if not v:
		fails.append(k)
		print("FAIL_RED ",k," ",extra)
func snap(key,keep_hud=false):
	if DisplayServer.get_name()=="headless":return
	var previously=g.ui.visible
	g.ui.visible=keep_hud
	await q.snap(key,6)
	g.ui.visible=previously
	shots[key]=[g.cam.position,g.cam.fov,g.cam.yaw,g.cam.pitch]
func run(hook):
	q=hook;g=q.g
	var tour=g.tour
	var seats=g.life.seats
	var h=g.player
	var cam=g.cam
	var world=g.campus
	var atlas=g.arena.atlas
	var size=tour.GROUPS.size()
	var each=true
	for card in tour.GROUPS:
		if not tour.preview.get(card[2]):each=false
		for k in card[3]:
			if not tour.stops.has(k):each=false
	verify("cards",size==18 and each,[tour.preview.size(),size])
	g.handle_key(KEY_I)
	for j in 3:g.handle_key(KEY_TAB)
	await q.hold(2)
	verify("menu",g.show=="tour" and tour.column==13,[g.show,tour.column])
	await snap("new_pages",true)
	g.handle_key(KEY_I)
	g.handle_key(KEY_M)
	verify("open_campus",g.show=="map",g.show)
	await snap("new_map",true)
	if DisplayServer.get_name()=="headless":
		g.dispatch("scenery")
	else:
		var clicked=g.ui.handle_mouse(g.ui.origin+Vector2(421.,115.)*g.ui.scaler)
		verify("map_link_mouse",clicked)
	verify("direct_link",g.show=="tour" and tour.column==13 and tour.row==0,[g.show,tour.column,tour.row])
	g.handle_key(KEY_F12)
	await q.hold(16)
	verify("first",tour.active=="row_seats" and g.show=="" and cam.on_foot_eyes,[tour.active,g.show,cam.on_foot_eyes])
	await snap("red_arrival",true)
	var start=h.position
	g.handle_key(KEY_U)
	await q.hold(7)
	verify("first_seated_eyes",cam.on_foot_eyes and not h.rig.visible,cam.on_foot_eyes)
	var n=int(seats.current.get("num",-1))
	verify("sit",seats.enabled and n>0 and seats.current.kind=="seat",[n,h.position,start])
	await snap("in_row_1",true)
	for j in [2,3]:
		g.handle_key(KEY_DOWN)
		await q.hold(3)
		verify("row"+str(j),seats.current.get("num",-1)==n+22*(j-1),seats.current)
		await snap("in_row_"+str(j),j==3)
	g.handle_key(KEY_LEFT)
	verify("next",seats.current.get("num",-1)==n+43,seats.current)
	g.handle_key(KEY_H)
	await q.hold(6)
	await snap("seated_view",true)
	g.handle_key(KEY_U)
	await q.hold(5)
	verify("stand",not seats.enabled and h.position.distance_to(start)<.19,[h.position,start])
	var misses=[]
	for i in P.SEATS:
		var entry=seats.red_rows[i]
		seats.sit(entry)
		if not seats.enabled or h.position.distance_to(P.seat_point(i))>.018 or seats.current.num!=i+1 or not cam.sitting:misses.append(i)
		seats.leave()
		if (i+1)%16==0:await q.hold(1)
	verify("seats",misses.is_empty() and seats.red_rows.size()==198,misses)
	var trail=tour.TRAIL
	var walked=[]
	for j in 25:
		var k=trail[j]
		if j>0:g.handle_key(KEY_F12)
		await q.hold(11)
		var r=tour.candidate(tour.stops[k])
		var delta=999. if r.is_empty() else h.position.distance_to(r[0])
		verify("visit_"+k,tour.active==k and h.grounded and delta<.32,[tour.active,delta,h.position,h.grounded])
		walked.append(k)
		await snap(k)
	g.handle_key(KEY_F12)
	await q.hold(6)
	verify("next_trail",tour.active==trail[25],tour.active)
	tour.go(g,"rc_field")
	cam.on_foot_eyes=true
	await q.hold(5)
	var pl=h.position
	var levels=[]
	g.move_data={x=0.,z=1.,view=cam.yaw,jump=false,fast=false,brake=false,rise=0.}
	for j in 64:
		await q.hold(1)
		levels.append(h.position.y)
	g.move_data={}
	await q.hold(6)
	verify("walk_flat",levels.max()-levels.min()<.013 and pl.distance_to(h.position)>1.2,[pl,h.position,levels.min(),levels.max()])
	tour.go(g,"row_seats")
	cam.on_foot_eyes=true
	g.arena.set_mode(true)
	cam.sandbox=true
	await q.hold(7)
	var at=P.seat_point(79)
	var hit=world.cast(at+Vector3.UP*.812,at-Vector3.UP*.28,1)
	verify("seat_collision",not hit.is_empty() and hit.collider.has_meta("panel"),str(hit.get("collider")))
	if not hit.is_empty():
		var id=hit.collider.get_meta("panel",-1)
		var ct=g.arena.impact(hit.position,(hit.position-cam.position).normalized(),hit.collider,1.,1,Vector3.UP)
		await q.hold(22)
		verify("fracture",ct>0 and atlas.broken>0,[id,ct,atlas.broken,atlas.last_label])
		await snap("break")
		g.arena.reset(false)
		await q.hold(12)
		var again=world.cast(at+Vector3.UP*.812,at-Vector3.UP*.28,1)
		verify("restored",atlas.broken==0 and not again.is_empty() and again.position.distance_to(hit.position)<.002 and again.collider.get_meta("panel",-1)==id,[atlas.broken,id,again.get("position")])
		await snap("restored")
	g.arena.set_mode(false)
	cam.sandbox=false
	tour.go(g,"rc_pool")
	world.set_light(2)
	await q.hold(14)
	await snap("pool_evening")
	world.set_light(0)
	tour.go(g,"rc_field")
	await q.hold(6)
	if DisplayServer.get_name()!="headless":
		var eye=h.position+Vector3.UP*32.
		cam.set_process(false)
		g.set_process(false)
		g.set_physics_process(false)
		cam.position=eye
		cam.look_at(eye-Vector3.UP,P.Y)
		cam.fov=65.
		await snap("taiji_aerial")
		cam.position=P.seat_point(69)+P.X*2.-P.Y*6.8+Vector3.UP*5.9
		cam.look_at(P.seat_point(101))
		cam.fov=58.
		await snap("three_rows")
		g.set_process(true)
		g.set_physics_process(true)
	var summary={version=ProjectSettings.get_setting("application/config/version"),cards=size,checks=checks,failures=fails,pictures=shots,route=walked}
	var file=FileAccess.open(q.directory+"/red382.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(summary,"\t"));file.close()
	print("RED382_GAMETEST ",checks.size(),"  failed ",fails,"  captures ",shots.size())
	get_tree().quit(0 if fails.is_empty() else 4)
