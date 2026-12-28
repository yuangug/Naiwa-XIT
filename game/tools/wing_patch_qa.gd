extends "res://tools/actions.gd"
# Playable input and capture checks. Only active when launched with --qa.
var q
var sky
var gun

func run(parent,plan):
	qa=parent;g=qa.g;hero=g.player;shop=g.arena;cam=g.cam;school=g.campus;data=qa.test_status
	q=hero.wing;sky=shop.sky;gun=shop.wing_gun
	g.dispatch("quality2");g.dispatch("mode1")
	g.start_game()
	await hold(9)
	g.test_real_input=true
	tap(KEY_8);await hold(9);clear_hints()
	match plan:
		"ripple":await ripple()
		"roll":await turns()
		"gunner":await gunner()
		"aerobatics":await combined()
		"ripplefilm":await film()
	g.test_real_input=false

func click():
	button(MOUSE_BUTTON_LEFT,true)
	button(MOUSE_BUTTON_LEFT,false)

func start_high(height=146.,angle=.743):
	tap(KEY_R)
	hero.set_spawn(Vector3(-150.,height,92.),angle,4)
	cam.alternate=0;cam.focus_aim=false;cam.align(hero.heading,-.258);cam.delay=.22
	await hold(8);clear_hints()

func ripple():
	for k in 3:
		await start_high(109.)
		tap(KEY_5+k)
		button(MOUSE_BUTTON_RIGHT,true)
		await hold(6);clear_hints()
		var expected=[8,12,5][k]
		var sent=0
		var beats=[]
		var first_tick=Engine.get_physics_frames()
		var open=true
		var shots_ok=true
		var last_cam=cam.position
		var max_step=.0
		var middle=false
		click()
		for t in 116:
			await hold(1)
			if t==14:
				tap(KEY_5+(k+1)%3)
				click()
			if sky.remaining>0 and sky.released>=1 and t>=10:open=open and q.bay>.78
			if sent<sky.emitted:
				beats.append(Engine.get_physics_frames()-first_tick)
				sent=sky.emitted
			for e in sky.airborne:shots_ok=shots_ok and e[2]==k
			if t>10 and cam.observing_drop:
				middle=true;max_step=maxf(max_step,cam.position.distance_to(last_cam))
			last_cam=cam.position
		var length=sky.first.distance_to(sky.origin)
		verify("pattern_"+str(k),sent==expected and sky.batch==1 and sky.pattern==k and sky.remaining==0 and open and shots_ok and beats.size()==expected and length>42.,{emitted=sent,beat_ticks=beats,spread=length,bay=open,types=shots_ok})
		verify("lens_"+str(k),middle and max_step<6.5,{follow=middle,max_step=max_step})
		await hold(117)
		verify("land_"+str(k),sky.airborne.is_empty() and sky.arrivals==expected and sky.connected==expected and sky.in_flight==0 and sky.charge<=0. and q.bay<.01 and not cam.observing_drop,{hits=sky.arrivals,live=sky.airborne.size(),current=sky.connected,misses=shop.failed_shots})
		click()
		await hold(15)
		verify("next_"+str(k),sky.batch==2 and sky.pattern==(k+1)%3 and sky.released>0 and sky.remaining>0)
		tap(KEY_R);await hold(5)
		verify("clean_"+str(k),is_restored() and sky.airborne.is_empty() and sky.remaining==0 and sky.charge==0. and sky.emitted==0 and q.bay==0.)
		button(MOUSE_BUTTON_RIGHT,false)
	await start_high()
	tap(KEY_6)
	button(MOUSE_BUTTON_LEFT,true)
	await hold(181)
	button(MOUSE_BUTTON_LEFT,false)
	verify("one_per_press",sky.batch==1 and sky.emitted==12 and not sky.remaining,{batches=sky.batch,emitted=sky.emitted})
	tap(KEY_R)
	click();await hold(21)
	var n=sky.emitted
	tap(KEY_ESCAPE);await hold(30)
	var frozen=sky.emitted==n and sky.remaining==12-n
	tap(KEY_ESCAPE);await hold(6)
	verify("paused_queue",n>0 and n<12 and frozen and sky.emitted>n,{paused=n,resumed=sky.emitted})
	tap(KEY_Y);var old=sky.emitted
	await hold(30)
	verify("slow_queue",g.slow_motion and sky.emitted>old and sky.emitted-old<=3,{before=old,after=sky.emitted})
	tap(KEY_Y);tap(KEY_1);old=sky.emitted;await hold(25)
	verify("switch_stops_drop",hero.mode==0 and sky.emitted==old and sky.remaining==0 and q.bay<.01)
	await start_high(104.)
	tap(KEY_5);button(MOUSE_BUTTON_RIGHT,true);clear_hints()
	await take("01_ready",3)
	click();await hold(32);await take("02_ripple")
	await hold(35);await take("03_train")
	await hold(66);await take("04_wave")
	await hold(39);await take("05_echo")
	tap(KEY_R);button(MOUSE_BUTTON_RIGHT,false)
	await hold(10);tap(KEY_F1);await take("06_guide",5)

func single(keycode):
	key(KEY_SHIFT,true)
	key(keycode,true)
	await hold(4)
	key(keycode,false)
	key(KEY_SHIFT,false)

func turns():
	for side in [-1,1]:
		await start_high()
		var y0=hero.position.y
		var peak_step=.0
		var peak_cam=.0
		var inverted=1.
		var start=q.roll_phase
		var low=hero.position.y
		var time=0
		await single(KEY_A if side<0 else KEY_D)
		var pushed=q.roll_auto
		var previous=hero.basis
		var old_view=cam.basis
		for i in 198:
			await hold(1)
			var rotation=previous.get_rotation_quaternion().angle_to(hero.basis.get_rotation_quaternion())
			peak_step=maxf(peak_step,rotation)
			peak_cam=maxf(peak_cam,old_view.get_rotation_quaternion().angle_to(cam.basis.get_rotation_quaternion()))
			inverted=minf(inverted,hero.basis.y.y)
			low=minf(low,hero.position.y)
			old_view=cam.basis
			previous=hero.basis
			if q.roll_count==1 and time==0:time=i+5
		verify("circle_"+str(side),pushed and q.roll_count==1 and absf(q.roll_phase-start-TAU*side)<.003 and absf(q.bank)<.01 and inverted<-.952 and peak_step<.091 and peak_cam<.129 and q.crash_left==0. and not q.stalled and time>90 and time<174,{turns=q.roll_count,turn_deg=rad_to_deg(q.roll_phase-start),bank=rad_to_deg(q.bank),inverted=inverted,height_lost=y0-low,step=peak_step,camera_step=peak_cam,ticks=time,auto=pushed})
		await hold(58)
		verify("trim_"+str(side),y0-hero.position.y<10. and absf(hero.velocity.y)<.22,{dh=y0-hero.position.y,climb=hero.velocity.y})
		await take("circle_"+str(side))
	await start_high()
	key(KEY_D,true)
	await hold(333)
	var amount=q.roll_phase
	var turns_done=q.roll_count
	key(KEY_D,false)
	await hold(40)
	verify("continuous",turns_done>=2 and amount>2.*TAU and q.roll_count>=2 and not q.stalled and absf(q.roll_rate)<.095 and hero.mode==4,{turns=turns_done,deg=rad_to_deg(amount),rate=q.roll_rate,y=hero.position.y})
	await start_high()
	key(KEY_SHIFT,true);key(KEY_A,true)
	await hold(298)
	var one=q.roll_count
	key(KEY_A,false);key(KEY_SHIFT,false)
	await hold(3)
	verify("single_latch",one==1 and absf(q.bank)<.019 and absf(q.roll_phase+TAU)<.02,{rolls=one,bank=q.bank})
	await single(KEY_D);await hold(27)
	key(KEY_A,true);await hold(3)
	verify("opposite_cancels",not q.roll_auto and q.roll_count==1)
	key(KEY_A,false)
	tap(KEY_9);await hold(6);await single(KEY_D);await hold(59)
	verify("wheels_level",hero.grounded and not q.roll_auto and absf(q.bank)<.01 and q.roll_count==0)
	await start_high()
	await take("00_before")
	await single(KEY_D)
	for row in [[31,"01_right"],[31,"02_invert"],[37,"03_three_quarters"],[43,"04_done"]]:
		await hold(row[0]);await take(row[1])
	tap(KEY_V);tap(KEY_V);await hold(11)
	await single(KEY_A);await hold(61)
	await take("05_inside")
	verify("cockpit",cam.alternate==2 and cam.global_basis.y.y<-.85 and not hero.rig.visible and hero.global_basis.y.y<-.85,{hull=hero.basis.y.y,cam=cam.global_basis.y.y})

func gunner():
	await start_high()
	tap(KEY_7)
	cam.align(hero.heading+1.25,-.295);cam.delay=4.
	cam.step(.017,true)
	await hold(2)
	key(KEY_CTRL,true)
	await hold(2)
	var dot_axis=gun.forward.dot(-hero.global_basis.z)
	var dot_obs=gun.forward.dot(-cam.global_basis.z)
	var moving=shop.rockets.size()==1 and shop.rockets[0][1].normalized().dot(-hero.global_basis.z)>.9999
	verify("fixed_forward",moving and gun.shots==1 and dot_axis>.9999 and dot_obs<.63,{axis=dot_axis,observer=dot_obs,flying=shop.rockets.size(),shot=gun.shots})
	await hold(40)
	key(KEY_CTRL,false);await hold(1)
	var count=gun.shots
	verify("ports",gun.left>=4 and gun.right>=3 and absi(gun.left-gun.right)<=1 and count>=7 and count<=9 and shop.weapon==2 and not gun.firing and sky.emitted==0,{left=gun.left,right=gun.right,events=count})
	await hold(92)
	verify("key_up",gun.shots==count and shop.rockets.is_empty() and gun.hits==0 and not gun.flashes[0].visible and not gun.flashes[1].visible)
	await start_high(137.,0.)
	for side in [-1.,1.]:
		var base=hero.global_position+hero.global_basis*Vector3(gun.WIDTH*side,gun.PORT_Y,-57.)
		shop.crate(base,Basis.IDENTITY,2)
	key(KEY_CTRL,true);await hold(23);key(KEY_CTRL,false)
	await hold(6)
	verify("contact",gun.hits>=2 and shop.broken_crates>=2 and shop.projectiles_hit>=2,{impacts=gun.hits,released=gun.shots,crates=shop.broken_crates})
	tap(KEY_R);await hold(4)
	verify("contact_restore",is_restored() and gun.shots==0 and gun.hits==0)
	key(KEY_CTRL,true);await hold(17)
	tap(KEY_R);await hold(28)
	verify("reset_held",gun.shots==0 and shop.rockets.is_empty() and not gun.firing and shop.shots==0,{rounds=gun.shots,props=shop.rockets.size()})
	key(KEY_CTRL,false);await hold(4);key(KEY_CTRL,true);await hold(12)
	verify("reset_rearm",gun.shots>0 and gun.firing)
	key(KEY_CTRL,false);await hold(2);tap(KEY_TAB)
	await hold(6);key(KEY_CTRL,true);click();await hold(23)
	verify("daily_locked",hero.mode==4 and not shop.enabled and sky.emitted==0 and gun.shots==0 and not gun.mount.visible and shop.rockets.is_empty())
	key(KEY_CTRL,false);tap(KEY_TAB);tap(KEY_9);await hold(9)
	key(KEY_CTRL,true);click();await hold(22)
	verify("taxi_locked",hero.grounded and not gun.firing and gun.shots==0 and sky.emitted==0)
	key(KEY_CTRL,false);await hold(3)
	await start_high(116.)
	tap(KEY_6);clear_hints()
	key(KEY_CTRL,true);click();await hold(27)
	await take("01_stream")
	verify("shared",gun.firing and gun.shots>=4 and shop.weapon==1 and sky.pattern==1 and sky.released>=3 and sky.remaining>0,{n=gun.shots,other=sky.released})
	button(MOUSE_BUTTON_RIGHT,true);await hold(9)
	verify("no_redirection",cam.wing_under and gun.forward.dot(-hero.basis.z)>.999 and absf(gun.forward.dot(-cam.basis.z))<.12)
	button(MOUSE_BUTTON_RIGHT,false)
	tap(KEY_V);tap(KEY_V);await hold(12)
	await take("02_front")
	tap(KEY_V);cam.align(hero.heading+.864,-.422);cam.zoom=.704;cam.delay=9.;cam.step(.014,true)
	g.photo=true
	await hold(12);await take("03_ports")
	cam.align(hero.heading+2.69,-.251);cam.zoom=.653;cam.delay=9.;cam.step(.014,true)
	await hold(5);await take("04_nose")
	g.photo=false
	key(KEY_CTRL,false);tap(KEY_R);await hold(6)
	tap(KEY_4);await hold(7)
	key(KEY_CTRL,true);await hold(12)
	verify("glider_key",hero.mode==3 and hero.ascent<-.1 and gun.shots==0 and not gun.mount.visible,{rise=hero.ascent})
	key(KEY_CTRL,false)

func combined():
	await start_high(133.,-.81)
	key(KEY_CTRL,true)
	await single(KEY_D)
	await hold(20);click()
	var n=0
	var worst=1.
	var streaks=0
	var banked=0
	for i in 181:
		await hold(1)
		if gun.shots>n:
			worst=minf(worst,gun.forward.dot(-hero.global_basis.z))
			if hero.global_basis.y.y<-.48:banked+=1
			n=gun.shots
		streaks=maxi(streaks,shop.rockets.size())
	key(KEY_CTRL,false);await hold(94)
	verify("combined",worst>.999 and banked>4 and q.roll_count==1 and q.crash_left==0. and sky.emitted==8 and sky.arrivals==8 and gun.shots>=35 and not gun.firing and shop.rockets.is_empty() and streaks<=16,{axis=worst,turns=q.roll_count,shots=gun.shots,inverted=banked,emitted=sky.emitted,landed=sky.arrivals,max_tracers=streaks})
	tap(KEY_R);await hold(3)
	verify("combined_restore",is_restored() and sky.airborne.is_empty() and gun.shots==0 and sky.emitted==0)
	tap(KEY_TAB);await hold(9)
	await single(KEY_A);await hold(168)
	verify("roll_daily",not shop.enabled and q.roll_count==2 and absf(q.bank)<.011 and hero.mode==4 and not q.stalled)
	tap(KEY_TAB);await hold(7)
	tap(KEY_8);await hold(6)
	key(KEY_CTRL,true);click();await hold(19)
	tap(KEY_ESCAPE);var n0=gun.shots;var n1=sky.emitted
	await hold(43)
	verify("all_paused",g.show=="pause" and gun.shots==n0 and sky.emitted==n1)
	key(KEY_CTRL,false);tap(KEY_ESCAPE);await hold(6)
	verify("released_in_pause",gun.shots==n0 and not gun.firing and sky.emitted>n1,{last=n0,now=gun.shots})
	tap(KEY_R);await hold(2)
	tap(KEY_CTRL)
	key(KEY_SHIFT,true);tap(KEY_A);key(KEY_SHIFT,false)
	await hold(5)
	verify("quick_chords",q.roll_auto and gun.shots==1 and not gun.firing,{auto=q.roll_auto,shots=gun.shots})
	tap(KEY_R)

func scene(where:Vector3,h:float,orbit:float,up:float,zoom:float,day:int,hud:bool,pattern:int=0):
	key(KEY_CTRL,false);button(MOUSE_BUTTON_RIGHT,false)
	tap(KEY_R)
	hero.set_spawn(where,h,4)
	g.photo=not hud
	school.set_light(day)
	tap(KEY_5+pattern);clear_hints()
	cam.align(h+orbit,up);cam.zoom=zoom;cam.delay=24.;cam.step(.017,true)
	await hold(11)

func pan(n,a,b,c,d,e,f):
	for i in n:
		var t=smoothstep(.0,1.,float(i)/float(n-1))
		cam.yaw=hero.heading+lerpf(a,b,t)
		cam.pitch=lerpf(c,d,t)
		cam.zoom=lerpf(e,f,t)
		await hold(1)

func film():
	g.actor_index(0)
	await scene(Vector3(-377.,81.,153.),1.237,2.69,-.279,.713,0,false)
	slate("intro")
	await pan(100,2.69,.914,-.279,-.407,.713,.913)
	key(KEY_CTRL,true)
	await pan(87,.914,.546,-.407,-.524,.913,1.072)
	key(KEY_CTRL,false);await hold(17)
	slate("intro_end")
	await scene(Vector3(72.,115.,183.),-.807,.0,-.19,1.1,0,true)
	cam.delay=.03
	slate("bank")
	g.ui.notice("Shift + D   ·   向右横滚一圈",1.62)
	await hold(29);await single(KEY_D)
	await hold(37);key(KEY_CTRL,true);await hold(117);key(KEY_CTRL,false);await hold(42)
	verify("film_roll",q.roll_count==1 and gun.shots>17 and q.crash_left==.0,{roll=q.roll_count,shots=gun.shots})
	slate("bank_end")
	await scene(Vector3(-372.,83.,105.),1.088,.0,-.223,1.,1,true)
	tap(KEY_V);tap(KEY_V);await hold(6);clear_hints()
	slate("nose")
	g.ui.notice("Ctrl   ·   前射机枪",1.54)
	await hold(17);key(KEY_CTRL,true);await hold(52)
	key(KEY_CTRL,false);await hold(14);key(KEY_CTRL,true)
	await hold(61);key(KEY_CTRL,false);await hold(23)
	slate("nose_end")
	await scene(Vector3(-136.,123.,88.),.674,.375,-.505,1.11,0,true)
	slate("train")
	g.ui.notice("左键单击连投   ·   右键俯视",1.67)
	await hold(33);click();await hold(20)
	button(MOUSE_BUTTON_RIGHT,true)
	await hold(119);slate("arriving")
	# Follow the final orb until it reaches the scene, including a longer fall
	# after earlier impacts have opened a surface. Never restore partway through.
	var elapsed=0
	while (sky.remaining>0 or sky.in_flight>0) and elapsed<270:
		await hold(1)
		elapsed+=1
	slate("all_landed")
	verify("film_ripple",sky.emitted==8 and sky.arrivals==8 and sky.airborne.is_empty() and sky.remaining==0,{emitted=sky.emitted,hits=sky.arrivals,extra=elapsed})
	await hold(38);tap(KEY_R);await hold(36)
	verify("film_restore",is_restored() and sky.airborne.is_empty() and sky.emitted==0 and q.bay<.01)
	button(MOUSE_BUTTON_RIGHT,false);await hold(19)
	slate("train_end")
	await scene(Vector3(-290.,109.,151.),1.034,1.29,-.234,1.356,1,false,1)
	slate("chain")
	await hold(22);click()
	await pan(138,1.29,.761,-.234,-.132,1.356,1.826)
	slate("chain_end")
	await scene(Vector3(-175.,99.,133.),.582,.0,-.217,.92,3,true,1)
	button(MOUSE_BUTTON_RIGHT,true);await hold(6);clear_hints()
	slate("triple")
	await hold(21);click();await hold(219)
	verify("film_triple",sky.emitted==12 and sky.arrivals==12,{hits=sky.arrivals})
	slate("triple_end")
	await scene(Vector3(-310.,104.,119.),1.013,-.226,-.416,1.07,3,false,2)
	await hold(3)
	slate("finish")
	await hold(17);key(KEY_CTRL,true)
	await hold(24);await single(KEY_A);await hold(14);click()
	await hold(98);key(KEY_CTRL,false);await hold(42)
	await pan(126,-.226,.696,-.416,-.288,1.07,.886)
	verify("film_combined",sky.emitted==5 and sky.arrivals==5 and q.roll_count==1 and gun.shots>22 and q.crash_left==0.,{turns=q.roll_count,hits=sky.arrivals,gun=gun.shots})
	slate("finish_end")
	await hold(6);tap(KEY_R)
