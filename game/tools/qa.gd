extends Node
var g
var directory=""
var pictures=[]
var test_status={}
func wait_draw(n=5):
	for i in n:await get_tree().process_frame
func hold(n=6):
	for i in n:await get_tree().physics_frame
func snap(k,n=6):
	await wait_draw(n)
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var im=get_viewport().get_texture().get_image()
	if im.save_jpg(directory+"/"+k+".jpg",.945)!=OK:print("SCREEN ERROR ",k)
	pictures.append(k)
	print("CAPTURE ",k," ",Engine.get_frames_per_second()," fps ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
func run(parent,plan):
	g=parent
	directory=ProjectSettings.globalize_path("res://../checks/game/"+plan) if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("Test_"+plan)
	DirAccess.make_dir_recursive_absolute(directory)
	print("RUN ",plan," ",directory," | frame ",DisplayServer.window_get_size()," | render scale ",get_viewport().scaling_3d_scale)
	await wait_draw(6)
	if plan=="red382":
		var red=load("res://tools/red_qa.gd").new()
		add_child(red)
		await red.run(self)
		return
	if plan.begins_with("perf_"):
		var bench=load("res://tools/perf.gd").new()
		add_child(bench)
		await bench.run(g,plan)
		return
	elif plan in ["update","update_live"]:
		var check=load("res://tools/update_qa.gd").new()
		add_child(check)
		await check.run(self,plan)
	elif plan in ["party","partyhost","partyclient","partyfull"]:
		var check=load("res://tools/party_qa.gd").new()
		add_child(check)
		await check.run(self,plan)
	elif plan=="foley371":
		var sound_check=load("res://tools/plant_audio_qa.gd").new()
		add_child(sound_check)
		await sound_check.run(self,plan)
	elif plan=="menus":
		for i in g.home_positions.size():
			g.home_scene(i);await snap("home"+str(i))
		g.dispatch("actors");await snap("actors")
		g.dispatch("pick2");g.dispatch("help");await snap("help")
		g.dispatch("back");g.dispatch("about");await snap("about")
		g.dispatch("back");g.dispatch("mode0");g.dispatch("start")
		await snap("walk")
		g.dispatch("map");await snap("map")
		g.dispatch("goto7");await snap("hall")
		g.present("pause");await snap("pause")
		g.dispatch("back");g.dispatch("map");g.dispatch("goto0")
		g.ride(1);await snap("car")
		g.ride(2);await snap("loader")
		g.ride(3);await snap("flight")
		g.dispatch("home");g.dispatch("mode1");g.dispatch("start")
		await snap("sbox")
		g.pulse();await snap("sbox_blast")
		await hold(54);await snap("sbox_after")
		print("HITCOUNT ",g.arena.counter)
		test_status["menu_launcher"]={"passed":g.arena.counter>0,"info":g.arena.counter}
		g.handle_key(KEY_R);g.dispatch("map");g.dispatch("goto10");await snap("lib")
		g.pulse();await hold(26);await snap("lib_blast");print("HITCOUNT ",g.arena.counter)
		test_status["after_map"]={"passed":g.arena.counter>0,"info":g.arena.counter}
		await hold(20)
	elif plan in ["material37","impactreturn","campuslife","laptest","livingui","liferecords","lifestops","desks","lifekeys"]:
		var lives=load("res://tools/life_qa.gd").new()
		add_child(lives)
		await lives.run(self,plan)
	elif plan=="spots":
		g.dispatch("start")
		for i in g.route.spots.size():
			g.warp(i);await hold(4);await snap("s%02d"%i,3)
	elif plan in ["ripple","roll","gunner","ripplefilm","aerobatics"]:
		var patch=load("res://tools/wing_patch_qa.gd").new()
		add_child(patch)
		await patch.run(self,plan)
	elif plan.begins_with("inner"):
		var check=load("res://tools/interior_qa.gd").new()
		add_child(check)
		await check.run(self,plan)
	elif plan.begins_with("city"):
		var survey=load("res://tools/city_qa.gd").new()
		add_child(survey)
		await survey.run(self,plan)
	elif plan in ["hangar","wing","wingcam","airfilm","flightdeck","allpads","sortie"]:
		var check=load("res://tools/wing_qa.gd").new()
		add_child(check)
		await check.run(self,plan)
	elif plan in ["orbit","wetfilm","shore","wading","lakes","water","greens","targets","objects","weapons","mobility","ram","search","tour","clip","full","rates","bench","recovery","controls","street","filming","flight","preview","ramp"]:
		var suite=load("res://tools/actions.gd").new()
		add_child(suite)
		await suite.run(self,plan)
	else:await snap("test")
	var f=FileAccess.open(directory+"/results.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({images=pictures,tests=test_status,visits=g.route.gains,device=RenderingServer.get_video_adapter_name()}))
	f.close()
	print("TEST_DONE ",plan," ",pictures.size())
	g.quit_game()
