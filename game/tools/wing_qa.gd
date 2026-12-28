extends "res://tools/actions.gd"
func run(parent,plan):
	qa=parent;g=qa.g;hero=g.player;shop=g.arena;cam=g.cam;school=g.campus;data=qa.test_status
	g.dispatch("quality2");g.dispatch("mode1" if plan!="allpads" else "mode0")
	g.start_game();await hold(11)
	if plan=="airfilm":await air_film()
	if plan=="hangar":await preview()
	if plan=="allpads":await allpads()
	if plan=="wing":
		await command_check()
		await envelope()
		await systems()
	if plan=="sortie":await campaign()
	if plan=="flightdeck":await navigation()
	if plan=="wingcam":await runway_looks()

func preview():
	g.handle_key(KEY_8);await hold(11)
	var wing=hero.wing
	verify("spawn",hero.mode==4 and wing.flaps.size()==4 and wing.bays.size()==2 and hero.air_height>25.,{where=pos(hero.position),height=hero.air_height})
	await take("01_behind",8)
	clear_hints();g.photo=true
	var index=0
	for row in [[-.1,-.813,.89],[1.11,-.487,.738],[2.52,-.189,.683],[3.141,-.163,.866],[2.399,.378,.861],[-.998,-.32,.87],[.531,-.841,1.221]]:
		cam.align(hero.heading+row[0],row[1]);cam.zoom=row[2];cam.delay=34.
		cam.step(.033,true)
		await take("02_side"+str(index),4)
		index+=1
	g.photo=false
	cam.align(hero.heading,-.361)
	g.handle_key(KEY_V);await take("03_wide",11)
	g.handle_key(KEY_V);await take("04_front",5)
	cam.focus_aim=true;await take("05_down",5)
	g.pulse()
	await take("06_capsule",23)
	await hold(46);await take("07_burst")
	await hold(70);await take("08_rest")
	while shop.sky.arrivals<shop.sky.COUNTS[0] and not shop.sky.airborne.is_empty():await hold(2)
	verify("air_shot",shop.sky.arrivals==shop.sky.COUNTS[0] and shop.sky.emitted==shop.sky.COUNTS[0],{emitted=shop.sky.emitted,hit=shop.sky.arrivals,removed=shop.atlas.broken})
	g.handle_key(KEY_R)
	cam.focus_aim=false
	g.handle_key(KEY_V)
	school.set_light(3)
	cam.align(hero.heading-.68,-.283);cam.delay=5.
	drive(1.,.39,true)
	await hold(43);await take("09_jet")
	await hold(30);await take("10_sprint")
	stop()
	await hold(63)
	g.handle_key(KEY_F1);await take("11_help")

func allpads():
	var fails=[]
	var misses=[]
	var summary=[]
	for index in g.route.spots.size():
		stop();g.warp(index)
		await hold(4)
		g.handle_key(KEY_8)
		await hold(12)
		var clear=not hero.intersects_building() and hero.mode==4 and hero.air_height>10. and hero.rig.visible
		if not clear:fails.append([index,pos(hero.position),hero.air_height,hero.mode,hero.rig.visible])
		var from=pos(hero.position)
		if index in [0,1,4,5,7,9,10,12,17,22,24,28]:await take("pad%02d"%index)
		g.handle_key(KEY_1)
		await hold(9)
		var safe=hero.mode==0 and not hero.intersects_building() and not school.cast(hero.position+Vector3.UP*.513,hero.position+Vector3.DOWN*2.83,1).is_empty()
		if not safe:misses.append([index,pos(hero.position)])
		summary.append({flight=from,walk=pos(hero.position)})
	verify("all_launch",fails.is_empty(),{count=summary.size(),blocked=fails})
	verify("all_return",misses.is_empty(),{count=summary.size(),spawn_errors=misses})
	data.airfields=summary

func select_open_water():
	var area=school.water.bounds[2]
	var best=Vector3.ZERO
	var max_space=-1.
	for i in 36:
		for j in 32:
			var at=area.position+Vector2(i+.5,j+.5)
			var above=Vector3(at.x,121.,at.y)
			var space=school.water.narrow(above,2)
			if space<=max_space:continue
			var hit=school.cast(above,above+Vector3.DOWN*137.,shop.sky.CAST)
			if hit and int(hit.collider.collision_layer)&4096:
				max_space=space;best=hit.position
	return best

func campaign():
	g.handle_key(KEY_8)
	await hold(16)
	verify("clear",hero.mode==4)

	var orb=shop.sky
	for row in [["water",0],["pier",0],["tree",2],["HOUDE",2],["FOOD_A",0],["SHIYU",1],["LIB",2]]:
		var target=row[0]
		g.handle_key(KEY_R)
		await hold(11)
		var point=Vector3.ZERO
		if target=="water":point=select_open_water()
		elif target=="pier":point=Vector3(-113.037,1.38,6.004)
		elif target=="tree":point=school.tree_trunks[sample_tree_id()]
		else:
			var label1=school.world_info.labels[target]
			point=Vector3(label1.xy[0],.0,-label1.xy[1])
			var idx=group_for(target)
			if idx>=0:
				var group=shop.atlas.groups[idx]
				for j in 120:
					var cell=group.first+posmod(roundi(group.count*.57)+j*173,int(group.count))
					var centre=shop.atlas.box_centers[cell]
					var hit=school.cast(centre+Vector3.UP*133.,centre+Vector3.DOWN*7.,shop.sky.CAST)
					if belongs(hit,group):
						point=centre
						break
		var start=hero.wing.deck(hero,Vector3(point.x,161.,point.z))
		hero.set_spawn(start+Vector3.UP*61.74,.951,4)
		cam.align(hero.heading,-.343)
		kit(row[1]);clear_hints()
		cam.focus_aim=true
		await hold(9);await take("a_"+target+"_0")
		# Set the QA fixture at a deterministic position, independent of render fps.
		hero.position=start+Vector3.UP*61.74-hero.velocity*(7./60.)
		g.pulse()
		var i=0
		var first_contact={}
		while i<251 and orb.arrivals<orb.COUNTS[row[1]]:
			await hold(1)
			i+=1
			if orb.arrivals>0 and first_contact.is_empty():first_contact={wet=orb.splashes>0,label=shop.atlas.last_label}
			if i==25:await take("a_"+target+"_1")
		await hold(8);await take("a_"+target+"_2")
		await settle(121);await hold(42)
		await take("a_"+target+"_3")
		var count=orb.COUNTS[row[1]]
		var confirms=orb.emitted==count and orb.arrivals==count and shop.projectiles_hit==count and orb.airborne.is_empty()
		var changed=shop.atlas.broken>0 and shop.atlas.changed_groups.has(group_for(target))
		if target=="water":changed=first_contact.get("wet",false) and orb.splashes>=1 and school.water.ring_total>0
		if target=="tree":changed=school.fallen_trees.has(sample_tree_id())
		if target=="pier":changed=not first_contact.get("wet",true) and shop.atlas.broken>0 and first_contact.get("label","").contains("浮桥")
		verify("strike_"+target,confirms and changed,{fired=orb.emitted,hits=orb.arrivals,point=pos(orb.last_land),test=target,changed=changed,arrival=i,sky=shop.atlas.last_label,trees=school.fallen_trees.size(),pieces=shop.atlas.broken,splashes=orb.splashes})
		g.handle_key(KEY_R);await hold(9)
		verify("reset_"+target,is_restored() and orb.halos.is_empty() and orb.remaining==0 and hero.mode==4 and not hero.intersects_building(),{airborne=orb.airborne.size(),mode=hero.mode})
		cam.focus_aim=false


func snapshot():
	var q=hero.wing
	return {p=pos(hero.position),velocity=pos(hero.velocity),speed=snappedf(hero.speed,.01),height=snappedf(hero.air_height,.01),throttle=snappedf(q.throttle,.001),ground=hero.grounded,aoa=snappedf(rad_to_deg(q.alpha),.01),tilt=snappedf(rad_to_deg(q.tilt),.01),roll=snappedf(rad_to_deg(q.bank),.01),yaw=snappedf(rad_to_deg(hero.heading),.01),gear=q.gear,flap=q.flap_level,stall=q.stalled,incident=q.crash_reason}

func runway_looks():
	var q=hero.wing
	g.handle_key(KEY_9);await hold(8)
	verify("runway_start",q.gear_nodes.size()==3 and hero.grounded and hero.speed<.1,snapshot())
	await take("01_09_depart")
	clear_hints()
	g.photo=true
	for row in [[.0,-.244,1.1],[.0,-.051,.684],[1.317,-.035,.528],[2.668,-.019,.72],[2.87,-.339,1.097],[.645,-.673,2.]]:
		cam.align(hero.heading+row[0],row[1]);cam.zoom=row[2];cam.delay=20.
		cam.step(.01,true);await take("02_gears"+str(row[0]),3)
	g.photo=false;school.set_light(3);g.handle_key(KEY_9)
	await take("03_lights",8)
	school.set_light(0)
	g.handle_key(KEY_0);await take("04_approach",6)
	g.handle_key(KEY_V);g.handle_key(KEY_V)
	await take("05_nose",5)
	hero.heading=-PI*.5;hero.position=Vector3(958.,23.,2720.)
	hero.wing.launch(hero);cam.align(hero.heading,-.176)
	clear_hints();await take("06_east",4)
	g.handle_key(KEY_0);school.set_light(3)
	await take("07_night",7)
	hero.position=Vector3(55.,387.,3045.);hero.heading=0.
	hero.wing.launch(hero);cam.align(hero.heading,-.81);cam.delay=5.
	g.photo=true;await take("08_field",5)
	school.set_light(0);await take("09_field",4)
	g.handle_key(KEY_9)
	hero.position=hero.wing.Field.CENTER+Vector3(-86.,.96,12.)
	hero.heading=PI
	cam.align(hero.heading,-.174)
	await hold(6);await take("10_taxiway")
	school.set_light(3);await take("11_taxi_night")
	g.photo=false
	await taxi_trials()

func mouse_pitch(value):
	var ev=InputEventMouseMotion.new()
	ev.relative=Vector2(0.,value)
	ev.screen_relative=ev.relative
	Input.parse_input_event(ev);Input.flush_buffered_events()

func navigation():
	g.test_real_input=true
	var q=hero.wing
	tap(KEY_9);await hold(12)
	var start=hero.position
	tap(KEY_G);key(KEY_E,true);key(KEY_DOWN,true)
	await hold(20);key(KEY_E,false);key(KEY_DOWN,false)
	await hold(45)
	verify("stationary",hero.grounded and q.gear_down and hero.position.distance_to(start)<.02 and absf(q.tilt)<.001 and absf(hero.heading-PI*.5)<.001,snapshot())
	key(KEY_W,true)
	await hold(175);key(KEY_W,false)
	verify("rolling",hero.grounded and hero.speed>5. and hero.speed<28. and q.spool>.85,snapshot())
	await take("runup")
	for i in 330:
		await hold(1)
		if hero.speed>=35.:break
	verify("rotate_window",q.rotation_ok and hero.grounded and q.throttle>.99,snapshot())
	await take("rotate")
	mouse_pitch(91.)
	await hold(44)
	verify("wheels_up",not hero.grounded and q.took_off and hero.velocity.y>.01 and q.gear>.99,snapshot())
	await take("liftoff")
	await hold(48)
	tap(KEY_G)
	tap(KEY_B);tap(KEY_B)
	await hold(111)
	verify("positive_climb",not hero.grounded and q.gear<.01 and q.flap_level==0 and hero.air_height>4. and hero.ascent>0.,snapshot())
	await take("climb")
	tap(KEY_0);await hold(5)
	var landings=q.touchdowns
	var approach=hero.position
	verify("enter_approach",not hero.grounded and q.gear>.99 and q.flap_level==2 and hero.ascent<0. and hero.air_height>20.,snapshot())
	await take("established")
	await hold(370)
	verify("final",hero.position.x>approach.x+160. and hero.position.y<approach.y-10. and hero.air_height>6. and q.crash_left==0.,snapshot())
	await take("short_final")
	for i in 600:
		if hero.grounded or q.crash_left>0.:break
		await hold(1)
	verify("touch",hero.grounded and q.touchdowns==landings+1 and q.last_sink> -4. and hero.position.x> -505. and hero.position.x<100.,snapshot())
	await take("touchdown")
	key(KEY_SPACE,true);key(KEY_S,true);await hold(384)
	key(KEY_S,false);key(KEY_SPACE,false)
	verify("rollout",hero.grounded and hero.speed<.03 and q.spool<.05 and hero.position.x<612.,snapshot())
	await take("stopped")
	tap(KEY_R);tap(KEY_TAB)
	await hold(20)
	verify("no_reset_jump",hero.grounded and hero.mode==4 and hero.speed<.1 and not shop.enabled,snapshot())
	tap(KEY_0);tap(KEY_G)
	var rescues=q.recoveries
	for i in 1120:
		if q.crash_left>0.:break
		await hold(1)
	verify("gear_missed",not hero.grounded and q.crash_left>0. and q.crash_reason=="起落架未锁定",snapshot())
	await take("gear_fault")
	await hold(94)
	verify("retry",q.recoveries==rescues+1 and q.launch_mode==2 and q.gear_down and not hero.grounded,snapshot())
	tap(KEY_9);tap(KEY_2);await hold(15)
	verify("drive_home",hero.mode==1 and not hero.intersects_building() and absf(hero.position.z)<530. and absf(hero.rotation.x)<.001,{p=pos(hero.position)})
	g.test_real_input=false

func command_check():
	g.test_real_input=true
	var q=hero.wing
	tap(KEY_8);await hold(3)
	var start=hero.position
	await hold(180)
	verify("cruise",hero.mode==4 and hero.speed>48. and hero.speed<60. and absf(hero.ascent)<.1 and hero.position.distance_to(start)>140. and not hero.grounded,snapshot())
	await take("cruise")
	key(KEY_W,true);await hold(37);key(KEY_W,false)
	var increment=q.throttle
	var v=hero.speed
	await hold(112)
	verify("hold_throttle",absf(q.throttle-increment)<.0002 and q.throttle>.46 and hero.speed>v+1.,snapshot())
	key(KEY_S,true);await hold(42);key(KEY_S,false);await hold(9)
	verify("reduce_throttle",q.throttle<increment-.22 and hero.speed>43.,snapshot())
	var initial=hero.position.y
	mouse_pitch(-58.);await hold(81)
	verify("push_to_descend",hero.ascent< -1.36 and hero.position.y<initial-1.,snapshot())
	mouse_pitch(96.);await hold(95)
	verify("pull_to_climb",hero.ascent>1. and q.stick>.02,snapshot())
	await take("pull")
	tap(KEY_8);await hold(23)
	var direction=hero.heading
	key(KEY_D,true);await hold(31);key(KEY_D,false);await hold(62)
	verify("right_bank",q.bank>.36 and angle_difference(direction,hero.heading)>.046,snapshot())
	await take("bank")
	key(KEY_A,true);await hold(57);key(KEY_A,false);await hold(56)
	verify("opposite_bank",q.bank<-.19,snapshot())
	tap(KEY_8);await hold(19);direction=hero.heading
	var actor=hero.avatar.index
	key(KEY_E,true);await hold(46);key(KEY_E,false)
	verify("rudder",q.rudder>.78 and angle_difference(direction,hero.heading)>.092 and hero.mode==4 and absf(q.bank)<.015,snapshot())
	key(KEY_Q,true);await hold(66);key(KEY_Q,false)
	verify("left_pedal",angle_difference(direction,hero.heading)<-.061 and actor==hero.avatar.index and hero.mode==4,snapshot())
	g.test_real_input=false

func envelope():
	g.test_real_input=true
	var q=hero.wing
	g.warp(17);tap(KEY_8);await hold(5)
	var start=hero.position
	key(KEY_DOWN,true)
	var highest=0.
	for i in 315:
		await hold(1)
		highest=maxf(highest,q.alpha)
		if q.stalled:break
	verify("stall_break",q.stalled and hero.position.y>start.y+.1 and q.alpha>.26,snapshot())
	await take("stalled")
	key(KEY_DOWN,false);key(KEY_UP,true);key(KEY_W,true)
	await hold(36);key(KEY_UP,false);await hold(57);key(KEY_W,false)
	verify("recovery",not q.stalled and q.alpha<.143 and hero.speed>30. and q.crash_left<=0.,snapshot())
	await take("recovery")
	tap(KEY_8);await hold(5);key(KEY_S,true);key(KEY_SPACE,true)
	var elapsed=0
	while not q.stalled and elapsed<682 and q.crash_left<.01:
		await hold(1)
		elapsed+=1
	key(KEY_SPACE,false);key(KEY_S,false)
	verify("idle_brake_stall",hero.speed<30. and hero.ascent< -1. and q.stalled and q.throttle<.002,snapshot())
	await take("idle_loss")
	var low=hero.position.y
	key(KEY_W,true);await hold(151);key(KEY_W,false)
	verify("low_recover",not q.stalled and q.crash_left<=0. and hero.position.y<low and hero.speed>27.,snapshot())
	tap(KEY_9);key(KEY_W,true);await hold(636);key(KEY_W,false)
	verify("needs_rotation",hero.grounded and hero.speed>53. and absf(q.tilt)<.001,snapshot())
	tap(KEY_9);key(KEY_W,true);await hold(134);key(KEY_W,false)
	key(KEY_E,true);await hold(49);key(KEY_E,false)
	verify("taxi_steer",hero.grounded and hero.heading>PI*.5+.09 and absf(q.bank)<.001,snapshot())
	tap(KEY_0);await hold(401)
	key(KEY_UP,true)
	for i in 320:
		await hold(1)
		if q.crash_left>0. or hero.grounded:break
	key(KEY_UP,false)
	verify("hard_landing",not hero.grounded and q.crash_left>0.,snapshot())
	await take("hard")
	tap(KEY_9)
	tap(KEY_8);await hold(20)
	verify("hot_air_start",not hero.grounded and q.launch_mode==0 and hero.speed>50. and hero.air_height>50. and q.gear<.01,snapshot())
	hero.position=Vector3(3558.,197.,0.)
	hero.heading=PI*.5;q.launch(hero)
	await hold(7);verify("airspace_warning",q.near_limit,snapshot())
	await hold(16);verify("bounds",q.crash_left>0. and q.crash_reason=="超出练习空域",snapshot())
	await hold(91)
	verify("bounds_return",hero.position.length()<400. and hero.speed>40. and hero.mode==4,snapshot())
	g.test_real_input=false

func systems():
	g.test_real_input=true
	var q=hero.wing
	var orb=shop.sky
	g.warp(10);tap(KEY_8);await hold(14)
	tap(KEY_V);await hold(7);var wide=cam.alternate==1 and hero.rig.visible
	tap(KEY_V);await hold(6);var nose=cam.alternate==2 and not hero.rig.visible
	tap(KEY_V);await hold(6)
	button(MOUSE_BUTTON_RIGHT,true);await hold(7)
	var below=cam.wing_under and -cam.global_basis.z.dot(Vector3.DOWN)>.997 and not hero.rig.visible
	await take("under")
	button(MOUSE_BUTTON_RIGHT,false);await hold(6)
	verify("views",wide and nose and below and not cam.wing_under and hero.rig.visible,{wide=wide,nose=nose,under=below})
	var ang=q.alpha
	key(KEY_ALT,true)
	var ev=InputEventMouseMotion.new();ev.relative=Vector2(208.,112.);ev.alt_pressed=true
	Input.parse_input_event(ev);Input.flush_buffered_events();await hold(8)
	key(KEY_ALT,false)
	verify("freelook",absf(angle_difference(cam.yaw,hero.heading))>.4 and absf(ang-q.alpha)<.011 and absf(q.stick)<.01,{head=hero.heading,yaw=cam.yaw,angle=q.alpha})
	tap(KEY_6);button(MOUSE_BUTTON_LEFT,true);await hold(14);button(MOUSE_BUTTON_LEFT,false)
	var first=orb.emitted
	var open=q.bay
	tap(KEY_ESCAPE);var frozen=hero.position
	await hold(49)
	verify("pause",g.show=="pause" and hero.position.distance_to(frozen)<.02 and orb.emitted==first and first>0 and first<orb.COUNTS[1] and orb.remaining+first==orb.COUNTS[1] and open>.72,{first=first,bay=open,still=pos(hero.position)})
	tap(KEY_ESCAPE);await hold(2);tap(KEY_R);await hold(52)
	verify("reset_salvo",hero.mode==4 and is_restored() and orb.remaining==0 and orb.airborne.is_empty() and orb.emitted==0 and q.bay<.001 and hero.position.distance_to(frozen)>13.,{bay=q.bay,left=orb.remaining,flight=pos(hero.velocity)})
	tap(KEY_TAB);await hold(6);button(MOUSE_BUTTON_LEFT,true);await hold(18);button(MOUSE_BUTTON_LEFT,false)
	verify("silent_roam",not shop.enabled and orb.emitted==0 and shop.shots==0 and orb.airborne.is_empty() and hero.mode==4,snapshot())
	tap(KEY_TAB);await hold(3);tap(KEY_9);await hold(8)
	button(MOUSE_BUTTON_LEFT,true);await hold(25);button(MOUSE_BUTTON_LEFT,false)
	verify("blocked_taxi",hero.grounded and orb.emitted==0 and orb.remaining==0 and shop.shots==0,snapshot())
	tap(KEY_M);await hold(8);await take("map_taxi")
	g.dispatch("approach");await hold(3)
	verify("map_approach",q.launch_mode==2 and not hero.grounded and hero.mode==4 and g.show=="",snapshot())
	tap(KEY_M);await hold(4);g.dispatch("taxi");await hold(9)
	verify("map_depart",q.launch_mode==1 and hero.grounded and hero.mode==4 and g.show=="",snapshot())
	tap(KEY_F1);await hold(5);await take("guide")
	verify("pilot_help",g.show=="help" and g.ui.flight_help)
	tap(KEY_ESCAPE);tap(KEY_F);await hold(8)
	verify("glider_return",hero.mode==3 and absf(hero.position.z)<530. and absf(hero.position.x)<800.,{mode=hero.mode,p=pos(hero.position)})
	tap(KEY_8);await hold(13);tap(KEY_2);await hold(7)
	verify("car_return",hero.mode==1 and not hero.intersects_building(),{mode=hero.mode,p=pos(hero.position)})
	tap(KEY_8);await hold(13);tap(KEY_3);await hold(7)
	verify("dozer_return",hero.mode==2 and not hero.intersects_building(),{mode=hero.mode,p=pos(hero.position)})
	g.test_real_input=false

func taxi_trials():
	var q=hero.wing
	var field=q.Field
	var clear=0
	for x in field.EXITS:
		g.handle_key(KEY_9)
		hero.position=field.CENTER+Vector3(x,q.STANCE,3.)
		hero.speed=8.21;hero.heading=PI
		for i in 551:
			await hold(1)
			if q.crash_left>0. or hero.position.z>=field.CENTER.z+65.:break
		if hero.grounded and hero.position.z>field.CENTER.z+62. and q.crash_left<=0.:clear+=1
	verify("all_joins",clear==field.EXITS.size(),{crossings=clear})
	g.handle_key(KEY_9)
	hero.position=field.CENTER+Vector3(-86.,q.STANCE,51.)
	hero.speed=8.13;hero.heading=PI
	await hold(145)
	verify("exit_lane",field.on_apron(hero.position) and hero.grounded and q.crash_left<=0.,snapshot())
	await take("12_line")
	await hold(161)
	drive(-1.);g.move_data.brake=true;await hold(82);stop()
	verify("stand",hero.grounded and q.crash_left<=0. and hero.position.z>field.CENTER.z+88. and hero.speed<.1,snapshot())
	await take("13_at_stand")
	g.handle_key(KEY_9)
	hero.position=field.CENTER+Vector3(86.,q.STANCE,1.)
	hero.speed=34.;hero.heading=PI
	await hold(44)
	verify("fast_excursion",q.crash_left>0. and q.crash_reason=="冲出跑道",snapshot())
	g.handle_key(KEY_9);hero.speed=8.34;hero.heading=PI
	hero.position=field.CENTER+Vector3(42.,q.STANCE,1.)
	await hold(176)
	verify("grass_excursion",q.crash_left>0. and q.crash_reason=="偏离滑行道",snapshot())
	g.handle_key(KEY_9)
	hero.position=field.CENTER+Vector3(.0,q.STANCE,91.)
	hero.speed=8.67;hero.heading=PI
	await hold(162)
	verify("tower_obstacle",q.crash_left>0. and q.crash_reason=="机体接触障碍物",snapshot())

func flyby(where:Vector3,angle:float,look:float,pitch:float,zoom:float,weather:int,show=false):
	stop();cam.focus_aim=false
	hero.set_spawn(where,angle,4)
	school.set_light(weather)
	cam.align(hero.heading+look,pitch)
	cam.zoom=zoom;cam.delay=29.
	clear_hints()
	cam.step(.016,true)
	g.photo=not show

func orbit_over(n,a,b,c,d,e,f):
	for j in n:
		var r=smoothstep(0.,1.,float(j)/float(n))
		cam.yaw=hero.heading+lerpf(a,b,r);cam.pitch=lerpf(c,d,r)
		cam.zoom=lerpf(e,f,r)
		await hold(1)

func air_film():
	# The footage is captured by Godot's movie writer with in-game physics, shading and audio.
	var q=hero.wing
	g.actor_index(0)
	flyby(Vector3(-367.,89.,191.),.89,2.488,-.229,.61,0)
	await hold(9)
	slate("wing_title")
	await orbit_over(241,2.488,.511,-.229,-.587,.61,.919)
	slate("wing_title_end")
	g.handle_key(KEY_9)
	hero.position=q.Field.CENTER+Vector3(-86.,q.STANCE,13.)
	hero.heading=PI
	cam.align(hero.heading+2.281,-.076);cam.delay=32.;cam.zoom=.66
	clear_hints();await hold(6);slate("hangar")
	await orbit_over(144,2.281,1.949,-.076,-.097,.66,.547)
	g.handle_key(KEY_9);g.photo=false;clear_hints()
	slate("departure")
	await hold(36)
	drive(1.)
	for i in 527:
		await hold(1)
		if hero.speed>=35.:break
	stop();slate("rotate")
	q.pitch_input(91.)
	await hold(89);slate("gear")
	g.handle_key(KEY_G);g.handle_key(KEY_B);g.handle_key(KEY_B)
	await hold(38);g.photo=true
	cam.delay=6.
	slate("climb")
	await orbit_over(128,.0,-1.23,cam.pitch,-.271,1.,.657)
	slate("departure_end")
	verify("takeoff_movie",not hero.grounded and q.gear<.01 and q.crash_left==0. and hero.air_height>27.,snapshot())
	g.actor_index(3)
	flyby(Vector3(-344.,92.,163.),1.108,.0,-.351,.792,0,true)
	await hold(15);slate("turn")
	drive(.0,.737);await hold(39);stop()
	await hold(72)
	drive(.0,-.76);await hold(36);stop()
	await hold(41);slate("turn_end")
	g.photo=true
	await orbit_over(139,0.,-.526,-.351,-.921,.792,1.131)
	g.actor_index(0)
	flyby(Vector3(-529.,69.,175.),1.171,1.53,-.356,.652,1)
	slate("sunset")
	await orbit_over(212,1.53,.413,-.356,-.253,.652,.831)
	flyby(Vector3(-259.,88.,149.),.834,0.,-.22,1.,0,true)
	g.handle_key(KEY_V);g.handle_key(KEY_V)
	clear_hints();await hold(7);slate("canopy")
	q.pitch_input(-34.);await hold(73);q.pitch_input(49.)
	await hold(86);slate("canopy_end")
	g.handle_key(KEY_R)
	flyby(Vector3(78.,95.,152.),-.625,.18,-.493,.88,0,true)
	kit(0);clear_hints()
	await hold(17);slate("pulse")
	g.pulse();await hold(11)
	cam.focus_aim=true
	await hold(105)
	slate("orb_down")
	await hold(44)
	slate("orb_fade")
	cam.focus_aim=false
	g.handle_key(KEY_R)
	await hold(9)
	var start=select_open_water()+Vector3.UP*72.
	flyby(start-hero.forward(1.045)*34.2,1.045,-.226,-.545,.88,1)
	kit(0);clear_hints();await hold(13)
	slate("water_start")
	await hold(18);g.pulse();await hold(16);cam.focus_aim=true
	await hold(104);slate("water_break")
	await hold(42)
	cam.focus_aim=false;g.handle_key(KEY_R)
	flyby(Vector3(-388.,73.,121.),1.012,.049,-.497,.644,3)
	kit(1);clear_hints();await hold(6);slate("dusk")
	drive(1.,.27);await hold(58);stop();g.pulse();await hold(44)
	await orbit_over(109,.049,.573,-.497,-.377,.644,.84)
	slate("dusk_end")
	g.handle_key(KEY_R);g.handle_key(KEY_0)
	school.set_light(3);g.photo=false;clear_hints()
	await hold(17);slate("approach")
	await hold(187)
	g.photo=true
	slate("night_progress")
	cam.delay=40.
	await orbit_over(216,.0,-.727,cam.pitch,-.127,1.,.731)
	slate("night_profile")
	await orbit_over(132,-.727,.0,-.127,-.124,.731,.83)
	g.photo=false;clear_hints()
	slate("final")
	for i in 370:
		if hero.grounded or q.crash_left>0.:break
		await hold(1)
	slate("land")
	await hold(9)
	drive(-1.)
	g.move_data.brake=true;await hold(284);stop()
	slate("exit")
	verify("landing_movie",hero.grounded and hero.speed<.01 and q.crash_left==0.,snapshot())
	g.photo=true
	await orbit_over(143,.0,.515,-.124,-.192,.83,.746)
	school.set_light(0)
	flyby(Vector3(-201.,87.,171.),1.077,-.774,-.487,.76,0)
	await hold(6);slate("return")
	await orbit_over(198,-.774,-.124,-.487,-.572,.76,1.336)
	slate("film_end")
	await hold(12)
