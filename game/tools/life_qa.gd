extends "res://tools/actions.gd"
# Run inside the actual world, including the packed executable. Never write a player profile.
func run(parent,plan):
	qa=parent;g=qa.g;hero=g.player;shop=g.arena;cam=g.cam;school=g.campus;data=qa.test_status
	g.dispatch("mode0");g.start_game()
	await hold(10)
	if plan=="material37":await frond_check()
	if plan=="impactreturn":await check_burst()
	if plan=="campuslife":await encounters()
	if plan=="livingui":await day()
	if plan=="laptest":await lap()
	if plan=="lifestops":await snapshots()
	if plan=="desks":await company()
	if plan=="liferecords":await profiles()
	if plan=="lifekeys":await real_controls()

func check_burst():
	var q=hero.wing
	var target=school.world_info.labels.LIB
	var mid=Vector3(target.xy[0],100.,-target.xy[1])
	var surface=school.cast(mid,mid+Vector3.DOWN*104.,256)
	if not surface:surface=school.cast(mid,mid+Vector3.DOWN*104.,1)
	verify("roof_available",not surface.is_empty(),{} if not surface else {at=pos(surface.position),kind=surface.collider.get_meta("family","-")})
	if not surface:return
	for entry in [0,2,1]:
		if entry==2:g.toggle()
		if entry==1:g.handle_key(KEY_R)
		var id="entry_"+str(entry)
		var prev=q.recoveries
		g.ride(4,entry)
		# A descending pass onto a real collision mesh rather than a call to the effects API.
		hero.position=surface.position+Vector3.UP*9.+Vector3.BACK*4.5
		hero.grounded=false
		hero.heading=0.
		hero.velocity=Vector3(0.,-34.,-18.)
		hero.speed=hero.velocity.length()
		q.tilt=-1.01
		q.flight_angle=-1.08
		hero.basis=Basis(Vector3.RIGHT,q.tilt)
		cam.align(0.,-.37);cam.alternate=entry
		if entry==2:cam.focus_aim=true
		var before=shop.effects.packs
		await hold(2)
		if shop.enabled:
			# A pending sequence must not dribble out at the restored position.
			shop.sky.remaining=3;shop.sky.launch_time=10.
			shop.wing_gun.firing=true
		for i in 42:
			if q.crash_left>0.:break
			await hold(1)
		verify(id+"_collided",q.air_restart and q.crash_entry==0 and not hero.visible and not hero.grounded and hero.velocity.length()<.1 and q.crash_at.distance_to(surface.position)<9.,{left=q.crash_left,point=pos(q.crash_at),reason=q.crash_reason})
		verify(id+"_burst",shop.effects.packs==before+1 and not shop.effects.plumes.is_empty() and not shop.effects.flashes.is_empty(),{plumes=shop.effects.plumes.size(),lights=shop.effects.flashes.size(),count=shop.effects.packs-before})
		verify(id+"_mode",shop.atlas.broken>0 if shop.enabled else shop.atlas.broken==0 and shop.effects.stains.is_empty(),{broken=shop.atlas.broken,enabled=shop.enabled})
		verify(id+"_release",shop.sky.remaining==0 and not shop.wing_gun.firing and not shop.sky.can_release(hero) and q.time_left==0.,{left=shop.sky.remaining})
		if not q.air_restart:continue
		if entry==0:
			var frozen=q.crash_left
			g.handle_key(KEY_ESCAPE);await hold(6)
			verify("pause_freezes",g.show=="pause" and is_equal_approx(frozen,q.crash_left),{left=q.crash_left})
			g.handle_key(KEY_ESCAPE)
		await hold(11);await qa.wait_draw(2)
		var sight=(q.crash_at-cam.position).normalized().dot(-cam.basis.z)
		verify(id+"_view",not cam.wing_under and not hero.rig.visible and sight>.93 and cam.position.distance_to(q.crash_at)>5.,{distance=cam.position.distance_to(q.crash_at),dot=sight})
		await take("fire_"+str(entry))
		await hold(38)
		await take("smoke_"+str(entry))
		await hold(95)
		verify(id+"_back",hero.mode==4 and q.recoveries==prev+1 and q.launch_mode==0 and not q.gear_down and not q.air_restart and not q.stalled and hero.visible and not hero.grounded and hero.speed>46. and hero.air_height>64. and q.free_box(hero,hero.position,hero.heading),{y=hero.position.y,air=hero.air_height,speed=hero.speed,restarts=q.recoveries,visible=hero.visible})
		verify(id+"_restore_view",cam.alternate==entry and not cam.focus_aim and (not hero.rig.visible if entry==2 else hero.rig.visible),{preset=cam.alternate,cockpit=not hero.rig.visible})
		await take("return_"+str(entry))
		await hold(114)
		verify(id+"_once",q.recoveries==prev+1 and shop.effects.packs==before+1 and shop.effects.plumes.is_empty() and not q.air_restart and shop.sky.remaining==0 and (shop.enabled or (shop.clouds.is_empty() and shop.effects.get_child_count()==0)),{clouds=shop.clouds.size(),nodes=shop.effects.get_child_count(),restarts=q.recoveries})
	g.handle_key(KEY_R);await hold(5)
	verify("reset_after_burst",shop.atlas.broken==0 and shop.effects.get_child_count()==0 and hero.mode==4 and not hero.grounded,{broken=shop.atlas.broken})

func encounters():
	var li=g.life
	for rec in li.P.SPOTS:
		var ok=g.tour.go(g,rec[1])
		await hold(22)
		li.search()
		var info={at=pos(hero.position),station=li.here,desired=rec[0],chair=li.nearby.get("kind",""),height=hero.grounded}
		verify("trigger_"+rec[0],ok and li.here==rec[0],info)
		g.handle_key(KEY_U)
		await hold(6)
		if li.seats.enabled:
			verify("chair_"+rec[0],li.seats.current.kind==rec[0] and hero.avatar.scale.y<.8 and hero.speed==.0,{seat=pos(hero.position),near=hero.position.distance_to(li.seats.before),arm=cam.arm})
			g.handle_key(KEY_U)
			await hold(6)
			verify("walk_"+rec[0],not li.seats.enabled and hero.position.distance_to(li.seats.before)<.19 and hero.grounded and hero.avatar.scale==Vector3.ONE,{at=pos(hero.position)})
		elif li.panel!="":
			verify("open_"+rec[0],g.show=="life",{panel=li.panel})
			g.handle_key(KEY_ESCAPE)
		elif rec[0] in ["pond","mirror"]:
			var before=school.water.ring_total
			await hold(48)
			verify("skips_"+rec[0],school.water.ring_total>before,{count=school.water.ring_total,delta=school.water.ring_total-before})
		elif rec[0]=="pump":
			verify("pump_off",not school.water.jets_on and not school.water.arcs.visible)
			g.handle_key(KEY_U)
			verify("pump_on",school.water.jets_on and school.water.arcs.visible)
		else:verify("miss_"+rec[0],false,info)
	for k in ["a_two","a_one","b_two","b_three","l_reading","l_entry","hd_gate"]:
		g.tour.go(g,k)
		await hold(17)
		li.search()
		verify("extra_"+k,li.here==li.P.ALSO[k],{station=li.here,seat=li.nearby.get("kind",""),at=pos(hero.position)})

func arrive(k):
	var ok=g.tour.go(g,k)
	await hold(20)
	g.life.search()
	clear_hints()
	g.photo=false
	verify("visit_"+k,ok and g.life.here!="" and hero.mode==0 and hero.grounded,{tag=g.life.here,pos=pos(hero.position)})
func press(k):
	g.handle_key(k)
func day():
	var l=g.life
	g.home();await take("home",4)
	press(KEY_O)
	await take("guide",4)
	verify("home_open",g.show=="life" and l.panel=="guide" and g.ui.commands.size()>10 or (DisplayServer.get_name()=="headless" and l.panel=="guide"))
	press(KEY_ENTER);await hold(22)
	l.search()
	verify("guide_walk",l.here=="seat" and hero.mode==0,{here=l.here})
	press(KEY_U)
	await take("red",9)
	press(KEY_U)
	await arrive("tea_alley")
	await take("shop")
	press(KEY_U);press(KEY_RIGHT);press(KEY_DOWN);press(KEY_LEFT);press(KEY_DOWN);press(KEY_RIGHT)
	await take("tea",5)
	press(KEY_ENTER)
	await hold(33)
	await take("preparing")
	await hold(96)
	verify("tea_choice",l.meal.get("item",-1)==1 and l.meal.sugar=="三分糖" and l.meal.temp=="正常冰" and l.props.gear.visible,{meal=l.meal})
	await take("takeaway")
	await arrive("xit_shade")
	press(KEY_U);await hold(20)
	clear_hints();await take("flower_table")
	verify("drink_table",l.seats.enabled and l.props.gear.visible and l.props.gear.position.distance_to(l.seats.current.table)<.03,{at=pos(l.props.gear.position),camera=cam.arm})
	for i in 3:
		press(KEY_X);await hold(24)
		if i==0:await take("sip")
		await hold(39)
	verify("finished_tea",l.bites==3 and l.meal.is_empty() and not l.props.gear.visible)
	press(KEY_U)
	await arrive("a_rice")
	press(KEY_U)
	await take("rice",4)
	press(KEY_ENTER);await hold(139)
	verify("order",l.meal.get("key","")=="rice" and l.meal.get("portions",0)==3,l.meal)
	await arrive("a_one")
	press(KEY_U);await hold(18)
	clear_hints();await take("at_meal",4)
	verify("tray",l.seats.enabled and l.props.gear.visible and l.props.gear.position.distance_to(l.seats.current.table)<.025 and l.seats.current.kind=="rice",{arm=cam.arm,seat=pos(hero.position),table=pos(l.props.gear.position)})
	for n in 3:
		press(KEY_X);await hold(56)
	verify("meal_eaten",l.meal.is_empty() and not l.props.gear.visible and l.bites==6)
	press(KEY_U)
	await arrive("l_foyer")
	press(KEY_U)
	await take("borrow")
	press(KEY_RIGHT);press(KEY_U)
	await hold(5)
	verify("take_book",l.loan==1 and g.show=="")
	await arrive("xit_pod")
	press(KEY_U);await hold(14)
	clear_hints();await take("seat_pod",5)
	verify("reading_seat",l.seats.enabled and l.seats.current.kind=="pod" and l.props.gear.visible and l.props.gear.position.distance_to(l.seats.current.table)<.021 and hero.rig.visible and cam.arm>1.05,{arm=cam.arm,visible=hero.rig.visible})
	press(KEY_Z);press(KEY_D);await take("read",3)
	press(KEY_ESCAPE);press(KEY_Z)
	verify("bookmark",l.page==1 and l.reading==1)
	press(KEY_ENTER);press(KEY_ENTER)
	verify("read_all",l.pages_seen[1]==7 and g.show=="")
	press(KEY_U)
	await arrive("l_foyer")
	press(KEY_U);press(KEY_DOWN)
	await take("give_back",3)
	press(KEY_U)
	verify("returned",l.loan== -1 and l.returns==1 and g.show=="")
	await arrive("hd_green")
	press(KEY_U);await take("lesson")
	press(KEY_U);press(KEY_U)
	await hold(31);await take("study")
	verify("study",l.stay>28. and l.stay<30.)
	press(KEY_U);press(KEY_U);press(KEY_RIGHT);press(KEY_U)
	verify("quiz_started",l.panel=="quiz")
	if l.panel=="quiz":
		l.choice=(l.P.QUIZ[l.questions[0]][2]+1)%3
		press(KEY_U)
		await take("try_again",2)
		verify("retry",l.wrong and not l.feedback.is_empty() and l.question==0)
		press(KEY_U)
		for i in 3:
			l.choice=l.P.QUIZ[l.questions[i]][2]
			press(KEY_U);press(KEY_U)
		verify("lesson",l.panel=="" and l.stamps.has("lesson"))
	await arrive("music_door")
	press(KEY_U)
	press(KEY_A);press(KEY_F)
	await take("piano",3)
	press(KEY_SPACE);await qa.wait_draw(36)
	await take("listen",2)
	for i in 220:
		if l.keys.stage=="echo":break
		await qa.wait_draw(1)
	verify("heard",l.keys.stage=="echo" and l.keys.bar.size()==4 and l.keys.notes_played>=6,{played=l.keys.notes_played,keys=l.keys.bar})
	for n in l.keys.bar:press(l.keys.KEYS[n])
	await take("melody",2)
	verify("echo",l.stamps.has("piano") and l.keys.stage=="won")
	press(KEY_ESCAPE)
	await arrive("yd_room")
	press(KEY_U);press(KEY_DOWN);press(KEY_DOWN)
	await take("dorm")
	press(KEY_U)
	await hold(83)
	verify("night_lamps",school.time_id==3 and g.show=="")
	await take("asleep")
	await arrive("gear_water")
	press(KEY_U)
	await take("quiet",4)
	press(KEY_U)
	await take("jet",5)
	await arrive("wen_sail")
	press(KEY_U)
	await hold(31)
	await take("skip",3)
	await arrive("row_seats")
	press(KEY_O)
	await take("record",3)
	press(KEY_O)
	press(KEY_TAB);await hold(2)
	press(KEY_U);press(KEY_O)
	verify("sandbox_has_no_daily",shop.enabled and l.panel=="" and not l.seats.enabled and not l.props.gear.visible and g.show=="")
	press(KEY_TAB)
	press(KEY_8);await hold(12)
	verify("aircraft_after_life",hero.mode==4 and hero.visible and hero.speed>50.)

func lap():
	var li=g.life
	var r=li.track
	await arrive("track_bend")
	press(KEY_U);await take("choose_track")
	press(KEY_U);await hold(24)
	await take("wait",2)
	drive(1.,0.,true)
	var furthest=0.
	var worst=0.
	var gates=0
	for n in 4300:
		if not r.active:break
		furthest=maxf(furthest,r.done)
		gates=maxi(gates,r.next)
		worst=maxf(worst,absf(r.location(hero.position).y-r.R))
		if n in [251,1463,3077]:await take("lap_"+str(n))
		await hold(1)
	stop()
	verify("lap",not r.active and r.result>48. and r.result<74. and li.best>0. and gates==20,{done=furthest,worst=worst,t=r.clock,finished=r.finished,next=r.next,where=pos(hero.position)})
	await take("score",3)
	var best=li.best
	await arrive("track_bend")
	press(KEY_U);press(KEY_U)
	press(KEY_2)
	verify("cancel_vehicle",not r.active and li.best==best)
	await arrive("track_bend")
	press(KEY_U);press(KEY_U)
	await hold(170)
	hero.position=r.center
	await hold(3)
	verify("cancel_teleport",not r.active and li.best==best)

func snapshots():
	g.dispatch("quality2")
	var li=g.life
	for rec in li.P.SPOTS:
		await arrive(rec[1])
		if rec[0]=="seat":
			press(KEY_U);cam.zoom=.864;cam.pitch=-.239
		else:
			cam.on_foot_eyes=true
		if rec[0]=="tea":cam.pitch=.139
		if rec[0]=="piano":cam.pitch=.116
		if rec[0]=="coffee":cam.yaw+=.361
		if rec[0]=="rice":cam.pitch=.079
		if rec[0]=="home":cam.pitch=-.127
		if rec[0]=="pod":cam.pitch=-.131
		if rec[0]=="mirror":cam.pitch=-.182
		g.photo=true;cam.step(.016,true)
		await qa.wait_draw(9)
		if DisplayServer.get_name()=="headless":continue
		await RenderingServer.frame_post_draw
		var image=get_viewport().get_texture().get_image()
		image.resize(600,336,Image.INTERPOLATE_LANCZOS)
		var ok=image.save_jpg(qa.directory+"/"+rec[0]+".jpg",.956)
		qa.pictures.append(rec[0])
		verify("postcard_"+rec[0],ok==OK)
	g.photo=false

func company():
	var li=g.life
	await arrive("yd_room")
	press(KEY_U)
	verify("can_desk",li.nearby.get("kind","")=="home",li.nearby)
	press(KEY_B)
	await hold(16)
	clear_hints()
	await take("desk",3)
	press(KEY_L);await hold(9)
	clear_hints();await take("lamp",4)
	verify("lamp_in_room",li.company.bedside.visible and li.company.desk.visible and li.company.power and li.seats.enabled and li.props.gear.visible,{where=pos(li.company.bedside.position),at=pos(hero.position),arm=cam.arm})
	press(KEY_U)
	await arrive("hd_green")
	verify("lamp_away",not li.company.desk.visible and not li.company.bedside.visible)
	press(KEY_U);press(KEY_U);press(KEY_U);await hold(20)
	verify("desk_study",li.seats.enabled and li.stay>0. and li.props.gear.visible,li.seats.current)
	var was=li.stay
	press(KEY_ESCAPE);await hold(8)
	verify("study_pause",is_equal_approx(was,li.stay))
	press(KEY_ESCAPE);await hold(16)
	press(KEY_U)
	verify("study_leave",not li.seats.enabled and li.stay<=0.)
	await arrive("a_one")
	press(KEY_U);press(KEY_B);await hold(23)
	verify("can_dine",li.seats.enabled and li.seats.current.get("kind","")=="rice" and hero.rig.visible)
	await take("dine")
	if DisplayServer.get_name()!="headless":
		var face=cam.yaw
		press(KEY_Y);await take("talk",3)
		verify("meeting",li.panel=="chat" and li.greeter!=null,{persons=li.company.active.size(),type=li.panel,here=li.here})
		if li.panel=="chat":
			press(KEY_RIGHT);press(KEY_U)
			await take("answer",3)
			verify("response",li.chat_stage==1 and "chat" in li.stamps)
			press(KEY_ESCAPE)
			verify("chat_back",is_equal_approx(face,cam.yaw) and li.seats.enabled)
			press(KEY_Y);press(KEY_U);press(KEY_U)
			await hold(21)
			verify("follow",li.here=="pod" and g.show=="" and not li.seats.enabled,{here=li.here})
	await arrive("yd_room")
	press(KEY_L)
	await hold(5)
	verify("desk_light_off",not li.company.power and not li.company.bedside.visible)
	g.handle_key(KEY_TAB)
	await hold(5)
	verify("no_students_sandbox",not school.passers.visible and li.company.active.is_empty() and not li.company.desk.visible)

func profiles():
	var li=g.life
	var f=ConfigFile.new()
	f.set_value("local","visits",{"a":true,"b":true})
	f.set_value("settings","actor",8)
	li.restore_from(f)
	verify("old_profile",li.loan<0 and li.stamps.is_empty() and li.meal.is_empty() and li.best==0.)
	await arrive("l_foyer")
	press(KEY_U);press(KEY_LEFT);press(KEY_U)
	press(KEY_Z);press(KEY_RIGHT);press(KEY_ESCAPE)
	await arrive("tea_alley")
	press(KEY_U);press(KEY_D);press(KEY_DOWN);press(KEY_A);press(KEY_DOWN);press(KEY_D);press(KEY_U)
	await hold(126)
	press(KEY_X);await hold(57)
	li.best=63.124;li.track.assisted=false
	li.company.power=true;li.store_to(f)
	var encoded=f.encode_to_text()
	var restored=ConfigFile.new()
	var ok=restored.parse(encoded)
	li.loan=-1;li.best=0.;li.stamps={};li.meal={}
	li.restore_from(restored)
	verify("book_save",ok==OK and li.loan==2 and li.bookmarks[2]==1 and li.pages_seen[2]==3 and li.stamps.library==1,{page=li.bookmarks[2],loan=li.loan})
	verify("food_save",li.meal.get("portions",0)==2 and li.meal.key=="tea" and li.meal.sugar=="三分糖" and li.meal.temp=="正常冰" and li.sugar==1 and li.ice==2 and li.order_no==1,li.meal)
	verify("profile_independent",restored.get_value("local","visits").size()==2 and restored.get_value("settings","actor")==8 and is_equal_approx(li.best,63.124) and not li.track.assisted and li.company.power)
	for i in 3:
		press(KEY_TAB)
		press(KEY_U)
		await hold(4)
		verify("quiet_side_"+str(i),shop.enabled and li.panel=="" and li.loan==2 and li.props.gear.visible==false and li.meal.portions==2)
		press(KEY_TAB);await hold(4)
		verify("resume_day_"+str(i),not shop.enabled and li.props.gear.visible and li.loan==2 and li.meal.portions==2)
	var bad=ConfigFile.new()
	bad.set_value("life","loan",-999)
	bad.set_value("life","pages",[99,-4,2,4])
	bad.set_value("life","read",[99999,-9])
	bad.set_value("life","order",{"key":"removed"})
	bad.set_value("life","entries",{"bogus":5})
	bad.set_value("life","lap",3.)
	li.restore_from(bad)
	verify("unknown_values",li.loan== -1 and li.bookmarks==[2,0,2] and li.meal.is_empty() and li.best==0. and not li.stamps.has("bogus"))
	await arrive("row_seats")
	var P=li.P
	var near=true
	var missed=[]
	for n in P.SEATS:
		var p=P.seat_point(n)
		var r=li.seats.nearest(p-P.Y*.23-Vector3.UP*.392)
		if r.get("num",-1)!=n+1:missed.append(n+1)
	verify("all_red_seats",missed.is_empty(),{missed=missed,total=P.SEATS})
	for tag in ["shade","pod","stand","rice","self","buffet","lesson","home","coffee"]:
		verify("indexed_"+tag,li.seats.counts.get(tag,0)>0,li.seats.counts.get(tag,0))
	for i in 20:
		g.actor_index(i)
		press(KEY_U);await hold(2)
		var sitting=li.seats.enabled and hero.avatar.scale.y<.79
		press(KEY_U);await hold(5)
		verify("seat_avatar_"+str(i),sitting and not li.seats.enabled and hero.avatar.scale==Vector3.ONE and hero.position.distance_to(li.seats.before)<.175 and hero.grounded)
	press(KEY_U);g.ride(4);await hold(6)
	verify("interrupt_flight",hero.mode==4 and not li.seats.enabled and not cam.sitting and hero.speed>49. and hero.air_height>50.)
	await arrive("track_bend")
	var tag=g.tour.stops.track_bend
	var coordinate=hero.position
	hero.position.y+=4.
	li.search()
	verify("height_test",li.here!="track")
	hero.position=coordinate
	var probe=0
	for s in li.stations:
		if s[3] not in ["counter","bar","patio","street","concert","loans"]:continue
		var ground=school.cast(s[1]+Vector3.UP*.68,s[1]+Vector3.DOWN*.68,1)
		if not ground or absf(ground.normal.y)<.83:continue
		probe+=1
	hero.position=coordinate
	verify("walkup_anchors",probe>=76,{measured=probe})
func keyboard(code):
	key(code,true)
	key(code,false)
func push(code):
	for hit in g.ui.commands:
		if hit[1]==code:
			return g.ui.handle_mouse(hit[0].get_center()*g.ui.scaler+g.ui.origin)
	return false
func real_controls():
	var li=g.life
	g.test_real_input=true
	keyboard(KEY_O);await qa.wait_draw(4)
	verify("open_key",li.panel=="guide" and g.show=="life" and g.ui.life_ui.postcards.size()==16,{cards=g.ui.life_ui.postcards.size()})
	await take("directory")
	var hit=push("life_go5")
	await hold(25)
	verify("click_station",hit and li.here=="tea" and g.show=="",{here=li.here})
	keyboard(KEY_U);await qa.wait_draw(4)
	var a=push("life_opt2");var b=push("life_sweet0");var c=push("life_temp0")
	await take("picked",3)
	verify("choices",a and b and c and li.sugar==0 and li.ice==0 and li.choice==2)
	push("life_ok")
	await hold(124)
	verify("pickup",li.meal.get("item",-1)==2 and li.meal.sugar=="无糖" and li.meal.temp=="常温",li.meal)
	keyboard(KEY_X);await hold(56)
	verify("sip",li.meal.get("portions",0)==2)
	keyboard(KEY_O);await qa.wait_draw(4);push("life_go0")
	await hold(25);keyboard(KEY_U);await hold(8)
	verify("key_seat",li.seats.enabled and li.here=="seat")
	key(KEY_W,true);await hold(12);key(KEY_W,false)
	verify("rise_by_move",not li.seats.enabled and hero.avatar.scale==Vector3.ONE)
	keyboard(KEY_ESCAPE);await qa.wait_draw(2)
	verify("pause",g.show=="pause")
	keyboard(KEY_ESCAPE);keyboard(KEY_O);await qa.wait_draw(4)
	push("life_go8");await hold(22)
	keyboard(KEY_U);await qa.wait_draw(4)
	var first=li.keys.notes_played
	for k in li.keys.KEYS:keyboard(k)
	await qa.wait_draw(2)
	verify("eight_notes",li.panel=="piano" and li.keys.notes_played-first==8 and li.keys.clips.size()==8 and li.keys.clips[0].get_length()>1.1)
	push("life_exit");await hold(4)
	verify("exit_click",g.show=="" and li.panel=="")
	keyboard(KEY_4);await hold(8)
	var bottom=hero.position.y
	key(KEY_SPACE,true);await hold(44);key(KEY_SPACE,false)
	var top=hero.position.y
	key(KEY_X,true);await hold(40);key(KEY_X,false)
	verify("no_overlap_glider",hero.mode==3 and top>bottom+.9 and hero.position.y<top-.9 and li.meal.get("portions",0)==2)
	keyboard(KEY_8);await hold(12)
	verify("no_overlap_plane",hero.mode==4 and hero.speed>50. and li.panel=="")
	g.test_real_input=false

func frond_check():
	# Check the exported, running game. All objects come from the live grove.
	var palms=[]
	var damaged=[]
	var count=0
	for j in school.tree_trunks.size():
		if school.plant_info[j].name!="palm_detail":continue
		palms.append(j)
		var ref=school.trunk_poses[j]
		var batch=school.plant_batches[ref[0]]
		var m=batch[2].mesh
		if palms.size()==1:
			print("PALM_DATA ",DisplayServer.get_name()," ",m.resource_path," material ",m.surface_get_material(0)==school.ornament," root ",school.tree_trunks[j]," visual ",batch[2].get_instance_transform(ref[1]).origin," CPU ",batch[0][ref[1]].origin)
		count+=int(m.surface_get_array_index_len(0)/3.)
		if not plant_intact(j) or not m.resource_path.contains("/pinna") or m.surface_get_material(0)!=school.ornament:damaged.append(j)
	verify("palm_assets",palms.size()==34 and count==295298 and damaged.is_empty(),{"stems":palms.size(),"faults":damaged,"faces":count})
	if palms.is_empty():return
	damaged=[]
	var p=school.tree_trunks[palms[palms.size()-5]]
	var eye=Vector3(.822144,0.,-.5692795)
	place(p+eye*18.5,Hero.yaw_to(-eye),3,.06,6.)
	await hold(8)
	for t in 4:
		school.set_light(t)
		await hold(8)
		verify("dome_"+str(t),school.lm[0].get_shader_parameter("glass_sky")==school.skylight[t] and school.lm[1].get_shader_parameter("glass_sky")==school.skylight[t])
		await qa.snap("palm_light_"+str(t),6)
	var sit=school.lm[0].get_shader_parameter("roof_exposure")
	var photo=school.lm[0].get_shader_parameter("climate")
	verify("site_textures",sit!=null and photo!=null and sit.get_size()==Vector2(5120,1920) and photo.get_size()==Vector2(768,768))
	school.set_light(0)
	for level in [0,1,2]:
		school.settings(level)
		var seq=[]
		for y in [2.,56.,159.,261.,224.,182.,90.,40.,19.]:
			school.shadow_view(Vector3(15.,y,17.))
			seq.append(school.shadow_band)
		verify("height_bands_"+str(level),seq==[0,1,2,3,3,2,1,1,0],{"bands":seq,"tree_range":school.reach})
		await hold(3)
	var ref=Vector3(67.432,0.,160.325)
	var inward=Vector3(-.56927952,0.,-.82214404)
	var runs=[]
	var errors=0
	for offset in [-6.,-.5,3.5]:
		var prev_y=-99.
		var md=0.
		for i in range(37):
			var pt=ref+eye*offset+inward*(-10.9+i*.13)
			var hit=school.cast(pt+Vector3.UP*1.3,pt-Vector3.UP*7.4,1)
			if not hit:
				errors+=1
				continue
			if prev_y> -50.:md=maxf(md,absf(hit.position.y-prev_y))
			prev_y=hit.position.y
		runs.append(md)
		if md>.07:errors+=1
	verify("apron_walk",errors==0,{"samples":111,"max_step_m":runs,"faults":errors})
	g.toggle()
	await hold(12)
	for j in palms:
		var direction=Vector3(-.8,.0,.6)
		var ok=shop.green.fell(j,direction,1,1.11)
		if not ok or not plant_missing(j):damaged.append(j)
		await hold(1)
	verify("palm_release",damaged.is_empty() and shop.green.tree_count>=34,{"released":shop.green.tree_count,"faults":damaged})
	damaged=[]
	await qa.snap("palm_fall",14)
	g.handle_key(KEY_R)
	await hold(24)
	for j in palms:
		if not plant_intact(j):damaged.append(j)
	verify("palm_return",damaged.is_empty() and shop.green.tree_count==0,{"remaining":shop.green.tree_count,"faults":damaged})
	await qa.snap("palm_restored",12)
