extends "res://tools/actions.gd"
const Driver=preload("res://tools/city_steer.gd")
func run(core,plan):
	qa=core;g=core.g;school=g.campus;hero=g.player;cam=g.cam;shop=g.arena;data=qa.test_status
	g.dispatch("mode0");g.start_game()
	await hold(6)
	if plan=="citylook":await views()
	elif plan=="cityui":await controls_city()
	elif plan=="citygates":await gates_city()
	elif plan=="cityblade":await gates_city(2)
func views():
	g.photo=true
	cam.set_process(false)
	g.present("pause")
	g.ui.visible=false
	for gate in school.city.gates:
		var k=int(gate.gate)
		var data0=gate.ex
		var trail=data0.path
		var mid=Vector3(gate.center[0],0.,gate.center[1])
		var floor_hit=school.cast(mid+Vector3.UP*45.,mid+Vector3.DOWN*36.,64)
		if floor_hit:mid.y=floor_hit.position.y
		var toward=[Vector3.ZERO,Vector3(.569,0.,.822),Vector3(.569,0.,.822),Vector3(.112,0.,-.994),Vector3(-.993,0.,-.122)][k]
		var home=mid-toward*[0.,17.7,23.,9.5,42.6][k]
		school.recenter(home)
		await shot("g%d_in"%k,home-toward*10.+Vector3.UP*3.8,mid)
		await shot("g%d_back"%k,mid+toward*13.+Vector3.UP*4.18,home+Vector3.UP*1.27)
		await shot("g%d_air"%k,mid+toward*40.+Vector3.UP*88.+toward.cross(Vector3.UP)*17.,home)
		var a=trail[trail.size()-103];var b=trail.back()
		var road=school.cast(Vector3(a[0],47.,a[1]),Vector3(a[0],-33.,a[1]),64)
		if road:await shot("g%d_street"%k,road.position+Vector3.UP*3.12,Vector3(b[0],road.position.y,b[1]))
	await shot("city_01",Vector3(-605.,301.,477.),Vector3(-662.,0.,129.))
	await shot("city_02",Vector3(427.,172.,-221.),Vector3(165.,0.,-697.))
	await shot("city_03",Vector3(300.,167.,1014.),Vector3(45.,0.,92.))
	await shot("city_04",Vector3(64.,1470.,1935.),Vector3(-160.,0.,-152.))
	g.ui.visible=true
func shot(k,p,target):
	cam.position=p
	cam.look_at(target,Vector3.UP)
	cam.fov=64.
	await take(k,5)

func controls_city():
	g.home();await take("00_home",5)
	g.handle_key(KEY_J);await take("01_city_map",5)
	verify("map_home",g.show=="city" and school.city.roads.size()==798)
	for n in 4:
		g.handle_key(KEY_F5+n)
		await hold(6);await take("02_out"+str(n))
		verify("gate_"+str(n),hero.mode==1 and hero.grounded and g.show=="" and g.city_start==n,pos(hero.position))
		g.handle_key(KEY_J);await hold(2);g.dispatch("road_"+str(n+4))
		await hold(6);await take("03_in"+str(n))
		verify("return_"+str(n),hero.mode==1 and hero.grounded and g.show=="" and g.city_start==n+4 and not school.city.inside(hero.position),pos(hero.position))
		g.handle_key(KEY_G);await hold(4)
		verify("recover_"+str(n),hero.grounded and not school.city.inside(hero.position),pos(hero.position))
	g.handle_key(KEY_J);await take("04_from_car",4)
	g.handle_key(KEY_M);await take("05_campus",3)
	verify("to_campus",g.show=="map")
	g.handle_key(KEY_J);await hold(2)
	g.handle_key(KEY_J);await hold(2)
	verify("resume_drive",g.show=="" and hero.mode==1)
	school.set_light(3);await take("06_night",14)
	g.handle_key(KEY_9);await hold(5);await take("07_strip")
	verify("moved_strip",hero.mode==4 and absf(hero.position.z-2720.)<.4,pos(hero.position))
	g.handle_key(KEY_F8);await hold(5)
	verify("air_to_drive",hero.mode==1 and hero.grounded and g.city_start==3)
	g.handle_key(KEY_TAB);await hold(4);g.handle_key(KEY_R);await hold(6)
	verify("sandbox_recover",hero.mode==1 and shop.enabled and hero.grounded)
func gates_city(mode:int=1):
	for n in 4:
		var gate=school.city.gates[n]
		for back in 2:
			var code="G"+str(n+1)+("_in" if back else "_out")
			var runner=Driver.new()
			runner.start(gate.enter if back else gate.ex,code,11.3 if mode==1 else 6.1,mode)
			g.dispatch("road_"+str(n+back*4))
			if mode!=1:g.ride(mode)
			await hold(2)
			var current=0
			while not runner.finished:
				g.move_data=runner.input(hero)
				await get_tree().physics_frame
				runner.observe(hero)
				if current<3 and runner.at>=runner.path.size()*[.14,.37,.818][current]:
					current+=1
					await take(code+str(current),1)
			stop()
			verify(code,hero.mode==mode and runner.fail=="" and not runner.hit and runner.ground==0 and runner.jump<.145,runner.report)
