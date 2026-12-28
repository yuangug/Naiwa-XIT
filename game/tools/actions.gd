extends Node
const Hero=preload("res://code/player.gd")
var qa
var g
var hero
var shop
var cam
var school
var data:Dictionary
var stopped=false
func hold(n=6):
	for i in n:await get_tree().physics_frame
func take(name:String,n=1):
	if DisplayServer.get_name()=="headless":return
	await qa.snap(name,n)
func pos(v:Vector3):
	return [snappedf(v.x,.001),snappedf(v.y,.001),snappedf(v.z,.001)]
func drive(z:float,x=0.,fast=false,rise=0.):
	g.move_data={x=x,z=z,view=cam.yaw,jump=false,fast=fast,brake=false,rise=rise}
func stop():
	g.move_data={}
func kit(k):
	g.handle_key(KEY_5+k)
func key(code:int,on:bool):
	var ev=InputEventKey.new()
	ev.physical_keycode=code;ev.keycode=code;ev.pressed=on
	ev.ctrl_pressed=on and code==KEY_CTRL
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
func place(point:Vector3,heading:float,mode:int,eye=-.181,air=0.):
	var floor_hit=school.cast(point+Vector3.UP*3.2,point+Vector3.DOWN*16.,1)
	var ground=floor_hit.position if floor_hit else point
	hero.set_spawn(ground+Vector3.UP*(air+.035),heading,mode)
	cam.align(heading,eye)
	g.coach=0.;g.ui.alert_time=0.
func verify(key_name:String,ok:bool,details={}):
	data[key_name]={"passed":ok,"info":details}
	print("CASE ",key_name," ",ok," ",JSON.stringify(details).left(580))
func settle(n=95):
	for i in n:
		await get_tree().physics_frame
		if shop.atlas.dirty.is_empty() and shop.atlas.pending.is_empty() and shop.atlas.cascade.is_empty() and shop.rockets.is_empty() and shop.deferred_parts.is_empty():break
func weapons():
	g.dispatch("mode1");g.start_game()
	await hold(20)
	var al=shop.atlas
	for row in [[17,0,.145,"gate"],[10,0,.488,"lib"],[5,1,.161,"food"],[6,2,.104,"houde"],[1,0,.065,"shiyu"],[15,0,.077,"bar"],[19,0,.098,"gym"]]:
		stop()
		g.handle_key(KEY_R)
		g.warp(row[0]);kit(row[1])
		var title=row[3]
		var yaw=cam.yaw
		cam.align(yaw,row[2])
		g.coach=0.;g.ui.alert_time=0.
		await hold(16)
		var p=cam.position
		var d=-cam.global_basis.z
		var hit=school.cast(p,p+d*207.,1|4|2)
		var hitpoint=hit.position if hit else p+d*200.
		var first=hitpoint.distance_to(p) if hit else 207.
		await take(title+"_1_before")
		var t0=Time.get_ticks_msec()
		g.pulse()
		var ticks=0
		while (not shop.rockets.is_empty() or ticks<1) and ticks<221:
			await hold(1)
			ticks+=1
		var immediate=al.broken
		await take(title+"_2_impact",3)
		if row[1]==1:
			for i in 6:
				await hold(8)
				cam.yaw+=.029
				g.pulse()
		await hold(16)
		await take(title+"_3_fall")
		await settle()
		await hold(64)
		await take(title+"_4_after")
		var after=school.cast(p,p+d*207.,1|4|2)
		var end=after.position.distance_to(p) if after else 207.
		var restored=al.damaged.size()
		var check={assembly=al.last_label,first=first,hit=pos(shop.last_point),pieces=al.broken,collapses=al.dropped,tick=ticks,detached=shop.real_shards,tiles=restored,crates=shop.broken_crates,after=end,shots=shop.shots,spent=Time.get_ticks_msec()-t0}
		g.handle_key(KEY_R)
		await hold(4)
		var replacement=school.cast(p,p+d*207.,1|4|2)
		var distance=replacement.position.distance_to(p) if replacement else 207.
		check["restored_distance"]=distance
		verify(title,check.pieces>0 and restored>0 and check.detached>0 and absf(distance-first)<.04 and al.broken==0 and shop.fragments.is_empty(),check)
		if title=="gate":await take("gate_5_reset")
	g.handle_key(KEY_TAB)
	await hold(3)
	g.pulse()
	verify("daily_locked",not shop.enabled and shop.shots==0 and shop.rockets.is_empty() and al.broken==0 and not shop.mount.visible)
func slope():
	g.dispatch("mode0");g.start_game()
	await hold(10)
	var test_start=Vector3(-3.5625,-2.84,63.5625)
	place(test_start,.058,1,-.132)
	await hold(21)
	await take("slope_dawn")
	var h=hero.position
	var prev=h
	var max_jump=0.
	var errors=[]
	var path=[]
	drive(1.)
	for i in 154:
		await hold(1)
		max_jump=maxf(absf(hero.position.y-prev.y),max_jump)
		prev=hero.position
		if i%14==0:path.append(pos(prev))
		if hero.grounded:errors.append(hero.tire_contact.duplicate())
		if i in [65,97,121]:await take("slope_"+str(i))
	stop()
	var worst=0.
	for v in errors:
		for d in v:worst=maxf(worst,absf(d))
	verify("slope",hero.position.z<39. and hero.position.y>-.47 and max_jump<.34,{path=path,y_jump=max_jump,contact_error=worst,car_end=pos(hero.position)})
	school.set_light(3)
	place(Vector3(-69.8125,0.,-47.0625),1.329,3,-.38,10.9)
	await hold(15)
	await take("stairs_night")
	school.set_light(0)
	await hold(8);await take("stairs_day")
	cam.align(1.718,-.678)
	await hold(12);await take("stairs_wide")
func flight():
	g.test_real_input=true
	place(Vector3(-555.41,-7.22,99.22),.962,3,-.22,2.)
	await hold(10)
	var heights=[]
	for code in [KEY_SPACE,KEY_X,KEY_Z,KEY_CTRL,KEY_UP,KEY_DOWN]:
		var base=hero.position.y
		key(code,true)
		await hold(35)
		var reading=g.input_state()
		var a=hero.ascent
		var delta=hero.position.y-base
		heights.append([OS.get_keycode_string(code),reading.rise,snappedf(delta,.01),snappedf(a,.01)])
		if code==KEY_X:await take("descending")
		if code==KEY_SPACE:await take("climbing")
		key(code,false)
		await hold(18)
	var drift=hero.position.y
	await hold(62)
	var stable=absf(hero.position.y-drift)<.025
	key(KEY_X,true)
	await hold(134)
	key(KEY_X,false)
	await hold(16)
	await take("landed")
	verify("height_keys",heights[0][2]>2. and heights[1][2]< -2. and heights[2][2]>2. and heights[3][2]< -2. and heights[4][2]>2. and heights[5][2]< -2. and stable and hero.air_height<.13,{inputs=heights,ground_gap=hero.air_height,hover=stable})
	g.test_real_input=false
func tree_contact():
	var tree=Vector3(-193.85,.64,57.63)
	var dir=Vector3(.834,0.,-.551).normalized()
	var origin=tree+dir*5.78
	place(origin,Hero.yaw_to(-dir),1,-.181)
	cam.align(Hero.yaw_to(-dir)+1.18,-.194)
	cam.delay=30.
	await hold(8)
	var p=hero.position
	await take("tree_start")
	drive(1.)
	var near=999.
	var assisted=false
	var closest=0.
	var max_wheel=0.
	var error=0.
	for i in 106:
		await hold(1)
		if hero.assistance>0.:assisted=true
		var dist=Vector2(hero.position.x-tree.x,hero.position.z-tree.z).length()
		near=minf(near,dist)
		max_wheel=maxf(max_wheel,hero.wheel_travel)
		if hero.grounded:
			for val in hero.tire_contact:error=maxf(error,absf(val))
		if i==54:await take("tree_contact")
		if i==84:await take("tree_out")
	var stuck=hero.position
	drive(-1.)
	await hold(60)
	stop()
	var back=hero.position.distance_to(stuck)
	verify("tree_reverse",near>1.84 and back>2.23,{origin=pos(p),end=pos(stuck),nearest=near,reversed=back,wheel_max=max_wheel,contact_error=error,assisted=assisted})
	g.handle_key(KEY_G)
	await hold(12);await take("tree_recover")
	var floor1=school.cast(hero.position+Vector3.UP*.35,hero.position+Vector3.DOWN*1.39,64)
	verify("recover",not floor1.is_empty() and hero.mode==1 and not hero.intersects_building(),{point=pos(hero.position),recoveries=hero.road_recoveries})
func run(parent,plan):
	qa=parent;g=qa.g;hero=g.player;shop=g.arena;cam=g.cam;school=g.campus;data=qa.test_status
	if plan in ["weapons","full"]:await weapons()
	if plan in ["mobility","full","flight"]:
		await slope()
		await flight()
		await tree_contact()
	if plan=="ramp":await slope()
	if plan=="greens":await trees_test()
	if plan=="orbit":await orbit_test()
	if plan=="lakes":await water_views()
	if plan=="wading":await wading()
	if plan=="shore":await shore_performance()
	if plan=="objects":await objects_test()
	if plan in ["water","objects"]:
		if plan=="water":
			g.dispatch("mode1");g.start_game();await hold(12)
		await spray_test()
	if plan=="targets":
		g.dispatch("mode1");g.start_game();await hold(11)
		await target_examples()
	if plan in ["preview","tour"]:await blasts(plan)
	if plan=="search":find_fronts()
	if plan=="rates":await stress_test()
	if plan=="bench":await bench()
	if plan=="controls":await controls()
	if plan=="recovery":await recovery_cases()
	if plan=="filming":await filming()
	if plan=="wetfilm":
		g.dispatch("quality2");g.dispatch("mode1");g.start_game()
		await hold(9);await film_water()
	if plan=="street":await street()
	if plan in ["ram","full"]:await ram_all()

func find_fronts():
	var result={}
	var shape=BoxShape3D.new()
	shape.size=Vector3(3.68,2.34,6.12)
	var q=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.collision_mask=2|4|128
	for k in ["FOOD_B","FOOD_A","SHIYU","HOUDE","HUAIDE","RIXIN","LIB","MUSIC","DORM_HUI","DORM_MIN","STAFF_1","GYM","ZHENGXIN_W","ZHISHAN","MINGDE_S","WORKSHOP","STUDENT","MED","GATE1","AFFIL","EXPO"]:
		var entry=school.world_info.labels[k]
		var poly=[]
		var mid=Vector3(entry.xy[0],entry.z,-entry.xy[1])
		for x in entry.poly:poly.append(Vector3(x[0],entry.z,-x[1]))
		var choices=[]
		for j in poly.size():
			var a=poly[j];var b=poly[(j+1)%poly.size()]
			var edge=(b-a).normalized()
			var dir=Vector3(edge.z,0.,-edge.x)
			if dir.dot(mid-a)<0.:dir=-dir
			for f in [.5,.266,.732,.14,.87,.37,.62]:
				var wall=a.lerp(b,f)
				var near=wall-dir*10.
				var h=school.cast(near+Vector3.UP*1.9,near+Vector3.DOWN*5.1,32)
				if not h or absf(h.position.y-wall.y)>.914:continue
				near=h.position
				q.transform=Transform3D(Basis(Vector3.UP,-Hero.yaw_to(dir)),near+Vector3.UP*1.48)
				if not school.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():continue
				var begin=near+Vector3.UP*1.076
				var hit=school.cast(begin,begin+dir*16.,1|2|4)
				if not hit or not hit.collider.has_meta("panel"):continue
				var tile=hit.collider.get_meta("panel")-50000
				var aa=shop.atlas
				var ab=aa.groups[aa.area_owner[aa.tile_members[aa.tile_ranges[tile]]]].id
				if k!=ab:continue
				var dist=begin.distance_to(hit.position)
				if dist<6.1:continue
				var score=absf(near.y-wall.y)*2.3+absf(f-.5)+absf(dist-10.)*.116
				var side=Vector3(-dir.z,0.,dir.x)
				for d in [-1.981,0.,1.981]:
					var z=begin+side*d
					var front=school.cast(z,z+dir*(dist-.521),1|2|4)
					if front and not front.collider.has_meta("panel"):score+=5.
					var back=school.cast(z+Vector3.UP*2.46,z-dir*10.+Vector3.UP*4.2,1|2)
					if back:score+=1.
				choices.append([snappedf(score,.001),pos(near),Hero.yaw_to(dir),dist])
		choices.sort_custom(func(a,b):return a[0]<b[0])
		result[k]=choices.slice(0,4)
	data["fronts"]=result
	print("FRONTS ",result.size())
func check_drive(k,where,angle,dist,mode,record=false):
	stop()
	g.handle_key(KEY_R)
	await hold(3)
	var p=school.v(where)
	var dir=Hero.forward(angle)
	hero.set_spawn(p+Vector3.UP*.03,angle,mode)
	cam.align(angle,-.181)
	g.coach=0.;g.ui.alert_time=0.
	await hold(12)
	if record:await take(k+"_0_ready")
	var start=hero.position
	var centre=start+Vector3.UP*1.08
	var original=school.cast(centre,centre+dir*(dist+3.25),256)
	var start_tick=Time.get_ticks_msec()
	var furthest=0.
	var n=0;var count=0;var high=0.
	drive(1.)
	var points=[]
	for j in 358:
		await hold(1)
		var at=(hero.position-start).dot(dir)
		if j in [112,165,260,320] and hero.get_slide_collision_count()>0:
			var h=hero.get_slide_collision(0)
			print("CONTACT ",k," ",h.get_collider().name," ",h.get_position()," ",h.get_normal()," ",hero.bump_obstacle," ",hero.speed," H ",hero.heading)
		furthest=maxf(at,furthest)
		high=maxf(high,hero.position.y-start.y)
		if j%30==0:points.append(pos(hero.position))
		if shop.blade_breaks>0:
			if count==0:
				n=j
				if record:await take(k+"_1_push")
			count+=1
		if record and count==21:await take(k+"_2_open")
		if furthest>dist+5.23:break
		if j>215 and furthest<dist-2. and count==0:break
	stop()
	var pushed=shop.blade_breaks
	var where_now=hero.position
	await settle(100)
	if record:
		await take(k+"_3_inside")
		cam.align(angle+PI,-.135)
		await hold(11);await take(k+"_4_exit")
	var post=school.cast(centre,centre+dir*(dist+3.),256)
	var comparison={travel=snappedf(furthest,.01),dist=snappedf(dist,.01),delta=snappedf(furthest-dist,.01),parts=pushed,detached=shop.real_shards,high=snappedf(high,.01),first=n,through=post.is_empty(),before=not original.is_empty(),end=pos(where_now),path=points}
	g.handle_key(KEY_R)
	await hold(5)
	var final=school.cast(centre,centre+dir*(dist+3.25),256)
	comparison["reset"]=not final.is_empty() and shop.atlas.broken==0 and shop.fragments.size()==0
	verify("ram_"+k,comparison.before and comparison.reset and furthest>dist+2. and comparison.through and pushed>0,comparison)
	return comparison
func ram_all():
	g.dispatch("mode1");g.start_game()
	await hold(4)
	find_fronts()
	for k in data.fronts:
		if OS.get_cmdline_user_args().has("--diag") and k not in ["FOOD_A","LIB","GATE1"]:continue
		var rows=data.fronts[k]
		if rows.size()==0:continue
		var row=rows[0]
		await check_drive(k,row[1],row[2],row[3],2,DisplayServer.get_name()!="headless" and k in ["HOUDE","GYM","SHIYU","FOOD_B","DORM_HUI","LIB","MUSIC"])

func walk_breach(id,p,yaw,depth):
	var dir=Hero.forward(yaw)
	stop()
	g.handle_key(KEY_R)
	hero.set_spawn(p+Vector3.UP*.037,yaw,0)
	cam.align(yaw,-.037)
	await hold(17)
	drive(1.,0.,true)
	await hold(148)
	stop()
	var before=(hero.position-p).dot(dir)
	hero.set_spawn(p+Vector3.UP*.037,yaw,0)
	cam.align(yaw,-.031)
	g.coach=0.;g.ui.alert_time=0.;kit(0)
	await hold(19)
	await take("walk_"+id+"_1")
	g.pulse()
	await settle()
	await hold(34)
	await take("walk_"+id+"_2")
	var atlas=shop.atlas
	var broken=atlas.broken
	var cut=atlas.cut_faces
	drive(1.,0.,true)
	for i in 159:
		await hold(1)
		if i==76:await take("walk_"+id+"_3")
	stop()
	var distance=(hero.position-p).dot(dir)
	var inside=hero.position
	await hold(7)
	cam.align(yaw+PI,-.101)
	await hold(32)
	await take("walk_"+id+"_4")
	drive(1.,0.,true)
	await hold(153)
	stop()
	var back=(hero.position-p).dot(dir)
	var landed=shop.land_events
	g.handle_key(KEY_R)
	await hold(3)
	verify("opening_"+id,broken>0 and cut>0 and before<depth+.257 and distance>depth+2. and back<depth-1. and shop.atlas.broken==0 and shop.fragments.is_empty(),{before=before,inside=pos(inside),depth=depth,travel=distance,back=back,broken=broken,rims=cut,contacts=landed})

func stress_test():
	stop();g.dispatch("mode1");g.start_game()
	await hold(5)
	find_fronts()
	for title in ["DORM_HUI","SHIYU","FOOD_B","HUAIDE"]:
		var row=data.fronts[title][0]
		await walk_breach(title,school.v(row[1]),row[2],row[3])
	stop();g.handle_key(KEY_R)
	var t=Time.get_ticks_msec()
	var n=0;var scene_count=0;var peak_rb=0;var peak_dirty=0;var world_tiles=0
	var high=0
	var prev=Time.get_ticks_usec()
	for group in shop.atlas.groups:
		# If an overlapping blast already removed a whole object it was also hit.
		var k=group.first+int(group.count*.51)
		if shop.atlas.removed[k]:
			var intact=false
			for x in range(group.first,group.first+group.count):
				if not shop.atlas.removed[x]:
					intact=true;k=x;break
			if not intact:
				scene_count+=1
				continue
		var impact=shop.atlas.box_centers[k]
		var hit=shop.impact(impact,Vector3.FORWARD,null,1.122,0,Vector3.RIGHT)
		if hit>0 and shop.atlas.removed[k]:scene_count+=1
		n+=hit
		await hold(6)
		peak_rb=maxi(peak_rb,shop.fragments.size())
		peak_dirty=maxi(peak_dirty,shop.atlas.dirty.size())
		high=maxi(high,Time.get_ticks_usec()-prev)
		prev=Time.get_ticks_usec()
	await settle(720)
	var broken=shop.atlas.broken
	var al=shop.atlas
	world_tiles=al.damaged.size()
	var resolved=al.dirty.is_empty() and al.pending.is_empty() and al.cascade.is_empty()
	var lost=al.dropped
	var events=shop.land_events
	var trees=school.fallen_trees.size()
	var real=shop.real_shards
	g.handle_key(KEY_R)
	await hold(19)
	var dirty=false
	for k in school.blocks:
		var tile=school.blocks[k]
		if tile.mi.mesh!=tile.original or not tile.mi.visible or (tile.collider and (tile.collider.disabled or tile.collider.shape!=tile.shape)):dirty=true
	verify("assembly_stress",not dirty and resolved and scene_count==al.groups.size() and al.broken==0 and shop.fragments.is_empty() and al.file_errors==0 and shop.rockets.is_empty() and al.damaged.is_empty() and peak_rb<=shop.limit,{count=scene_count,removed=broken,physical=real,dropped=lost,contacts=events,peak=peak_rb,peak_queue=peak_dirty,cached=al.cache_peak,tiles=world_tiles,quiescent=resolved,elapsed=Time.get_ticks_msec()-t,slot_cost=high,reset=not dirty})
	g.handle_key(KEY_TAB)
	await hold(6)
	verify("restore_roam",school.fallen_trees.is_empty() and not shop.enabled and not shop.mount.visible and shop.props.get_child_count()==0 and school.people.all(func(x):return x.visible))

func blasts(plan):
	g.dispatch("mode1");g.start_game()
	var report=[]
	for row in [[17,0,.137,0],[6,0,.085,0],[10,2,.284,3],[5,1,.114,0],[1,0,.191,1],[19,2,.11,0]]:
		g.handle_key(KEY_R);g.warp(row[0])
		school.set_light(row[3]);kit(row[1])
		cam.align(cam.yaw,row[2])
		g.ui.alert_time=0.;g.coach=0.
		await hold(19)
		var label="%02d_%d"%[row[0],row[1]]
		var then=Time.get_ticks_usec()
		g.pulse()
		var n=0
		while shop.rockets.size() and n<208:
			await hold(1);n+=1
		for i in 136:
			if i in [0,4,11,19,37,66,132] and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				var im=get_viewport().get_texture().get_image()
				var fname=label+"_%03d"%i
				im.save_jpg(qa.directory+"/"+fname+".jpg",.949)
				qa.pictures.append(fname)
			await hold(1)
		report.append([label,shop.atlas.broken,shop.real_shards,shop.land_events,n,(Time.get_ticks_usec()-then)*.001])
		if plan=="preview" and row[0]==10:break
	print("BLASTS ",report)
	data["blast"]=report

func stats(samples):
	if samples.is_empty():return {}
	samples.sort()
	var total=0.
	for v in samples:total+=v
	return {"frames":samples.size(),"fps":snappedf(1000.*samples.size()/total,.1),"p50":snappedf(samples[int(samples.size()*.5)],.01),"p95":snappedf(samples[int(samples.size()*.95)],.01),"p99":snappedf(samples[int(samples.size()*.99)],.01),"max":snappedf(samples[-1],.01)}
func measure(label:String,armed:bool,seconds:float):
	var a=shop.atlas
	a.waits=0;a.misses=0;a.rebuild_time=0;a.prepare_time=0;a.apply_time=0;a.decode_time=0;a.max_tile=0;a.worst_tile=-1;a.rebuilds=0
	shop.work_usec=0;shop.peak_debris=0;shop.peak_impact=0
	var timers=[]
	var hits=[]
	var begin=Time.get_ticks_usec()
	var prev=begin
	var last_fire=shop.shots
	var edited=shop.atlas.broken
	var counter=0
	var last_changed=edited
	var max_slow=0.
	var last_rocket=shop.projectiles_hit
	var event=0
	var current=0.
	while current<seconds:
		await get_tree().process_frame
		var ts=Time.get_ticks_usec()
		var diff=(ts-prev)*.001
		current=(ts-begin)*.000001
		prev=ts
		if current>.163:timers.append(diff)
		if shop.atlas.broken>last_changed or last_rocket!=shop.projectiles_hit:
			hits.append(diff)
			last_changed=shop.atlas.broken
			last_rocket=shop.projectiles_hit
		if armed:
			if shop.pulse_time<=.0:
				g.pulse()
			cam.yaw=hero.heading+sin(current*1.281)*.572
			cam.pitch=.272+cos(current*.86)*.179
		counter+=1
	var meta={"all":stats(timers),"impact":stats(hits),"shots":shop.shots-last_fire,"cleared":shop.atlas.broken-edited,"debris":shop.fragments.size()}
	meta["us"]={"waits":a.waits,"miss":a.misses,"rebuilds":a.rebuilds,"rebuild":a.rebuild_time,"prepare":a.prepare_time,"apply":a.apply_time,"decode":a.decode_time,"max_tile":a.max_tile,"worst":a.worst_tile,"max_work":shop.work_usec,"max_debris":shop.peak_debris,"max_impact":shop.peak_impact}
	verify(label,not armed or meta.shots>1 and meta.cleared>0,meta)
func bench():
	g.dispatch("mode1");g.start_game()
	await hold(8)
	g.warp(10);await hold(33)
	await measure("idle",false,2.5)
	await measure("rocket",true,5.33)
	g.handle_key(KEY_R);g.warp(5);kit(1)
	await hold(22)
	await measure("pulse",true,4.5)
	g.handle_key(KEY_R);g.warp(1);kit(2)
	await hold(22)
	await measure("lob",true,5.67)
	g.handle_key(KEY_R)
	await hold(5)
	verify("empty_effects",shop.effects.get_child_count()==0 and shop.rockets.is_empty() and shop.atlas.burns.is_empty())

func is_restored():
	var a=shop.atlas
	return a.damaged.is_empty() and a.burns.is_empty() and a.dirty.is_empty() and a.cascade.is_empty() and a.active_checks.is_empty() and a.pending.is_empty() and a.broken==0 and a.changed_groups.is_empty() and shop.fragments.is_empty() and shop.deferred_parts.is_empty() and shop.rockets.is_empty() and shop.clouds.is_empty() and shop.effects.get_child_count()==0 and school.fallen_trees.is_empty() and shop.marks.stamps==0 and school.water.waves.is_empty() and shop.green.stumps.is_empty()

func recovery_cases():
	g.dispatch("mode1")
	g.start_game()
	await hold(14)
	var checks=0
	var al=shop.atlas
	var initial_objects=shop.props.get_child_count()
	var f=0
	for i in 12:
		kit(i%3)
		g.warp(17 if i%2==0 else 10)
		await hold(17)
		g.pulse()
		await hold([2,7,18,22,35,52][i%6])
		if al.broken!=0:f+=1
		g.handle_key(KEY_R)
		await hold(6)
		if is_restored() and shop.props.get_child_count()==initial_objects:checks+=1
	verify("restore_in_flight",checks==12 and f>=3 and al.file_errors==0,{clean=checks,hits=f,baseline=initial_objects})
	g.warp(17);kit(0)
	cam.align(cam.yaw,.137)
	await hold(16)
	g.pulse()
	await hold(46)
	var p=shop.last_point
	var before=shop.fragments.size()
	shop.impact(p,Vector3.FORWARD,null,1.12,0,Vector3.UP)
	await hold(2)
	verify("wake_rubble",shop.secondary_hits>0 and before>0,{initial_bodies=before,woken=shop.secondary_hits,remaining=shop.fragments.size()})
	var active=shop.active_time
	g.present("pause")
	var n=shop.atlas.broken
	await hold(22)
	verify("pause",shop.active_time==active and n==shop.atlas.broken and shop.fragments.all(func(row):return row[0].freeze))
	g.back();await hold(6)
	g.toggle()
	await hold(16)
	verify("exit_before_settle",is_restored() and not shop.enabled and not shop.mount.visible and shop.props.get_child_count()==0)
	g.toggle()
	find_fronts()
	var front=data.fronts["DORM_HUI"][0]
	var p1=school.v(front[1])
	var yaw=front[2]
	hero.set_spawn(p1+Vector3.UP*.037,yaw,0)
	cam.align(yaw,-.031)
	kit(0);await hold(17)
	g.pulse();await settle()
	drive(1.,0.,true)
	await hold(159);stop()
	await hold(5)
	var original=hero.position
	var tag=al.inside_changed_building(original)
	var cnt=hero.road_recoveries
	await take("before_restore_inside")
	g.handle_key(KEY_R)
	await hold(33)
	await take("after_restore_outside")
	verify("exit_when_enclosed",is_restored() and tag=="DORM_HUI" and not hero.intersects_building() and hero.road_recoveries>cnt,{start=pos(original),after=pos(hero.position),tag=tag,rescues=hero.road_recoveries-cnt})
	var totals=[]
	for idx in 3:
		g.dispatch("quality"+str(idx))
		g.warp(17);kit(0);g.ui.alert_time=0.;g.coach=0.
		await hold(18)
		g.pulse()
		await hold(23)
		await take("detail"+str(idx),2)
		totals.append([school.quality,shop.atlas.broken,shop.effects.peak,shop.effects.fronts.size()])
		g.handle_key(KEY_R);await hold(6)
	verify("quality_tiers",is_restored() and totals.all(func(x):return x[1]>1) and totals[0][3]==0 and totals[2][3]>0,{cases=totals})

func street():
	g.dispatch("mode0");g.start_game()
	await hold(8)
	for row in [["R01",3,0.],["R13",4,0.],["R07",1,.13],["R35",1,.14]]:
		var pts=school.world_info.roads[row[0]].pts
		var a=pts[row[1]-1];var b=pts[row[1]]
		var A=Vector3(a[0],0.,a[1])
		var B=Vector3(b[0],0.,b[1])
		var dir=(B-A).normalized()
		var yaw=atan2(dir.x,-dir.z)
		var hit=school.cast(A.lerp(B,row[2])+Vector3.UP*13.,A.lerp(B,row[2])+Vector3.DOWN*25.,64)
		var site=hit.position
		place(site,yaw,1,-.156)
		await hold(7)
		await take(row[0]+"_start")
		drive(1.)
		for t in 132:
			await hold(1)
			if t in [55,96,130]:await take(row[0]+"_"+str(t))
		stop()
		if row[0]=="R13":
			place(site+dir*9.-Hero.right(yaw)*.64,yaw-PI*.5,0,.028)
			await hold(5);await take("stairs")
			drive(1.);await hold(172);stop()
			await take("stairs_top")
			print("STAIR R13 ",site," ",hero.position)
		verify("street_"+row[0],hero.position.y>-12.)

func slate(seg:String):
	var state={"trees":shop.green.tree_count,"bush":shop.green.bushes,"kmh":shop.green.last_tree_kmh,"frame":Engine.get_process_frames(),"tick":Engine.get_physics_frames(),"pieces":shop.atlas.broken,"dropped":shop.atlas.dropped,"bodies":shop.real_shards,"at":pos(hero.position),"alt":hero.air_height,"pushed":shop.blade_breaks,"weapon":shop.weapon}
	if not data.has("timeline"):data.timeline={}
	data.timeline[seg]=state
	print("TAKE ",seg," ",JSON.stringify(state))
func clear_hints():
	g.coach=0.
	g.ui.alert_time=0.
func shooting_mark(index:int,w:int,pitch:float,day:int):
	stop();g.handle_key(KEY_R)
	g.warp(index);kit(w)
	school.set_light(day)
	cam.focus_aim=false
	cam.align(cam.yaw,pitch)
	clear_hints()
func filming():
	# Only QA steers this take. Same physics, input dispatch and rendering as the exported game.
	g.dispatch("quality2")
	g.dispatch("mode1")
	g.start_game()
	await hold(6)
	find_fronts()
	g.actor_index(0)
	await film_greenery()
	shooting_mark(17,0,.137,0)
	await hold(15)
	slate("gate")
	await hold(31)
	g.pulse()
	await hold(35)
	slate("gate_impact")
	await hold(139)
	g.handle_key(KEY_R)
	slate("restore")
	await hold(50)
	g.actor_index(2)
	shooting_mark(6,0,.085,0)
	await hold(12)
	slate("arcade")
	cam.focus_aim=true
	await hold(27)
	g.pulse()
	await hold(6)
	g.handle_key(KEY_Y)
	slate("slow")
	await hold(138)
	g.handle_key(KEY_Y)
	await hold(18)
	cam.focus_aim=false
	await hold(57)
	slate("arcade_open")
	g.actor_index(0)
	shooting_mark(5,1,.148,0)
	cam.focus_aim=true
	await hold(15)
	slate("pulse")
	var yaw=cam.yaw
	await hold(12)
	for n in 112:
		cam.yaw=yaw-.142+float(n)*.00241
		cam.pitch=.155+sin(n*.055)*.044
		if shop.pulse_time<=0.:g.pulse()
		await hold(1)
	cam.focus_aim=false
	await hold(39)
	slate("pulse_open")
	g.actor_index(3)
	shooting_mark(10,2,.284,3)
	await hold(18)
	slate("night")
	await hold(18)
	g.pulse()
	await hold(69)
	slate("night_blast")
	await hold(115)
	slate("night_after")
	g.actor_index(0)
	school.set_light(0)
	g.handle_key(KEY_R)
	var row=data.fronts["SHIYU"][0]
	hero.set_spawn(school.v(row[1])+Vector3.UP*.036,row[2],2)
	cam.align(row[2]-.39,-.19)
	kit(0)
	clear_hints()
	await hold(14)
	slate("crawler")
	drive(1.)
	for n in 150:
		cam.delay=3.
		cam.yaw=row[2]-.39+smoothstep(1.,87.,n)*.409
		await hold(1)
		if n==114:slate("ram")
	stop()
	slate("inside")
	g.handle_key(KEY_R)
	row=data.fronts["DORM_HUI"][0]
	hero.set_spawn(school.v(row[1])+Vector3.UP*.037,row[2],0)
	cam.align(row[2],-.031)
	clear_hints()
	await hold(19)
	slate("wall")
	await hold(19)
	g.pulse()
	await hold(83)
	slate("pass")
	drive(1.,0.,true)
	await hold(146)
	stop()
	cam.yaw+=PI
	cam.align(cam.yaw,-.115)
	await hold(24)
	slate("lookback")
	await hold(49)
	g.handle_key(KEY_R)
	await hold(39)
	slate("escape")
	g.toggle()
	g.actor_index(2)
	place(Vector3(-3.5625,-2.84,63.5625),.058,1,-.132)
	await hold(16)
	slate("slope")
	drive(1.)
	await hold(159)
	stop()
	slate("square")
	school.set_light(3)
	place(Vector3(-69.8125,0.,-47.0625),1.329,3,-.38,10.9)
	await hold(18)
	slate("flight")
	drive(.61,0.,false,1.)
	await hold(43)
	drive(.563,0.,false,.0)
	await hold(19)
	slate("hover")
	drive(.72,0.,false,-1.)
	for i in 125:
		cam.pitch=lerpf(-.38,-.137,smoothstep(0.,114.,i))
		await hold(1)
		if i==61:slate("descend")
		if i==100:drive(.0,0.,false,-1.)
	stop()
	await hold(20)
	slate("land")
	await hold(12)


func button(id:MouseButton,down:bool):
	var e=InputEventMouseButton.new()
	e.button_index=id
	e.pressed=down
	e.position=get_viewport().get_visible_rect().size*.5
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code:Key):
	key(code,true)
	key(code,false)

func controls():
	g.dispatch("mode1")
	g.start_game()
	clear_hints()
	await hold(18)
	g.test_real_input=true
	button(MOUSE_BUTTON_RIGHT,true)
	await hold(6)
	var aimed=cam.focus_aim
	button(MOUSE_BUTTON_RIGHT,false)
	button(MOUSE_BUTTON_WHEEL_DOWN,true)
	button(MOUSE_BUTTON_WHEEL_DOWN,false)
	var via_wheel=shop.weapon
	tap(KEY_6)
	button(MOUSE_BUTTON_LEFT,true)
	await hold(39)
	var strikes=shop.shots
	tap(KEY_R)
	await hold(24)
	var stayed=shop.shots==0 and is_restored()
	button(MOUSE_BUTTON_LEFT,false)
	await hold(1)
	verify("hold_and_restore",aimed and not cam.focus_aim and strikes>2 and stayed and via_wheel==1,{aimed=aimed,wheel=via_wheel,burst=strikes,clean=stayed})
	tap(KEY_R)
	tap(KEY_5)
	button(MOUSE_BUTTON_LEFT,true);button(MOUSE_BUTTON_LEFT,false)
	await hold(1)
	var quick=shop.shots
	await hold(49)
	verify("fresh_click",quick==1 and shop.atlas.broken>0,{shots=quick,loss=shop.atlas.broken})
	tap(KEY_TAB)
	await hold(8)
	button(MOUSE_BUTTON_LEFT,true)
	await hold(11)
	button(MOUSE_BUTTON_LEFT,false)
	verify("roam_cannot_fire",is_restored() and not shop.enabled and shop.shots==0)
	g.warp(0)
	await hold(9)
	tap(KEY_2)
	key(KEY_W,true)
	await hold(48)
	tap(KEY_TAB)
	tap(KEY_R)
	var pos0=hero.position
	await hold(44)
	var dist=hero.position.distance_to(pos0)
	key(KEY_W,false)
	await hold(3)
	key(KEY_W,true)
	await hold(45)
	key(KEY_W,false)
	var forward=hero.position.distance_to(pos0)
	verify("drive_after_reset",hero.mode==1 and dist<.61 and forward>1.6,{idle_delta=dist,travel=forward})
	tap(KEY_1)
	tap(KEY_C)
	await hold(3)
	var picker=g.show=="actors"
	tap(KEY_ENTER)
	g.actor_index(0)
	g.warp(17)
	g.coach=0.
	var keys=[]
	var ok=true
	for i in 20:
		await hold(4)
		if hero.avatar.index!=i or not is_instance_valid(hero.avatar.body) or not is_instance_valid(hero.avatar.model):ok=false
		keys.append(hero.avatar.key)
		kit(i%3)
		clear_hints()
		await take("switch_%02d"%i,2)
		tap(KEY_Q)
	verify("actors",picker and ok and hero.avatar.index==0 and shop.guns.size()==3,{keys=keys,after=hero.avatar.index})
	tap(KEY_7)
	tap(KEY_Y)
	var start_clock=shop.active_time
	button(MOUSE_BUTTON_LEFT,true);button(MOUSE_BUTTON_LEFT,false)
	await hold(24)
	var delta=shop.active_time-start_clock
	var tiny=g.slow_motion and absf(Engine.time_scale-.35)<.01
	await take("slow_motion",1)
	tap(KEY_Y)
	verify("time_scale",tiny and not g.slow_motion and is_equal_approx(Engine.time_scale,1.) and delta<.16 and delta>.12,{length=delta})
	tap(KEY_Y)
	await hold(2)
	tap(KEY_ESCAPE)
	await hold(6)
	var idle=g.show=="pause"
	tap(KEY_ESCAPE)
	await hold(68)
	verify("projectile_pause",idle and not g.slow_motion and is_equal_approx(Engine.time_scale,1.) and g.show=="" and shop.weapon==2 and shop.projectiles_hit>0,{hits=shop.projectiles_hit,paused=idle})
	g.test_real_input=false
	g.handle_key(KEY_R)
	await hold(5)

func plant_missing(id:int):
	if not school.fallen_trees.has(id):return false
	for col in school.plant_shapes[id]:
		if not col.disabled:return false
	var index=school.trunk_poses[id]
	var bundle=school.plant_batches[index[0]]
	return bundle[0][index[1]].origin.y< -900. and bundle[2].get_instance_transform(index[1]).origin.y< -900.

func plant_intact(id:int):
	if school.fallen_trees.has(id):return false
	for col in school.plant_shapes[id]:
		if col.disabled:return false
	var index=school.trunk_poses[id]
	var bundle=school.plant_batches[index[0]]
	var p=school.tree_trunks[id]
	return bundle[0][index[1]].origin.is_equal_approx(p) and bundle[2].get_instance_transform(index[1]).origin.is_equal_approx(p)

func aim_world(at:Vector3):
	# The normal third-person camera is over the right shoulder. Center the
	# crosshair on the requested point using the same yaw/pitch inputs.
	for i in 7:
		var d=(at-cam.position).normalized()
		cam.yaw=Hero.yaw_to(d)
		cam.pitch=asin(d.y)
		cam.step(1./60.,true)
	cam.delay=15.

# Stable world anchor for the clustered-tree drive and blast baseline in 3.1.
# Indices change as new street rows are inserted in each species batch.
func sample_tree_id():
	var anchor=Vector3(-193.85417,.63836,57.63161)
	for i in school.tree_trunks.size():
		if school.tree_trunks[i].distance_squared_to(anchor)<.001 and school.plant_info[i].tree:return i
	push_error("Missing reference tree for the vegetation test")
	return -1
func trees_test():
	g.dispatch("mode1");g.start_game()
	await hold(18)
	var id=sample_tree_id()
	if id<0:
		verify("standing_hit",false)
		return
	var tree:Vector3=school.tree_trunks[id]
	var dir=Vector3(.834,0.,-.551).normalized()
	var p=tree+dir*8.31
	var a=Hero.yaw_to(-dir)
	var aim=tree+Vector3.UP*1.43
	var direct=school.cast(aim+dir*1.87,aim-dir*1.87,2|2048)
	var canopy=school.cast(tree+Vector3.UP*26.83,tree+Vector3.UP*6.,2048)
	verify("standing_hit",school.plant_id(direct)==id and school.plant_id(canopy)==id and plant_intact(id),{id=id,point=pos(tree),plants=school.tree_trunks.size(),canopy=school.plant_id(canopy)})
	# A soft nudge is an ordinary collision. An exact threshold test also
	# checks reverse, a stationary cutting edge, and activity while braking.
	for sample in [[1,29.99,false,"below"],[1,30.,true,"equal"],[1,-29.99,false,"rev_below"],[1,-30.,true,"rev_equal"],[2,.0,true,"blade_idle"]]:
		stop();g.handle_key(KEY_R);await hold(15)
		var dist=3.27 if sample[0]==2 else 2.484
		place(tree+dir*dist,a+(PI if sample[1]<0. else 0.),sample[0])
		await hold(4)
		hero.speed=sample[1]/3.6
		shop.sweep_vehicle(hero,1./60.,-1. if sample[1]<0. else 1.)
		var down=plant_missing(id)
		hero.speed=.0
		verify("threshold_"+sample[3],down==sample[2],{kmh=sample[1],felled=down,actual=shop.green.last_tree_kmh})
	for v in [1,2]:
		stop();g.handle_key(KEY_R);await hold(17)
		place(tree+dir*(3.525 if v==2 else 3.082),a,v)
		cam.align(a+1.18,-.185);cam.delay=16.
		await hold(8)
		drive(1.)
		await hold(22);await take("nudge"+str(v)+"_1")
		await hold(18);await take("nudge"+str(v)+"_2")
		stop()
		verify("start_from_rest_"+str(v),plant_missing(id) if v==2 else plant_intact(id) and hero.position.distance_to(tree)>2.13,{speed=shop.green.last_tree_kmh,missing=plant_missing(id),p=pos(hero.position)})
	for sample in [[1,1.,"sport"],[2,1.,"loader"],[1,-1.,"reverse"]]:
		stop();g.handle_key(KEY_R);await hold(17)
		var v=sample[0];var sign1=sample[1];var name1=sample[2]
		place(p,a+(PI if sign1<0. else 0.),v,-.178)
		cam.align(a+1.089,-.197);cam.delay=30.
		await hold(8);await take(name1+"_1")
		drive(sign1)
		var contact=-1;var active=false;var nearest=INF;var end=0.;var blocked=false
		var before=hero.position
		var tap=0.;var tilted=0.
		for t in 194:
			await hold(1)
			if shop.green.tree_count and plant_missing(id) and contact<0:
				contact=t;tap=hero.speed
				await take(name1+"_2")
			nearest=minf(nearest,(hero.position-tree).length())
			end=(tree-hero.position).dot(dir)
			if hero.assistance>0.:blocked=true
			if contact>=0:
				if t==contact+29:await take(name1+"_3")
				if t==contact+59:await take(name1+"_4")
				for f in shop.fragments:
					if f[0].get_meta("plant",-1)==id:
						active=true
						tilted=maxf(tilted,rad_to_deg(acos(clampf(f[0].basis.y.y,-1.,1.))))
				if end>5.56:break
		stop()
		hero.speed=.0
		for q in 233:
			await hold(1)
			for f in shop.fragments:
				if f[0].get_meta("plant",-1)==id:tilted=maxf(tilted,rad_to_deg(acos(clampf(f[0].basis.y.y,-1.,1.))))
			if q==120:await take(name1+"_5")
		await take(name1+"_6")
		var behind=school.cast(aim+dir*1.87,aim-dir*1.87,2|2048)
		var src=shop.green.fallen_by_source[v-1]
		var count=shop.green.tree_count
		var land=shop.green.landings
		var passed=(v==2 or shop.green.last_tree_kmh>=30.) and not blocked and end>1.58 and nearest<1. and active and src>0 and tilted>55. and plant_missing(id) and not behind and shop.green.stumps.has(id)
		verify(name1+"_passes",passed,{contact=contact,from=pos(before),to=pos(hero.position),cleared=end,near=nearest,on_hit=tap,contact_kmh=shop.green.last_tree_kmh,trunks=count,land=land,sources=shop.green.fallen_by_source.duplicate(),tilt=tilted,alive=active,stuck=blocked,free=not behind,bush=shop.green.bushes})
		g.handle_key(KEY_R);await hold(6)
		var back=school.cast(aim+dir*1.87,aim-dir*1.87,2|2048)
		verify(name1+"_restored",is_restored() and plant_intact(id) and shop.green.stumps.is_empty() and shop.green.drift.is_empty() and school.plant_id(back)==id,{id=school.plant_id(back)})
	for v in [0,1,2]:
		stop();g.handle_key(KEY_R);await hold(16)
		place(p+dir*1.96,a,0,-.023)
		kit(v)
		await hold(13)
		aim_world(aim)
		g.coach=0.;g.ui.alert_time=0.
		await hold(7);await take("blast"+str(v)+"_1")
		var muzzle=school.cast(cam.position,cam.position-cam.global_basis.z*30.,1|2|4|1024|2048)
		g.pulse();await hold()
		for t in 104:
			if shop.projectiles_hit:break
			await hold(1)
		await take("blast"+str(v)+"_2",4)
		await hold(32);await take("blast"+str(v)+"_3")
		await settle(165);await hold(64)
		await take("blast"+str(v)+"_4")
		var trees=shop.green.tree_count
		verify("fire_"+str(v),plant_missing(id) and shop.green.fallen_by_source[2]>0 and shop.projectiles_hit>0 and (v==1 or trees>=2),{trees=trees,brush=shop.green.bushes,shots=shop.shots,at=pos(shop.last_point),distance=(shop.last_point-aim).length(),ray=school.plant_id(muzzle),pieces=shop.atlas.broken,land=shop.green.landings})
		shop.green.blast(tree+Vector3.UP*.25,dir,1.22,Vector3.UP,id)
		verify("second_hit_"+str(v),not shop.green.stumps.has(id))
	g.handle_key(KEY_R);await hold(16)
	var tested=0;var bad=0;var hit_names={}
	for batch in school.plant_batches.size():
		var j=0
		for i in school.trunk_poses.size():
			if school.trunk_poses[i][0]==batch:
				j=i;break
		var name1=school.plant_info[j].name
		hit_names[name1]=shop.green.fell(j,dir,2,1.1)
		if not plant_missing(j):bad+=1
		tested+=1
	await hold(8)
	g.handle_key(KEY_R);await hold(16)
	for i in school.plant_info.size():
		if not plant_intact(i):bad+=1
	var base_rows=school.json("grove")+school.json("specimen")
	var predicted=0
	for row in base_rows:predicted+=row.poses.size()
	var expected_types=base_rows.size()+3 # The city generator adds three verge batches.
	verify("types",tested==expected_types and expected_types==62 and not bad and is_restored(),{types=tested,failed=bad,plants=school.plant_info.size()})
	# Worst-case clean reset without rendering thousands of individual temporary bodies.
	for i in school.tree_trunks.size():school.release_tree(i)
	await hold(3)
	var count_all=school.fallen_trees.size()
	for i in school.tree_trunks.size():
		if not plant_missing(i):bad+=1
	g.handle_key(KEY_R)
	await hold(9)
	for i in school.tree_trunks.size():
		if not plant_intact(i):bad+=1
	verify("all_plants_reset",predicted==6645+school.json("fieldchecks").central.size() and count_all==predicted+school.city.street_trees and bad==0 and is_restored(),{total=count_all,errors=bad})
	g.handle_key(KEY_TAB);await hold(19)
	place(p,a,1)
	await hold(5);drive(1.);await hold(82);stop()
	verify("roam_keeps_green",plant_intact(id) and is_restored() and not shop.enabled and (hero.position-tree).length()>1.77)

func objects_test():
	g.dispatch("mode1");g.start_game()
	await hold(14)
	var atlas=shop.atlas
	var failed=[]
	var removed=0;var touched=0;var real=0
	var samples={}
	for group in atlas.groups:
		stop()
		g.handle_key(KEY_R)
		await hold(3)
		var j=group.first+int(group.count*.47)
		var p=atlas.box_centers[j]
		var action=shop.impact(p,Vector3.FORWARD,null,.71,1,Vector3.UP)
		await hold(2)
		await settle(148)
		if not atlas.removed[j] or not action or atlas.damaged.size()<1:failed.append(group.id)
		removed+=atlas.broken
		touched+=atlas.damaged.size();real+=shop.real_shards
		if not samples.has(group.kind):samples[group.kind]=0
		samples[group.kind]+=1
		if group.kind=="lamp" and school.dark_sites.is_empty():failed.append("lamp")
		if atlas.dirty.size() or atlas.pending.size():failed.append(group.id+"_pending")
		if atlas.damaged.size() and group.kind in ["vehicle","paving","roads","fixture"]:
			for tile in atlas.damaged:
				var ob=school.blocks[tile]
				if ob.hit and not ob.collider.disabled and ob.collider.shape==ob.shape:failed.append(tile)
	g.handle_key(KEY_R);await hold(14)
	verify("all_groups",failed.is_empty() and is_restored() and school.dark_sites.is_empty() and atlas.file_errors==0,{groups=atlas.groups.size(),counts=samples,pieces=removed,loose=real,tiles=touched,failed=failed})
	await target_examples()
func group_for(id:String):
	for index in shop.atlas.groups.size():
		if shop.atlas.groups[index].id==id:return index
	return -1

func belongs(hit,row):
	if not hit or not hit.collider.has_meta("panel"):return false
	var nr=int(hit.collider.get_meta("panel"))
	return nr>=row.first_tile and nr<row.first_tile+row.tiles

func mark_object(id,mode=0):
	var index=group_for(id)
	var row=shop.atlas.groups[index]
	var al=shop.atlas
	var vehicle=mode in [1,2]
	# Find a clear approach with the actual walk/vehicle camera at normal shoulder offset.
	for n in 104:
		var k=row.first+posmod(roundi(row.count*.44)+n*317,int(row.count))
		var focus=al.box_centers[k]
		for angle in 8:
			var yaw=(float(angle)/8.)*TAU-.608
			var fwd=Hero.forward(yaw)
			var ro=focus-fwd*(6.79 if vehicle else 6.4)
			var path=school.cast(ro+Vector3.UP*3.,ro-Vector3.UP*18.,32)
			if not path:continue
			var clearance=focus.y-path.position.y
			if clearance<-.15 or clearance>(1.98 if vehicle else 4.5):continue
			if vehicle and clearance<.28:continue
			if vehicle:
				var face=school.cast(path.position+Vector3.UP*.83,focus+fwd*.49,4|1|2|1024)
				if not belongs(face,row):continue
			else:
				var aim=school.cast(path.position+Vector3.UP*1.36,focus+fwd*.68+Vector3.DOWN*.187,1|2|4|2048|1024)
				if not belongs(aim,row):continue
				focus=aim.position
			place(path.position,yaw,mode,-.19)
			if hero.intersects_building() or absf(hero.position.y-path.position.y)>.42:continue
			cam.step(1./60.,true)
			if not vehicle:
				aim_world(focus)
				var check=school.cast(cam.position,cam.position-cam.global_basis.z*26.,1|2|4|1024|2048)
				if not belongs(check,row):continue
				if cam.sight_distance<2.1 or not hero.rig.visible:continue
			else:
				cam.align(yaw+.336,-.246);cam.delay=43.
			g.coach=0.;g.ui.alert_time=0.
			return [focus,pos(hero.position),yaw]
	return []

func target_examples():
	for rid in ["307","308","317","306","277","287","297","300","001","047","225","076"]:
		stop();g.handle_key(KEY_R);kit(0)
		school.set_light(3 if rid=="307" else 0)
		await hold(16)
		var mark=mark_object("OBJ_"+rid)
		if mark.is_empty():
			verify("aim_"+rid,false,{"line":"none"})
			continue
		await hold(8)
		aim_world(mark[0])
		await take("object_"+rid+"_1")
		var id=group_for("OBJ_"+rid)
		g.pulse()
		await hold(16)
		await take("object_"+rid+"_2")
		await settle(195);await hold(84)
		await take("object_"+rid+"_3")
		var check=shop.atlas.changed_groups.has(id)
		var dark=school.dark_sites.size()
		var lamps=true
		if rid=="307":
			lamps=dark>0
			for lamp in school.lamps:
				if lamp.visible and school.is_dark(lamp.position):lamps=false
		verify("aim_"+rid,check and lamps and shop.projectiles_hit==1,{hit=pos(shop.last_point),target=pos(mark[0]),mark=mark[1],yaw=mark[2],parts=shop.atlas.broken,loose=shop.real_shards,dark=dark,plants=school.fallen_trees.size(),name=shop.atlas.last_label})
	for rid in ["307","308","317","306","277"]:
		for mode in [1,2]:
			stop();g.handle_key(KEY_R);school.set_light(0)
			await hold(17)
			var tag=rid+"_"+str(mode)
			var mark=mark_object("OBJ_"+rid,mode)
			if mark.is_empty():
				verify("push_"+tag,false,{"line":"none"})
				continue
			await hold(8);await take("push_"+tag+"_1")
			var id=group_for("OBJ_"+rid)
			drive(1.)
			var doing=-1
			for j in 136:
				await hold(1)
				if shop.atlas.changed_groups.has(id) and doing<0:
					doing=j
					await take("push_"+tag+"_2")
				if doing>=0 and j>doing+38:break
			stop();await take("push_"+tag+"_3")
			verify("push_"+tag,doing>=0,{contact=doing,lost=shop.atlas.broken_by_type.duplicate(),goal=pos(mark[0]),start=mark[1],heading=mark[2],end=pos(hero.position),assisted=hero.assistance})
	g.handle_key(KEY_R);await hold(5)
	verify("objects_reset",is_restored() and school.dark_sites.is_empty())

func spray_test():
	stop();g.handle_key(KEY_R)
	kit(0);school.set_light(0)
	await hold(19)
	var mid=Vector3(-114.,1.,5.)
	var wet={}
	for i in 38:
		var test=mid+Hero.forward(i*.748)*(i*.386)
		var ray=school.cast(test+Vector3.UP*13.,test-Vector3.UP*15.,1|4096)
		if ray and (int(ray.collider.collision_layer)&4096):
			wet=ray
			break
	if not wet:
		verify("pool_projectile",false,{"probe":"not_found"})
		return
	var aim=wet.position
	# Approach from open air, above the promenade rail.
	place(aim+Vector3(-7.85,.0,4.698),Hero.yaw_to(Vector3(7.85,0.,-4.698)),3,-.72,9.518)
	cam.step(1./60.,true);aim_world(aim)
	await hold(10);aim_world(aim)
	await take("water_1")
	g.pulse()
	await hold(18);await take("water_2")
	await hold(45);await take("water_3")
	await hold(39);await take("water_4")
	verify("pool_projectile",shop.effects.spray_count==1 and not school.water.waves.is_empty(),{source=pos(hero.position),yaw=cam.yaw,pitch=cam.pitch,aim=pos(aim),hit=pos(shop.last_point),splashes=shop.effects.spray_count,mode=hero.mode})
	g.handle_key(KEY_R);await hold(11)
	verify("pool_restore",is_restored() and shop.effects.spray_count==0)

func film_greenery():
	var tree=school.tree_trunks[sample_tree_id()]
	var dir=Vector3(.834,0.,-.551).normalized()
	var angle=Hero.yaw_to(-dir)
	for row in [["touch",1,3.13,.84],["charge",1,10.4,.88],["blade",2,4.367,1.14]]:
		stop()
		g.handle_key(KEY_R)
		place(tree+dir*row[2],angle,row[1])
		cam.align(angle+row[3],-.216);cam.delay=30.;cam.zoom=1.331
		await hold(18)
		clear_hints()
		slate(row[0])
		await hold(12);drive(1.,.0,row[0]=="charge")
		var start=hero.position
		for n in 135:
			if row[0]=="touch" and n>36:break
			if shop.green.tree_count>0:
				slate(row[0]+"_fall")
				break
			await hold(1)
		if row[0]=="touch":
			stop()
			await hold(56)
		else:
			await hold(17)
			stop()
			g.move_data={x=0.,z=0.,view=cam.yaw,jump=false,fast=false,brake=true,rise=0.}
			for i in 125:
				cam.pitch=lerpf(-.216,.035,smoothstep(0.,62.,i))
				cam.yaw=angle+row[3]+.338*smoothstep(0.,116.,i)
				cam.delay=16.;await hold(1)
			stop()
			g.handle_key(KEY_R)
			await hold(20)
	school.set_light(1)
	place(tree+dir*10.81,angle,0)
	kit(0);cam.align(angle,-.14)
	await hold(20);aim_world(tree+Vector3.UP*2.327)
	clear_hints();slate("wood")
	await hold(19);g.pulse()
	await hold(149)
	slate("wood_after");g.handle_key(KEY_R);await hold(35)
	for id in ["308","307"]:
		school.set_light(3 if id=="307" else 0)
		g.handle_key(KEY_R);await hold(15)
		var mark=mark_object("OBJ_"+id)
		if mark.is_empty():continue
		await hold(5);aim_world(mark[0]);clear_hints()
		slate("asset_"+id);await hold(26)
		g.pulse();await hold(142);slate("asset_"+id+"_fall")
		g.handle_key(KEY_R);await hold(28)
	school.set_light(0)
	await film_water()

func film_water():
	var lake=school.water
	stop();g.handle_key(KEY_R)
	g.show="waterphotos";g.photo=true
	var sites1=[
		["pool",0,[-121.42,2.154,6.32],[-118.516,2.52,7.42],[-110.3,1.58,-2.02],179],
		["fountain",0,[198.482,-4.97,-138.371],[202.719,-5.316,-139.81],[205.29,-5.06,-149.3],142],
		["stream",0,[321.647,-6.22,-102.],[322.276,-7.557,-108.],[319.,-10.16,-134.],117],
		["pools_inside",0,[-49.,2.31,70.],[-51.,2.183,71.8],[-68.,.698,78.63],108],
		["pool_dusk",1,[-120.91,2.68,6.89],[-119.,3.415,8.3],[-110.35,1.68,-2.061],142],
		["pool_night",3,[-120.,3.24,7.2],[-119.4,2.73,6.85],[-110.39,1.45,-2.18],128]]
	for row in sites1:
		cam.fov=53.
		school.set_light(row[1])
		var source=school.v(row[2]);var end=school.v(row[3]);var target=school.v(row[4])
		hero.set_spawn(source+Vector3.UP*45.,.0,0)
		school.recenter(source)
		for frame in range(-4,row[5]):
			var t=smoothstep(-23.,float(row[5]+29),frame)
			cam.position=source.lerp(end,t)
			cam.look_at(target)
			lake.tick(1./60.,hero,shop)
			lake.draw(cam)
			if frame==0:slate(row[0])
			await hold(1)
	school.set_light(0)
	g.show=""
	g.photo=false
	var cross=Vector3(.569,0.,.8222).normalized()
	var along=Vector3(.8222,0.,-.569).normalized()
	var center=Vector3(-108.09,.932,-2.085)
	var aim=center-along*10.72-cross*3.75
	for mode in [0,1]:
		g.handle_key(KEY_R);await hold(2)
		place(aim,Hero.yaw_to(cross),mode)
		cam.align(Hero.yaw_to(cross)+.401,-.297)
		cam.delay=26.
		clear_hints()
		await hold(15)
		slate("wake_"+str(mode))
		drive(1.,.0,true)
		await hold(104)
		stop();await hold(35)
		slate("wake_end_"+str(mode))
	g.handle_key(KEY_R)
	kit(0);aim=Vector3(-113.77,.932,6.527)
	place(aim+Vector3(-7.85,.0,4.698),Hero.yaw_to(Vector3(7.85,0.,-4.698)),3,-.72,9.518)
	await hold(9);aim_world(aim);clear_hints()
	slate("water_shot")
	await hold(24);g.pulse()
	await hold(78)
	slate("rings")
	await hold(81)
	g.handle_key(KEY_R)
	await hold(26)
	slate("repaired")

func water_views():
	g.dispatch("mode1");g.start_game()
	await hold(16)
	var lake=school.water
	g.photo=true
	cam.set_process(false)
	g.show="waterphotos"
	cam.fov=55.
	var i=0
	for row in [
		[[-124.2,3.12,6.1],[-107.,1.27,-2.21],0],
		[[-121.92,2.137,8.886],[-111.,1.42,-.25],1],
		[[-120.4,2.116,9.26],[-110.,1.6,-1.66],3],
		[[-121.1,13.717,10.5],[-110.,.98,-2.32],0],
		[[-49.,2.65,70.],[-71.,.34,80.2],0],
		[[35.74,-.87,118.],[35.52,-1.381,109.41],0],
		[[197.28,-4.72,-134.81],[204.,-6.7,-148.],0],
		[[322.,-6.91,-100.],[319.,-10.1,-130.],0]]:
		var eye=school.v(row[0]);var target=school.v(row[1])
		school.set_light(row[2])
		cam.position=eye;cam.look_at(target)
		school.recenter(eye)
		for p in 5:
			lake.draw(cam);await hold(1)
		await take("a"+str(i))
		if i==0 or i==1:
			lake.water_mat.set_shader_parameter("live",false)
			await take("plain"+str(i))
			lake.draw(cam)
			await hold(5)
			var mirror=lake.mirror.get_texture().get_image()
			if mirror:mirror.save_jpg(qa.directory+"/mirror"+str(i)+".jpg",.96)
		print("LAKE ",i," zone ",lake.selected," reflections ",lake.reflections," at ",eye)
		i+=1
	school.set_light(0)
	cam.position=Vector3(-118.031,.419,4.28);cam.look_at(Vector3(-110.,.935,-1.))
	school.recenter(cam.position);lake.draw(cam)
	await take("submerged",6)
	var live=lake.underwater and lake.lens.visible
	cam.position=Vector3(-118.031,2.85,4.28);cam.look_at(Vector3(-110.,.935,-1.))
	lake.draw(cam)
	verify("underwater",live and not lake.underwater and not lake.lens.visible)
	g.photo=false;g.show=""
	verify("profiles",lake.split.size()>4 and lake.reflections>14,{water_tiles=lake.split.size(),shots=lake.reflections})
	await spray_test()

func wading():
	g.dispatch("mode1");g.start_game()
	await hold(16)
	var lake=school.water
	var cross=Vector3(.569,0.,.8222).normalized()
	var along=Vector3(.8222,0.,-.569).normalized()
	var center=Vector3(-108.09,.932,-2.085)
	var aim=center-along*10.72-cross*3.75
	var base=school.cast(aim+Vector3.UP*2.41,aim-Vector3.UP*6.,1)
	print("BASE ",base.position if base else "dry")
	var start=base.position if base else aim
	var yaw=Hero.yaw_to(cross)
	for mode in [0,1,2]:
		stop()
		g.handle_key(KEY_R);await hold(18)
		place(start,yaw,mode)
		cam.align(yaw+.418,-.312)
		cam.delay=27.
		g.ui.alert_time=0.;g.coach=0.
		await hold(13);await take("wade_"+str(mode)+"_1")
		drive(1.,.0,true)
		var deep=.0
		var vmax=.0
		var before=hero.position
		for j in 122:
			await hold(1)
			deep=maxf(deep,hero.immersion);vmax=maxf(vmax,absf(hero.speed))
			if j==37:await take("wade_"+str(mode)+"_2")
			if j==65:await take("wade_"+str(mode)+"_3")
			if j==109:await take("wade_"+str(mode)+"_4")
		stop()
		verify("wet_"+str(mode),lake.touch_total>0 and lake.ring_total>3 and lake.spray_total>2 and deep>.22 and vmax>1. and hero.position.distance_to(before)>1.22,{mov=hero.position.distance_to(before),v=vmax,immersion=deep,from=pos(before),to=pos(hero.position),touch=lake.touch_total,waves=lake.ring_total,jets=lake.spray_total})
	stop();g.handle_key(KEY_R);await hold(15)
	place(center-cross*7.87-along*8.,yaw,0)
	var target=center-along*11.
	aim_world(target)
	await hold(4)
	var model=BoxMesh.new()
	var rb=shop.new_body(target+Vector3.UP*4.06,Vector3(.641,.614,.533),Basis.IDENTITY,model,shop.material("a8745e"),6.114,Vector3.DOWN*2.387,Vector3.FORWARD*3.,8.,false)
	var flag=0;var speed=.0;var peak=.0
	for k in 146:
		await hold(1)
		if rb.has_meta("wet_once") and not flag:
			flag=k;speed=rb.linear_velocity.length()
			await take("rock_impact")
		if flag and k==flag+19:await take("rock_drop")
		peak=maxf(peak,rb.linear_velocity.length())
	verify("falling_chips",flag>0 and lake.landing_total>0 and lake.ring_total>0 and absf(rb.linear_velocity.y)<speed*.55,{t=flag,speed=speed,peak=peak,after=rb.linear_velocity.length(),jet=lake.spray_total,events=lake.landing_total})
	g.handle_key(KEY_R);await hold(16)
	var neargear=Vector3(197.28,-4.72,-134.81)
	place(neargear,Hero.yaw_to(lake.center_gear-neargear),0)
	g.show="waterphotos";g.photo=true
	cam.position=Vector3(200.94,-5.361,-139.63);cam.look_at(lake.center_gear+Vector3.UP*.966)
	school.recenter(cam.position)
	for j in 5:
		lake.draw(cam);await hold(1)
	await take("pump_on")
	g.photo=false;g.show=""
	var target2=lake.center_gear+Vector3.UP*.274
	var n=shop.impact(target2,Vector3.FORWARD,null,1.19,0,Vector3.UP)
	await settle(310);await hold(28)
	var off=not lake.arcs.visible and not lake.jets_on
	g.show="waterphotos";g.photo=true
	cam.position=Vector3(200.94,-5.361,-139.63);cam.look_at(target2)
	for j in 4:
		lake.draw(cam);await hold(1)
	await take("pump_off")
	g.photo=false;g.show=""
	g.handle_key(KEY_R);await hold(7)
	verify("pump_reset",off and n>0 and lake.arcs.visible and lake.jets_on and is_restored(),{removed=n,off=off,on=lake.arcs.visible,waves=lake.waves.size(),marks=shop.marks.stamps,plants=school.fallen_trees.size(),live=shop.fragments.size(),effects=shop.effects.get_child_count(),speed=hero.velocity.length()})
	g.handle_key(KEY_TAB);await hold(17)
	place(start,yaw,0)
	drive(1.)
	await hold(65)
	verify("roam_splashes",not shop.enabled and not lake.waves.is_empty() and lake.touch_total>0 and shop.counter==0)
	stop()

func shore_performance():
	g.dispatch("mode1");g.start_game();await hold(14)
	var lake=school.water
	var a=Vector3(-123.414,3.423,6.936)
	var b=Vector3(-107.,1.47,-3.16)
	g.show="photoqa";g.photo=true
	cam.fov=56.13
	school.set_light(0);school.recenter(a)
	var metrics=[]
	for tier in [0,1,2]:
		school.settings(tier)
		cam.position=a;cam.look_at(b)
		for k in 41:
			lake.draw(cam)
			await get_tree().process_frame
		var samples=[];var base=Time.get_ticks_usec()
		var track=base;var prev=base;var frames=0;var last=lake.reflections
		while (track-base)<3500000:
			var t=(track-base)*.000001
			cam.position=a+Vector3(2.63,1.23,-.74)*(.5-.5*cos(1.78*t))
			cam.look_at(b)
			lake.clock_time+=.017
			lake.water_mat.set_shader_parameter("elapsed",lake.clock_time)
			lake.draw(cam)
			await get_tree().process_frame
			track=Time.get_ticks_usec()
			if t>.29:samples.append((track-prev)*.001)
			prev=track;frames+=1
		await take("shore"+str(tier))
		var stats1=stats(samples);stats1["reflected"]=lake.reflections-last
		stats1["tier"]=tier
		verify("water_tier"+str(tier),stats1.fps>20. and stats1.reflected>10,stats1)
		metrics.append(stats1)
	print("WATER_SPEED ",metrics)
	g.show="";g.photo=false

func orbit_test():
	g.dispatch("mode1");g.start_game();await hold(10)
	var root=school.tree_trunks[sample_tree_id()]
	var dir=Vector3(.834,0.,-.551).normalized()
	var heading=Hero.yaw_to(-dir)
	place(root+dir*10.4,heading,1)
	cam.align(heading+.88,-.216);cam.delay=30.;cam.zoom=1.331
	await hold(22)
	var blocked=[]
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=SphereShape3D.new()
	q.shape.radius=.17
	q.collision_mask=1|2|4|1024
	var shots={}
	for n in range(0,60):
		if n==10:drive(1.,.0,true)
		await hold(1)
		var focus=hero.position+Vector3.UP*1.09
		var eye=cam.position
		var contact=school.cast(eye,focus,1|2|4|1024)
		var back=school.cast(focus,eye,1|2|4|1024)
		var aim=school.cast(eye,eye-cam.global_basis.z*10.5,1|2|4|1024)
		q.transform=Transform3D(Basis(),eye)
		var nearby=school.get_world_3d().direct_space_state.intersect_shape(q,3)
		if (contact and eye.distance_to(contact.position)>.04) or nearby.size():blocked.append(n)
		if n in [0,16]:
			for delta in [Vector3.ZERO,Vector3.UP*.19,Vector3.DOWN*.19,cam.global_basis.x*.22,-cam.global_basis.x*.22]:
				var ray=school.cast(eye+delta-cam.aim*1.5,focus+delta,1|2|4|1024)
				if ray:print("OVERLAP ",pos(delta)," ",ray.collider.name," object ",pos(ray.position)," dist ",eye.distance_to(ray.position))
			print("INSIDE ",nearby.map(func(v):return v.collider.name)," ",pos(cam.head)," ",pos(cam.aim))
		if n in [0,16,24,32,38,47,56]:
			var info={point=pos(hero.position),eye=pos(eye),arm=cam.arm,first=str(contact.collider.name) if contact else "",back=str(back.collider.name) if back else "",distance=eye.distance_to(contact.position) if contact else -1.,center=str(aim.collider.name) if aim else ""}
			print("PROBE ",n," ",JSON.stringify(info))
			shots[n]=info
			await take("orbit_%02d"%n)
	stop()
	verify("tree_camera",blocked.is_empty(),{obstructions=blocked,shots=shots})

	# Complete circles in all movement modes at the same corner with a spring arm.
	for mode in [1,2,0,3]:
		place(root+dir*9.73,heading,mode,-.173,1.12 if mode==3 else 0.)
		cam.delay=20.
		cam.zoom=1.38
		await hold(12)
		var clips=[]
		var blindness=[]
		var shorten=0.
		var length_before=cam.arm
		var peak=0.
		for i in 168:
			cam.yaw=heading+.677+TAU*i/168.
			cam.pitch=-.183+.111*sin(i*.088)
			cam.delay=7.
			await hold(1)
			q.transform=Transform3D(Basis(),cam.position)
			var bodies=school.get_world_3d().direct_space_state.intersect_shape(q,2)
			if bodies.size():clips.append([i,str(bodies[0].collider.name)])
			var view_ray=school.cast(cam.position,cam.position+cam.aim*.185,1|2|4|1024)
			if view_ray:blindness.append([i,str(view_ray.collider.name)])
			var step=cam.arm-length_before
			if step>peak:peak=step
			if step<shorten:shorten=step
			length_before=cam.arm
			if i in [6,53,119]:await take("sweep_%d_%03d"%[mode,i])
		verify("sweep_"+str(mode),clips.is_empty() and blindness.is_empty(),{frames=168,clips=clips,blind=blindness,outward=peak,inward=shorten})
