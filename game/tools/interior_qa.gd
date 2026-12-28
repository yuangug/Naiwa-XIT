extends "res://tools/actions.gd"
var survey
func run(core,plan):
	qa=core;g=core.g;school=g.campus;hero=g.player;cam=g.cam;shop=g.arena;data=qa.test_status
	survey=school.json("fieldchecks")
	if plan=="innertrail":
		await trail_cycle()
		return
	if plan=="innerstreet":
		await street_cycle()
		return
	if plan=="innerdistrict":
		await district()
		return
	if plan=="innerquick":
		await food_shortcut()
		return
	if plan=="innerui":
		await menu()
		return
	g.dispatch("mode0");g.start_game()
	await hold(9)
	if plan in ["innerlib","innerlibnight","innerlibdusk","innerlibcloud","innerliblow","innerlibhigh"] and OS.has_feature("editor"):
		survey.spots=JSON.parse_string(FileAccess.get_file_as_string("res://../checks/L/angles.json"))
		await views(plan)
	elif plan=="innercards" and OS.has_feature("editor"):
		survey.spots=survey.spots.filter(func(q):return q.key in ["ss_row","a_two","ab_bridge","yd_front","hd_green","l_entry","l_avenue","l_bay","l_north_bend","l_rear_lane","l_music_cafe","l_engine_pond","l_wen_bridge"])
		await views(plan)
	elif plan in ["innerview","innernight","innerwide"]:
		await views(plan)
	elif plan in ["innerside","innersidedown"]:
		var selected=[]
		for r in survey.paths+survey.walkthrough:
			if r.place in ["FOOD_A","FOOD_B","CONN_FOOD"]:selected.append(r)
		survey.paths=selected
		await footpaths(plan=="innersidedown")
	elif plan in ["innerline","innerlinedown"]:
		survey.paths=survey.walkthrough.filter(func(r):return r.key.begins_with("l_"))
		await footpaths(plan=="innerlinedown")
	elif plan in ["inneraxis","inneraxisdown"]:
		survey.paths=(survey.paths+survey.extra+survey.walkthrough).filter(func(r):return r.key.begins_with("l_"))
		await footpaths(plan=="inneraxisdown")
	elif plan=="innershot":
		survey.spots=survey.spots.filter(func(q):return q.place in ["FOOD_A","FOOD_B","CONN_FOOD"])
		await views(plan)
	elif plan=="innercourtview":
		survey.spots=survey.spots.filter(func(q):return q.key.begins_with("l_ring"))
		verify("court_views",survey.spots.size()==5,survey.spots.size())
		await views(plan)
	elif plan in ["innerparks","innerparksback"]:
		survey.paths=survey.paths.filter(func(r):return r.key in ["exam_stone","rear_cross","rear_return_east","rear_return_west","rings_row","rings_walk","rings_inner","rings_curb","bend_descent","reading_court","music_steps","harbour_steps","harbour_return","zhengxin_link","pool_deck","wenjin_banks","wenjin_east","wenjin_pavilion","wenjin_west","tiangong_road"])
		verify("park_routes",survey.paths.size()==20,survey.paths.size())
		await footpaths(plan=="innerparksback")
	elif plan=="innerwalk" or plan=="innerback":
		await footpaths(plan=="innerback")
	elif plan=="innerlong" or plan=="innerrev":
		survey.paths=survey.extra
		await footpaths(plan=="innerrev")
	elif plan in ["innerjourney","innerreturn"]:
		survey.paths=survey.walkthrough
		await footpaths(plan=="innerreturn")
	elif plan in ["innertrip","innerhome"]:
		survey.paths=campus_walks()
		await footpaths(plan=="innerhome")
	elif plan=="innerfinish":await material_test()
	elif plan=="innerverge":await library_drive()
	elif plan=="innertraffic":await median_drive()
	elif plan=="innerlanes":await realign_lanes()
	elif plan=="innerturn":await turn_into_track()
	elif plan in ["innerverges","innervergesback"]:
		survey.paths=survey.paths.filter(func(r):return r.key.begins_with("r08_") or r.key.begins_with("r10_"))
		await footpaths(plan=="innervergesback")
	elif plan in ["innerseams","innerseamsback"]:
		survey.paths=survey.paths.filter(func(r):return r.key in ["terrace_north","a_north_1","yd_new_east","yd_street","passage_shops","shiyu_side"])
		await footpaths(plan=="innerseamsback")
	elif plan=="innergate":await passage()
	elif plan=="innercanopy":await check_canopy()
	elif plan=="innerlabel":await check_youda()
	elif plan=="innerreset":await indoor_reset()
	elif plan=="innerbelt":await moving_walks()
	elif plan=="innerentry":
		await landings()
	elif plan=="innerprofile":
		await profile()
func views(plan):
	g.present("pause");g.ui.visible=false;hero.rig.visible=false
	if plan in ["innerlibhigh","innercards"]:school.settings(2)
	if plan=="innerliblow":school.settings(0)
	school.set_light(3 if plan in ["innernight","innerlibnight"] else 2 if plan=="innerlibcloud" else 1 if plan=="innerlibdusk" else 0)
	for q in survey.spots:
		if plan=="innernight" and q.key not in ["ss_door","ss_row","ss_gate","ss_seat","hd_green","yd_lobby","yd_front","a_two","ab_bridge","b_one","b_west","hd_light","ab_side","k_cross","k_front","k_glass","k_aeast","k_high","k_he","k_eastdoor"]:continue
		var p=school.v(q.eye);var dest=school.v(q.at)
		cam.position=p;cam.look_at(dest,Vector3.UP)
		cam.fov=q.fov if plan!="innerwide" else 80.
		school.recenter(p);g.tour.illuminate(p,true)
		if plan.begins_with("innerlib") or plan=="innercards":
			await hold(10)
			school.water.draw(cam)
			await hold(3)
			school.water.draw(cam)
		await take(q.key,8 if plan!="innerwide" else 5)
		if plan in ["innerview","innercards"] and OS.has_feature("editor") and q.key in ["ss_row","a_two","ab_bridge","yd_front","hd_green","l_entry","l_avenue","l_bay","l_north_bend","l_rear_lane","l_music_cafe","l_engine_pond","l_wen_bridge"]:
			var card=g.get_viewport().get_texture().get_image()
			card.resize(640,360,Image.INTERPOLATE_LANCZOS)
			card.save_jpg(qa.directory+"/card_"+q.key+".jpg",.961)
	g.ui.visible=true
func menu():
	await take("01_home",6)
	g.handle_key(KEY_I)
	await hold(3)
	verify("open_tour",g.show=="tour" and g.tour.stops.size()==38+g.tour.STREET.size()+g.tour.TRAIL.size())
	var mapped={}
	for group in g.tour.GROUPS:
		for key in group[3]:
			if key in g.tour.stops:mapped[key]=int(mapped.get(key,0))+1
	verify("every_stop_once",mapped.size()==g.tour.stops.size() and mapped.values().all(func(v):return v==1),mapped.size())
	await take("02_menu",5)
	g.handle_key(KEY_RIGHT);g.handle_key(KEY_DOWN)
	await hold(2)
	verify("pick_floor",g.tour.key_at()=="a_two",g.tour.key_at())
	g.handle_key(KEY_ENTER)
	await hold(12)
	verify("enter",g.show=="" and g.tour.active=="a_two" and hero.mode==0)
	g.ui.alert_time=0.
	await take("03_follow",7)
	verify("indoor_radar",g.tour.plans.last_id=="FOOD_A" and g.tour.plans.last_level==1)
	g.handle_key(KEY_K);await hold(3)
	verify("radar_hide",not g.tour.plans.enabled)
	g.handle_key(KEY_K);await hold(4)
	verify("radar_show",g.tour.plans.enabled and g.tour.plans.last_level==1)
	g.ui.alert_time=0.
	g.handle_key(KEY_H);await hold(8)
	verify("eyes",cam.on_foot_eyes and not hero.rig.visible)
	g.ui.alert_time=0.
	await take("04_eyes")
	g.handle_key(KEY_H);await hold(12)
	verify("back_follow",not cam.on_foot_eyes and hero.rig.visible)
	g.handle_key(KEY_M);await take("05_map",4)
	g.handle_key(KEY_I);await take("06_select",4)
	g.dispatch("visit_yd_lobby");await hold(18);g.ui.alert_time=0.
	await take("07_youda")
	verify("dorm_plan",g.tour.plans.last_id=="DORM_RONG" and g.tour.plans.last_level==0)
	verify("name",g.route.near_name.contains("友达"),g.route.near_name)
	g.handle_key(KEY_HOME);await hold(5)
	verify("active",g.tour.active=="yd_lobby" and hero.mode==0)
	g.handle_key(KEY_I);g.dispatch("visit_hd_green");await hold(9)
	g.ui.alert_time=0.;await take("08_lecture",6)
	g.handle_key(KEY_H);g.handle_key(KEY_P);await take("09_first",8)
	g.handle_key(KEY_P);g.handle_key(KEY_I)
	g.dispatch("visit_ss_walk");await hold(12)
	g.ui.alert_time=0.;await take("10_street",7)
	g.handle_key(KEY_I);g.dispatch("visit_ab_bridge");await hold(8)
	g.ui.alert_time=0.;await take("11_bridge",5)
	g.handle_key(KEY_I);g.dispatch("visit_yd_room");await hold(8)
	g.ui.alert_time=0.;await take("12_room",7)
	verify("sample_plan",g.tour.plans.last_id=="DORM_RONG" and g.tour.plans.last_level==1)
	g.handle_key(KEY_I);g.dispatch("visit_ss_gate");await hold(9)
	g.ui.alert_time=0.;await take("13_eastgate")
	verify("street_arch",g.route.near_name.contains("学生街"),g.route.near_name)
	g.handle_key(KEY_I);g.dispatch("visit_k_cross");await hold(14)
	verify("street_look",g.tour.active=="k_cross" and hero.is_on_floor())
	g.ui.alert_time=0.;await take("14_approach",6)
	g.handle_key(KEY_I);g.dispatch("visit_b_west");await hold(14)
	verify("porch_look",g.tour.active=="b_west" and hero.is_on_floor())
	g.ui.alert_time=0.;await take("15_porch",6)
	g.handle_key(KEY_I);await take("16_menu",5)
	g.handle_key(KEY_DOWN);await hold(2)
	verify("shop_key",g.tour.key_at()=="k_front")
	g.handle_key(KEY_ENTER);await hold(12)
	verify("shop_look",g.tour.active=="k_front" and hero.is_on_floor())
	g.ui.alert_time=0.;await take("17_takeaway",6)
func food_shortcut():
	var key=InputEventKey.new()
	key.physical_keycode=KEY_F4;key.pressed=true
	g.test_real_input=true
	key.alt_pressed=true;g._unhandled_input(key)
	verify("allow_windows_close",g.show=="home")
	key.alt_pressed=false
	g._unhandled_input(key)
	g.test_real_input=false
	await hold(14)
	for k in ["k_aeast","k_cross"]:
		if k=="k_cross":
			g.handle_key(KEY_F4);await hold(16)
		var q=g.tour.stops[k]
		var face=(school.v(q.at)-school.v(q.eye)).normalized()
		var dot=face.dot(-cam.global_basis.z)
		var delta=school.v(q.eye)+g.tour.side_step(k)-cam.position
		var ok=g.show=="" and g.tour.active==k and hero.mode==0 and hero.is_on_floor() and cam.on_foot_eyes and dot>.992 and Vector2(delta.x,delta.z).length()<.29
		verify("quick_"+k,ok,{"direction":dot,"offset":pos(delta),"ground":hero.is_on_floor()})
		await take("approach_"+k,4)
		g.ui.alert_time=0.
		await take("facade_"+k,6)
		var prior=hero.position
		drive(1.);await hold(24);stop();await hold(10)
		verify("walk_"+k,hero.is_on_floor() and prior.distance_to(hero.position)>.8,prior.distance_to(hero.position))
	g.handle_key(KEY_H);await hold(10)
	verify("quick_follow",not cam.on_foot_eyes and hero.rig.visible)
	g.handle_key(KEY_ESCAPE);g.handle_key(KEY_F4);await hold(12)
	verify("quick_pause",g.tour.active=="k_aeast" and g.show=="" and cam.on_foot_eyes)
	g.dispatch("home");g.dispatch("mode1");g.dispatch("foodside");await hold(14)
	verify("quick_mode",g.arena.enabled and cam.sandbox and g.tour.active=="k_aeast" and g.show=="" and hero.is_on_floor())
	g.handle_key(KEY_F4);await hold(14)
	verify("quick_mode_b",g.arena.enabled and cam.sandbox and g.tour.active=="k_cross" and hero.is_on_floor())
	g.dispatch("mode0")
func landings():
	for k in g.tour.stops:
		var q=g.tour.stops[k]
		g.handle_key(KEY_I)
		g.dispatch("visit_"+k)
		await hold(16)
		var here=hero.position
		var delta=school.v(q.eye)-here
		var ok=g.show=="" and g.tour.active==k and hero.mode==0 and hero.is_on_floor() and delta.y>1.133 and delta.y<2.61
		var names={"l_verge":"师德路","l_entry":"图书馆广场","l_foyer":"主图书馆","l_koi":"镜池","l_landing":"2F","l_reading":"2F","l_lab":"怀德南阶","l_hall":"怀德大厦","l_labroom":"2F","l_monument":"至未园","l_link":"连廊","k_front":"B 餐厅","k_astair":"A 餐厅东梯厅","k_cross":"学生街东口","b_west":"丰膳堂","k_aeast":"A 餐厅"}
		if names.has(k):verify("place_"+k,g.route.near_name.contains(names[k]),g.route.near_name)
		verify("land_"+k,ok,{"diff":pos(delta),"where":g.route.near_name,"ground":hero.is_on_floor(),"player":pos(here),"arm":cam.arm})
		g.ui.alert_time=0.
		await take("at_"+k,2)
func profile():
	for k in ["hd_green","b_one","ss_market","yd_room","a_buffet","hd_light","k_front","k_aeast","b_west","k_cross","l_verge","l_entry","l_koi","l_monument","l_lightwell","l_labroom","l_link"]:
		g.dispatch("visit_"+k);await hold(15)
		var frames=[]
		for i in 60:
			cam.yaw+=PI/30.
			await get_tree().process_frame
			frames.append(Time.get_ticks_usec())
		var fps=59000000./maxf(1.,frames[-1]-frames[0])
		verify("profile_"+k,fps>15.,[snappedf(fps,.1),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
func footpaths(back=false):
	for r in survey.paths:
		var sequence=r.points.duplicate(true)
		if back:sequence.reverse()
		stop()
		var first=school.v(sequence[0])
		var ray=school.cast(first+Vector3.UP*.46,first-Vector3.UP*.56,1)
		var start=ray.position if ray else first
		hero.set_spawn(start+Vector3.UP*.049,0.,0)
		await hold(7)
		var ok=true;var traveled=0.;var finish=0;var speed=0.;var incident=""
		for i in range(1,sequence.size()):
			var goal=school.v(sequence[i])
			var initial=hero.position.distance_to(goal)
			var ticks=0
			while ticks<initial*29.+74.:
				var d=goal-hero.position;d.y=0.
				if d.length()<.108:break
				var yaw=atan2(d.x,-d.z)
				cam.yaw=yaw
				drive(clampf(d.length()*2.4,.228,1.))
				await hold(1)
				ticks+=1
			stop()
			await hold(6)
			var delta=hero.position-goal
			if Vector2(delta.x,delta.z).length()>.346 or absf(delta.y)>.403:
				ok=false
				incident="segment %d offset %s player %s"%( [i,str(pos(delta)),str(pos(hero.position))] )
				await take("stuck_"+r.key)
				break
			traveled+=initial;finish=i
		verify(r.key,ok,{"segments":finish,"metres":snappedf(traveled,.01),"issue":incident})
	stop()
# Campuses are connected in a single world. Use the same steering as a walking player,
# only cast for the Y at surveyed outdoor junctions. Never warp mid-route.
func street_point(p):
	var at=Vector3(p[0],12.,p[1])
	var hit=school.cast(at,at+Vector3.DOWN*30.,64)
	if not hit:hit=school.cast(at,at+Vector3.DOWN*30.,32)
	if not hit:hit=school.cast(at,at+Vector3.DOWN*30.,1)
	return [p[0],hit.position.y if hit else -300.,p[1]]
func campus_walks():
	var streets=school.world_info.roads
	var bases={}
	for data_set in [survey.paths,survey.walkthrough]:
		for record in data_set:bases[record.key]=record.points
	var lane=[]
	for j in [4,3,2]:lane.append(street_point(streets.R03.pts[j]))
	lane.append(street_point(streets.R06.pts[3]))
	var via_north=lane+[street_point(streets.R04.pts[1])]+bases.yd_path_n
	var via_south=lane.duplicate()
	for j in [5,4,3]:via_south.append(street_point(streets.R08.pts[j]))
	var door=bases.dorm_from_road.slice(0,6)
	return [
		{"key":"east_to_room","points":via_south+bases.dorm_from_road},
		{"key":"east_to_sixth_south","points":via_south+door+bases.hall_to_sixth1},
		{"key":"east_to_sixth_north","points":via_north+[door[-1]]+bases.hall_to_sixth0},
		{"key":"street_to_dining","points":[lane[2],lane[1],lane[0]]+bases.b_from_junction}]
func check_youda():
	var label=school.world_info.labels.DORM_RONG
	var base=group_for("OBJ_054")
	var dorm=group_for("DORM_RONG")
	verify("plot_labels",label.n=="友达书院" and base>=0 and dorm>=0 and shop.atlas.groups[base].title=="友达书院基座" and shop.atlas.groups[dorm].title==label.n)
	var center=Vector3(label.xy[0],label.z,-label.xy[1])
	for j in 4:
		var point=center+[Vector3(39.,41.586,13.),Vector3(13.,61.36,8.),Vector3(0.,51.3,.0),Vector3(33.,40.1,34.)][j]
		var angle=Hero.yaw_to((center-point+Vector3(.3,0.,.0)).normalized())
		if j==2:angle=-.88
		hero.set_spawn(point,angle,3)
		cam.align(angle,[-.522,-.88,-1.19,-.43][j])
		g.ui.alert_time=0.;g.coach=0.
		await hold(33)
		await take("youda_%d"%j,5)
		# The last point is southeast, 11.7 m from the gym and 29.2 m from the dorm.
		var expected="体育中心" if j==3 else "友达书院"
		verify("aerial_dorm_%d"%j,g.route.near_name==expected and hero.mode==3,{"near":g.route.near_name,"at":pos(hero.position),"height":hero.air_height})
func check_canopy():
	g.handle_key(KEY_TAB)
	await hold(10)
	var ids=[]
	var palms=0
	var bad=[]
	for spec in survey.plantings:
		var position0=school.v(spec.pose)
		var found=-1
		for n in school.tree_trunks.size():
			if school.tree_trunks[n].distance_squared_to(position0)<.0001 and school.plant_info[n].name==spec.name:
				found=n;break
		if found<0 or found in ids or not school.plant_info[found].tree or not plant_intact(found):
			bad.append(spec.name)
			continue
		ids.append(found)
		if spec.name.contains("palm"):palms+=1
	verify("avenue_plantings",shop.enabled and ids.size()==40 and palms==22 and bad.is_empty(),{trees=ids.size(),palms=palms,failed=bad.duplicate()})
	for i in ids.size():
		if not shop.green.fell(ids[i],Vector3.RIGHT,1,1.05):bad.append(i)
		if i%5==4:await hold(3)
	await hold(6)
	for n in ids:
		if not plant_missing(n):bad.append(n)
	verify("avenue_felled",ids.size()==40 and bad.is_empty(),{failed=bad.duplicate()})
	g.handle_key(KEY_R)
	await hold(15)
	for n in ids:
		if not plant_intact(n):bad.append(n)
	verify("avenue_reset",ids.size()==40 and is_restored() and bad.is_empty(),{failed=bad})
func passage():
	var road=school.world_info.roads.R03.pts
	for mode in [1,2]:
		for s in [1,-1]:
			var last=road.size()-1
			var a=road[last] if s==1 else road[last-1]
			var b=road[last-1] if s==1 else road[last]
			var start=Vector3(a[0],0.,a[1])
			var fwd=(Vector3(b[0],0.,b[1])-start).normalized()
			var vec=start+fwd*(.77 if s==1 else 28.82)
			var hit=school.cast(vec+Vector3.UP*2.999,vec-Vector3.UP*6.,1)
			var yaw=atan2(fwd.x,-fwd.z)
			if not hit:
				verify("gate_ground",false)
				continue
			hero.set_spawn(hit.position+Vector3.UP*.061,yaw,mode)
			cam.align(yaw,-.131)
			await hold(8)
			var dist=0.
			var prev=hero.position
			var height_step=0.
			var captured=false
			drive(1.)
			for i in 420:
				await hold(1)
				dist=(hero.position-vec).dot(fwd)
				height_step=maxf(height_step,absf(hero.position.y-prev.y))
				prev=hero.position
				if dist>(10. if s==1 else 28.) and not captured:
					captured=true
					await take("gate_%d_%d"%[mode,s])
				if dist>33.4:break
			stop()
			verify("arch_drive_%d_%d"%[mode,s],dist>32. and height_step<.453,[dist,height_step])
func indoor_reset():
	g.handle_key(KEY_TAB)
	await hold(7)
	verify("enter_sandbox",shop.enabled)
	for k in ["yd_lobby","yd_room","hd_green","a_one","b_one","ss_market","ab_bridge","k_aeast","k_front","b_west","k_astair","l_foyer","l_koi","l_hall","l_labroom","l_link"]:
		g.dispatch("visit_"+k)
		await hold(10)
		var start=hero.position
		var at_target=school.v(g.tour.stops[k].at)
		var group=g.tour.stops[k].place
		var idx=-1
		var min_d=INF
		var atlas=shop.atlas
		for row in atlas.groups:
			if row.id!=group:continue
			for i in range(row.first,row.first+row.count):
				var block=atlas.box_centers[i]
				if block.distance_squared_to(start)<5.22:continue
				var d=block.distance_squared_to(at_target)
				if d<min_d:min_d=d;idx=i
		if idx<0:
			verify("found_"+k,false,group)
			continue
		var center=atlas.box_centers[idx]
		var changed=shop.impact(center,(center-start).normalized(),null,.72,1,Vector3.UP)
		await hold(3);await settle(170)
		verify("hit_"+k,changed and atlas.broken>0 and atlas.removed[idx] and not atlas.damaged.is_empty(),[group,atlas.broken,idx])
		var restored=atlas.inside_changed_building(hero.position)
		g.handle_key(KEY_R)
		await hold(22)
		var distance=hero.position.distance_to(start)
		var clean=atlas.damaged.is_empty() and not atlas.removed[idx] and atlas.broken==0
		verify("reset_"+k,clean and distance<2.65 and hero.mode==0 and hero.is_on_floor(),[restored,distance,clean,hero.is_on_floor()])
		g.handle_key(KEY_TAB);await hold(5)
		verify("daily_"+k,not shop.enabled and g.tour.active==k and hero.position.distance_to(start)<2.665)
		g.handle_key(KEY_TAB);await hold(5)
func moving_walks():
	var belt=g.tour.walkway
	stop()
	for level in 2:
		var r=belt.runs[level]
		for dir in [1,-1]:
			var key="belt_"+str(level+1)+("_up" if dir==1 else "_down")
			var x=belt.split-dir*belt.offset
			var y=(r.x-.16) if dir==1 else (r.y+.16)
			var target=(r.y+.72) if dir==1 else (r.x-.72)
			var face=belt.uphill*dir
			var yaw=atan2(face.x,-face.z)
			var start=belt.local_point(x,y,belt.surface(r,y))
			hero.set_spawn(start+Vector3.UP*.047,yaw,0);cam.align(yaw)
			await hold(12)
			var prior=hero.position
			var missed=0;var peak=0.;var steps=0
			for j in 1540:
				await hold(1)
				if not hero.is_on_floor():missed+=1
				if belt.riding==dir:steps+=1
				peak=maxf(peak,absf(hero.position.y-prior.y));prior=hero.position
				if j==328:
					var nm=g.route.near_name
					verify(key+"_label",nm.ends_with("上行" if dir==1 else "下行"),nm)
					g.present("pause");await hold(12)
					verify(key+"_freeze",prior.distance_to(hero.position)<.0001)
					g.present("")
				if steps>100 and belt.riding==0:break
			var end=belt.local_point(x,target,belt.surface(r,target))
			var d=hero.position.distance_to(end)
			var prev=hero.position;await hold(58)
			verify(key,d<.139 and steps>1195 and missed<2 and peak<.127 and prev.distance_to(hero.position)<.008,{"steps":steps,"air":missed,"error":d,"peak":peak,"at":pos(hero.position),"target":pos(end)})
	var r1=belt.runs[0]
	var mid=lerpf(r1.x,r1.y,.5)
	var pos1=belt.local_point(belt.split-belt.offset,mid,belt.surface(r1,mid))
	var dir1=-belt.uphill
	var aim=atan2(dir1.x,-dir1.z)
	hero.set_spawn(pos1+Vector3.UP*.05,aim,0);cam.align(aim)
	await hold(10)
	drive(1.);await hold(53);stop()
	verify("counter_walk",(hero.position-pos1).dot(dir1)>1.93 and hero.is_on_floor(),pos(hero.position))
	g.jumped=true;await hold(7)
	verify("free_jump",not hero.is_on_floor() and belt.riding==0)
	g.dispatch("visit_b_one");g.handle_key(KEY_TAB);await hold(8)
	var changed=shop.impact(pos1,Vector3.DOWN,null,1.27,1,Vector3.UP)
	await settle(170);await hold(10)
	var missing=school.cast(pos1+Vector3.UP*.16,pos1-Vector3.UP*.19,1).is_empty()
	hero.set_spawn(pos1+Vector3.UP*.045,aim,0);cam.align(aim)
	await hold(13)
	verify("removed_belt",changed and missing and belt.riding==0 and hero.position.y<pos1.y-.123,[changed,missing,hero.position.y-pos1.y,belt.riding])
	g.dispatch("visit_b_one");g.handle_key(KEY_R);await hold(22)
	hero.set_spawn(pos1+Vector3.UP*.045,aim,0);cam.align(aim)
	await hold(38)
	verify("restore_belt",shop.atlas.damaged.is_empty() and belt.riding==1 and (hero.position-pos1).dot(belt.uphill)>.231,[hero.is_on_floor(),belt.riding,pos(hero.position)])

func district():
	for k in ["l_verge","l_entry","l_monument","l_lab","l_link","l_koi","l_avenue","l_verge"]:
		g.handle_key(KEY_F9)
		await hold(18)
		var q=g.tour.stops[k]
		var dot=(school.v(q.at)-school.v(q.eye)).normalized().dot(-cam.global_basis.z)
		var d=school.v(q.eye)-cam.position
		var ok=g.show=="" and g.tour.active==k and hero.mode==0 and hero.is_on_floor() and cam.on_foot_eyes and dot>.957 and Vector2(d.x,d.z).length()<.49
		var id="next_"+k if not data.has("next_"+k) else "wrap_"+k
		verify(id,ok,{"facing":dot,"delta":pos(d),"mode":hero.mode,"on_floor":hero.is_on_floor()})
		await take(id,3)
	g.handle_key(KEY_I)
	await hold(4)
	for i in 2:
		if g.tour.column>=5:g.handle_key(KEY_TAB)
	await hold(3)
	verify("first_page",g.tour.column<5 and g.show=="tour")
	g.handle_key(KEY_TAB)
	await hold(4)
	verify("central_page",g.tour.column==5 and g.tour.row==0 and g.show=="tour")
	await take("page_library",4)
	var seen={}
	for col in 3:
		for i in g.tour.GROUPS[col+5][3].size():
			var k=g.tour.key_at()
			seen[k]=true
			g.handle_key(KEY_DOWN)
		g.handle_key(KEY_RIGHT)
	verify("district_items",seen.size()==16 and g.tour.column==8,seen)
	g.handle_key(KEY_TAB)
	g.handle_key(KEY_TAB)
	g.handle_key(KEY_UP)
	await hold(5)
	await take("pick_paving",4)
	verify("select_road",g.tour.key_at()=="l_verge")
	g.handle_key(KEY_ENTER)
	await hold(12)
	verify("land_road",g.tour.active=="l_verge" and hero.is_on_floor() and g.show=="")
	g.handle_key(KEY_I)
	g.handle_key(KEY_RIGHT)
	g.handle_key(KEY_RIGHT)
	await hold(4)
	await take("page_huaide",4)
	g.handle_key(KEY_ENTER)
	await hold(14)
	verify("land_lab",g.tour.active.begins_with("l_") and g.tour.stops[g.tour.active].place in ["HUAIDE","CONN_AXIS"] and hero.is_on_floor(),g.tour.active)

func library_drive():
	var origin=Vector3(-93.129,0.,73.4)
	var long_axis=Vector3(.822144041,0.,-.569279523)
	var across=Vector3(-.569279523,0.,-.822144041)
	for mode in [1,2]:
		for sign_dir in [1,-1]:
			for offset in [2.584,-2.271]:
				var x0=-47.1 if sign_dir==1 else 49.4
				var x1=49.4 if sign_dir==1 else -47.1
				var begin=origin+long_axis*x0+across*((-43.704 if sign_dir==1 else -42.622)+offset)
				var end=origin+long_axis*x1+across*((-42.622 if sign_dir==1 else -43.704)+offset)
				var forward=(end-begin).normalized()
				var yaw=atan2(forward.x,-forward.z)
				var floor_hit=school.cast(begin+Vector3.UP*2.5,begin-Vector3.UP*5.5,1)
				var tag="shide_%d_%d_%d"%[mode,sign_dir,int(signf(offset))]
				if not floor_hit:
					verify(tag,false,"missing road")
					continue
				hero.set_spawn(floor_hit.position+Vector3.UP*.075,yaw,mode)
				cam.align(yaw,-.161)
				await hold(12)
				var last=hero.position
				var rise=0.
				var lost=0
				var pos_along=0.
				var error=0.
				drive(1.)
				for tick in 1200:
					await hold(1)
					pos_along=(hero.position-begin).dot(forward)
					error=maxf(error,absf((hero.position-begin).dot(forward.cross(Vector3.UP))))
					rise=maxf(rise,absf(hero.position.y-last.y))
					if not hero.grounded:lost+=1
					last=hero.position
					if pos_along>=begin.distance_to(end)-.19:break
				stop()
				verify(tag,pos_along>95. and rise<.173 and error<1.1 and lost<16,{"metres":pos_along,"vertical_step":rise,"lateral":error,"air_ticks":lost})
				if pos_along<95. or error>1.1:await take("loss_"+tag,2)

func material_test():
	# Render the same playable point under each preset. A camera-only survey
	# will not exercise mode switches, tab focus and alternate quality levels.
	var expected=["fabric_color","fabric_bump","fabric_arm"]
	for uniform_name in expected:
		var layers=school.lm[0].get_shader_parameter(uniform_name)
		var ready=layers is Texture2DArray and layers.get_layers()==16 and layers.get_width()==1024 and layers.has_mipmaps()
		verify("stack_"+uniform_name,ready)
	var surfaces=school.lm[0]
	verify("contacts",surfaces.get_shader_parameter("room_shade") is Texture2D)
	var heightmap=surfaces.get_shader_parameter("ground_cover")
	verify("exterior_shadow",heightmap is Texture2D and heightmap.get_size().is_equal_approx(Vector2(7168.,3712.)) and school.lawn.tufts!=null)
	var actual=school.passers
	var complete=actual.library.size()==9 and actual.group.size()>=100 and actual.tracks.size()>=30
	var skins=0
	for avatar in actual.group:
		if avatar.skel.get_bone_count()==23 and avatar.model.mesh.get_surface_count()==7 and avatar.model.skin.get_bind_count()==23:skins+=1
	verify("daily_clothed",complete and skins==actual.group.size(),{"students":skins,"travel":actual.tracks.size(),"shapes":actual.library.size()})
	var fronds=school.plant_batches.filter(func(row):return row.size()>=5 and row[4]!=null)
	verify("leaf_mesh",fronds.size()>=12 and school.shoots!=null,fronds.size())
	var dome=school.skylight
	verify("skies",dome.size()==4 and dome.all(func(p):return p!=null and p.get_width()>=2048 and p.get_height()==p.get_width()/2))
	var bad=0
	var limits=[1.,-1.]
	for p in actual.tracks:
		var start_point=p.position
		for i in range(38):
			var t=i*.051+float(p.index)
			actual.seek(p,t)
			p.posture(t,p.cycle,p.strength)
			var value=p.ground_offset
			if not p.position.is_finite() or not is_finite(value) or absf(value)>.122 or p.foot_margin<-.006 or p.foot_margin>.041:bad+=1
			limits=[minf(limits[0],value),maxf(limits[1],value)]
		p.position=start_point
	verify("animated_contact",bad==0,{"invalid":bad,"range":limits,"sampled":actual.tracks.size()*38})
	verify("tour_pictures",g.tour.preview.size()==g.tour.GROUPS.size(),g.tour.preview.keys())
	g.handle_key(KEY_F9)
	await hold(19)
	var adapter=school.district_reflection
	for tier in [0,1,2]:
		school.settings(tier)
		await hold(24)
		verify("short_grass_"+str(tier),school.lawn.tufts.multimesh.visible_instance_count==[0,24336,47524][tier])
		var valid=(adapter.active>=0 and is_instance_valid(adapter.capture)) if tier>0 else adapter.active<0
		verify("surface_quality_"+str(tier),school.quality==tier and surfaces.get_shader_parameter("surface_quality")==tier and valid and school.env.ssr_enabled==(tier==2),{"zone":adapter.active,"ssr":school.env.ssr_enabled,"scale":g.get_viewport().scaling_3d_scale})
		await take("surface_"+str(tier),3)
	school.settings(1)
	var times=[]
	for k in ["l_verge","l_entry","l_avenue","l_lab","l_labroom","l_link","l_koi"]:
		g.dispatch("visit_"+k)
		if not cam.on_foot_eyes:g.handle_key(KEY_H)
		await hold(12)
		for period in 4:
			await hold(18)
			var active=adapter.active
			var good=school.sky_material.get_shader_parameter("skydome")==school.skylight[period] and school.time_id==period and school.lamp_group.visible==(period==3) and surfaces.get_shader_parameter("night")==float(int(period==3))
			if k!="l_avenue":good=good and active>=0
			verify(k+"_phase_"+str(period),good,{"eye":pos(cam.position),"zone":active,"ambient":school.env.ambient_light_energy,"sun":school.lights.light_energy})
			if period in [0,3] or k in ["l_entry","l_avenue","l_verge"]:
				g.ui.alert_time=0.
				await take(k+"_"+str(period),3)
			g.handle_key(KEY_T)
	g.handle_key(KEY_TAB);await hold(11)
	verify("open_reflection",not school.passers.visible and school.party and adapter.active==-1 and not is_instance_valid(adapter.capture))
	g.handle_key(KEY_TAB);await hold(16)
	verify("restored_reflection",school.passers.visible and not school.party and adapter.active>=0 and is_instance_valid(adapter.capture),adapter.ready_count)

func street_cycle():
	await take("new_home",5)
	for k in g.tour.STREET:
		g.handle_key(KEY_F10)
		await hold(18)
		var q=g.tour.stops[k]
		var face=(school.v(q.at)-school.v(q.eye)).normalized()
		var dot=face.dot(-cam.global_basis.z)
		var delta=school.v(q.eye)-cam.position
		var clear=school.cast(cam.position,cam.position+face*1.09,1|2|4).is_empty()
		var ok=g.show=="" and g.tour.active==k and hero.mode==0 and hero.is_on_floor() and cam.on_foot_eyes and dot>.986 and Vector2(delta.x,delta.z).length()<.32 and clear
		verify("f10_"+k,ok,{"direction":dot,"offset":pos(delta),"ground":hero.is_on_floor(),"clear":clear})
		var names={"hd_strip":"厚德","track_strip":"一号场","yd_arch":"友达","yd_east":"友达","a_rice":"猪脚饭","a_pit":"餐厅","tea_alley":"学生街","west_step":"时雨楼"}
		verify("location_"+k,g.route.near_name.contains(names[k]),g.route.near_name)
		await take("spot_"+k,3)
		g.ui.alert_time=0.
		var before=hero.position
		drive(1.);await hold(22);stop();await hold(10)
		verify("stride_"+k,hero.is_on_floor() and before.distance_to(hero.position)>.67,{"m":before.distance_to(hero.position)})
	g.handle_key(KEY_H);await hold(4)
	verify("f10_back",not cam.on_foot_eyes and hero.rig.visible)
	g.handle_key(KEY_F10);await hold(16)
	verify("f10_cycle",g.tour.active==g.tour.STREET[0] and cam.on_foot_eyes and hero.is_on_floor())

func trail_cycle():
	await take("new_home",5)
	for k in g.tour.TRAIL:
		g.handle_key(KEY_F12)
		await hold(18)
		var q=g.tour.stops[k]
		var face=(school.v(q.at)-school.v(q.eye)).normalized()
		var dot=face.dot(-cam.global_basis.z)
		var delta=school.v(q.eye)-cam.position
		var clear=school.cast(cam.position,cam.position+face*1.09,1|2|4).is_empty()
		var ok=g.show=="" and g.tour.active==k and hero.mode==0 and hero.is_on_floor() and cam.on_foot_eyes and dot>.986 and Vector2(delta.x,delta.z).length()<.32 and clear
		verify("f12_"+k,ok and absf(delta.y)<.33,{"direction":dot,"offset":pos(delta),"ground":hero.is_on_floor(),"clear":clear})
		var expected={"strip_bend":"一号场","track_bend":"一号场","track_foot":"一号场","lane_exam":"考试中心","gear_water":"齿轮水庭"}.get(k,q.label.split(" · ")[0])
		verify("location_"+k,g.route.near_name.contains(expected),g.route.near_name)
		await take("spot_"+k,3)
		g.ui.alert_time=0.
		var before=hero.position
		drive(1.);await hold(22);stop();await hold(10)
		verify("stride_"+k,hero.is_on_floor() and before.distance_to(hero.position)>.67,{"m":before.distance_to(hero.position)})
	g.handle_key(KEY_H);await hold(4)
	verify("f12_back",not cam.on_foot_eyes and hero.rig.visible)
	g.handle_key(KEY_F12);await hold(16)
	verify("f12_cycle",g.tour.active==g.tour.TRAIL[0] and cam.on_foot_eyes and hero.is_on_floor())

	g.handle_key(KEY_I)
	for j in 3:
		if g.tour.column<8:g.handle_key(KEY_TAB)
	await hold(5)
	verify("trail_page",g.tour.column==8 and g.show=="tour")
	await take("page_trail",4)
	var seen={}
	for col in 5:
		for i in g.tour.GROUPS[col+8][3].size():
			var k=g.tour.key_at()
			seen[k]=true
			g.handle_key(KEY_DOWN)
		g.handle_key(KEY_RIGHT)
	verify("trail_items",seen.size()==28 and g.tour.column==0,seen)

func road_xy(x:float,y:float)->Vector3:
	return Vector3(-93.129+.822144041*x-.569279523*y,0.,73.4-.569279523*x-.822144041*y)
func median_drive():
	# Run each lane in both directions, starting and finishing clear of the stone noses.
	var routes=[
		["houde",road_xy(-80.6744,86.),road_xy(-79.4622,128.),[-2.367,2.367]],
		["track",road_xy(-146.,79.5074),road_xy(-90.,78.614),[-2.327,2.327]],
		["stands",road_xy(-238.,80.975),road_xy(-153.,79.619),[-2.327,2.327]],
		["youda",road_xy(-249.73,81.2),road_xy(-249.42,113.),[0.]]
	]
	for mode in [1,2]:
		for row in routes:
			var fwd:Vector3=(row[2]-row[1]).normalized()
			for lane in row[3]:
				for way in [1,-1]:
					var a:Vector3=row[1] if way==1 else row[2]
					a+=fwd.cross(Vector3.UP)*lane
					var forward=fwd*way
					var length=row[1].distance_to(row[2])
					var yaw=atan2(forward.x,-forward.z)
					var tag="%s_%d_%d_%d"%[row[0],mode,way,int(signf(lane))]
					stop()
					var at=school.cast(a+Vector3.UP*4.9,a-Vector3.UP*10.,1)
					if at.is_empty():
						verify(tag,false,"no road")
						continue
					hero.set_spawn(at.position+Vector3.UP*.062,yaw,mode)
					cam.align(yaw,-.171)
					await hold(10)
					var last=hero.position
					var rise=0.
					var drift=0.
					var covered=0.
					var flight=0
					drive(1.)
					for tick in 1100:
						await hold(1)
						covered=(hero.position-a).dot(forward)
						drift=maxf(drift,absf((hero.position-a).dot(forward.cross(Vector3.UP))))
						rise=maxf(rise,absf(hero.position.y-last.y))
						last=hero.position
						if not hero.grounded:flight+=1
						if covered>=length-.15:break
					stop()
					var ok=covered>length-.26 and rise<.195 and drift<.69 and flight<14
					verify(tag,ok,{"m":covered,"drift":drift,"step":rise,"air":flight,"end":pos(hero.position)})
					if not ok:await take("loss_"+tag,2)

func realign_lanes():
	var n=0
	for mode in [1,2]:
		for bed in school.world_info.medians:
			n+=1
			var a=Vector2(bed.start[0],bed.start[1])
			var b=Vector2(bed.end[0],bed.end[1])
			var run=(b-a).normalized()
			var normal=Vector2(-run.y,run.x)
			# A reset from either side of the planting must choose the appropriate lane.
			for side in [-1,1]:
				var u=a.lerp(b,.58)+normal*float(side)*.68
				var yaw=atan2(run.x*side,-run.y*side)
				hero.set_spawn(Vector3(u.x,5.,u.y),yaw,mode)
				var found=hero.recover_road()
				await hold(11)
				var begin=hero.position
				var off=(Vector2(begin.x,begin.z)-a).dot(normal)
				drive(1.);await hold(99);stop()
				var d=hero.position.distance_to(begin)
				verify("recover_%d_%d"%[n,side],found and absf(off-bed.offset*side)<.17 and d>6.1,{"lane":off,"distance":d,"found":found})
		for item in [["hd_strip",32.],["track_strip",45.1]]:
			stop()
			g.tour.go(g,item[0])
			await hold(12)
			g.handle_key(KEY_2 if mode==1 else KEY_3)
			await hold(6)
			var p=hero.position
			var travel=0.
			var corridor=0.
			drive(1.)
			for t in 635:
				await hold(1)
				travel=p.distance_to(hero.position)
				var pos2=Vector2(hero.position.x,hero.position.z)
				var lane=hero.divided_street(pos2,4.3)
				if not lane.is_empty():corridor=maxf(corridor,absf(absf(lane.side)-lane.offset))
				if travel>=item[1]:break
			stop()
			verify("direct_%s_%d"%[item[0],mode],hero.mode==mode and travel>=item[1] and corridor<.205,{"travel":travel,"side_error":corridor})

func turn_into_track():
	var path=[road_xy(-215.59,66.49),road_xy(-212.71,71.48),road_xy(-211.28,73.94),road_xy(-210.19,75.63),road_xy(-208.88,77.12),road_xy(-207.19,77.98),road_xy(-205.01,78.104),road_xy(-201.64,78.064),road_xy(-194.52,77.944),road_xy(-187.36,77.84)]
	for mode in [1,2]:
		for reverse in [false,true]:
			var route=path.duplicate()
			if reverse:route.reverse()
			var begin=route[0]
			var heading=route[1]-begin
			var yaw=atan2(heading.x,-heading.z)
			var hit=school.cast(begin+Vector3.UP*4.1,begin-Vector3.UP*6.,1)
			stop()
			hero.set_spawn(hit.position+Vector3.UP*.044,yaw,mode)
			cam.align(yaw,-.136)
			await hold(11)
			var aim=1
			var step=0.
			var airborne=0
			var success=false
			for i in 822:
				var flat=hero.position;flat.y=0.
				var d=flat.distance_to(route[aim])
				if d<3.2 and aim+1<route.size():aim+=1
				var dest=route[aim]-flat
				var delta=angle_difference(hero.heading,atan2(dest.x,-dest.z))
				if aim==route.size()-1 and dest.length()<1.79:
					success=true
					break
				var last=hero.position
				drive(.48 if hero.speed<5.86 else .0,clampf(delta*(2.32 if mode==1 else 1.53),-1.,1.))
				await hold(1)
				if not hero.grounded:airborne+=1
				step=maxf(step,absf(hero.position.y-last.y))
			stop()
			var tag="turn_r09_%d_%d"%[mode,int(reverse)]
			verify(tag,success and step<.247 and airborne<16,{"leg":aim,"max_step":step,"air_ticks":airborne,"position":pos(hero.position)})
			if not success:await take(tag)
