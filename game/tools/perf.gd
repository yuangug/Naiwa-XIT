extends Node
var game
var rows=[]
var times=[]
var label=""
var prev
var count=0
var plan=""
func time(tag,frames):
	label=tag
	for i in frames:
		await get_tree().process_frame
		var t=Time.get_ticks_usec()
		rows.append([tag,(t-prev)/1000.,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),Performance.get_monitor(Performance.TIME_PROCESS)*1000.,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.,RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1000000.])
		prev=t
		count+=1
	print("PERF ",tag," ",frames," seq ",count," removed ",game.arena.atlas.broken," active ",game.campus.range_tree," dirty ",game.arena.atlas.dirty.size())
func input(z):
	game.move_data={x=0.,z=z,view=game.cam.yaw,jump=false,fast=false,brake=false,rise=0.}
func run(g,which):
	plan=which
	game=g
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	seed(1091);game.arena.rng.seed=92
	prev=Time.get_ticks_usec()
	await time("home",42)
	game.preferred=true
	game.start_game()
	await time("enter",26)
	await time("idle",120)
	game.pulse()
	await time("rocket",140)
	game.pulse()
	await time("second",126)
	game.handle_key(KEY_R)
	await time("reset",28)
	game.ride(1)
	await time("roadster",45)
	input(1.)
	await time("drive",100)
	input(0.)
	await time("stop",82)
	game.handle_key(KEY_R)
	game.warp(0)
	game.ride(1)
	input(1.)
	await time("road",177)
	input(0.)
	game.ride(3)
	await time("glide",38)
	var f=FileAccess.open(OS.get_environment("TEMP")+"/xitweb-1228/validation/"+plan+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()
	print('PERFDONE ',plan,' ',count,' rebuilt ',game.arena.atlas.rebuilds,' largest ',game.arena.atlas.max_tile)
	get_tree().quit()
