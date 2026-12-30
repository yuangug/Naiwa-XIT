extends Node
class Lens extends Camera3D:
	var reduce=false
var g
var s
var w
var cam
var folder
var failed=0
var shots={}
var starts={}
func wait_frames(n):
	for i in n:await get_tree().process_frame
func ok(a,b):
	print("RAIN_CHECK ",a," ",b)
	if not b:failed+=1
func capture(label,n=5):
	await wait_frames(n)
	await RenderingServer.frame_post_draw
	var im=get_viewport().get_texture().get_image()
	var write=im.save_jpg(folder+"/"+label+".jpg",.964)
	ok("save_"+label,write==OK)
	shots[label]=[w.intensity,w.wet,w.pool,w.covered,Engine.get_frames_per_second(),s.time_id,w.outside,cam.position]
	print("RESULT ",label," ",shots[label])
func spot(place,tilt=0.):
	if not place in g.tour.stops:return false
	var arrived=g.tour.go(g,place)
	g.ui.visible=false
	cam.on_foot_eyes=true
	cam.delay=100.
	cam.pitch+=tilt
	await wait_frames(5)
	return arrived
func run(parent,_plan):
	g=parent;s=g.campus;w=g.weather;cam=g.cam
	folder=OS.get_environment("XIT_TAKE")
	if not folder.is_absolute_path():get_tree().quit(11);return
	DirAccess.make_dir_recursive_absolute(folder)
	g.dispatch("mode0");g.start_game();s.settings(2)
	await wait_frames(9)
	await spot("rc_pattern",-.12)
	await capture("00_sunny")
	cam.pitch-=.74
	await capture("dry_close",6)
	g.handle_key(KEY_COMMA)
	ok("key",w.enabled)
	await capture("dry_hit",17)
	cam.pitch+=.74
	await capture("01_start",7)
	await capture("02_full",142)
	ok("wet",w.wet>.995 and w.pool>.995 and w.intensity>.995 and w.fall.visible and w.ambience.playing)
	cam.pitch-=.74
	await capture("wet_hit",6)
	await capture("wet_next",2)
	cam.pitch+=.74
	await spot("rc_museum",-.31)
	await capture("03_museum")
	await spot("rc_field",-.23)
	await capture("04_mosaic")
	await spot("rc_pool",-.09)
	await capture("05_pond")
	await spot("l_foyer",-.21)
	await capture("06_foyer",30)
	ok("sheltered",w.covered>.74)
	await spot("rc_pattern",-.121)
	s.set_light(3)
	await capture("07_night",32)
	g.present("help");g.ui.visible=true
	await capture("08_controls")
	g.present("");g.ui.visible=false
	g.dispatch("weather")
	ok("menu_toggle",not w.enabled)
	await capture("09_pools",50)
	ok("after_rain",w.intensity<.01 and w.pool>.34)
	w._process(15.)
	await wait_frames(4)
	ok("dry",w.idle and not w.ambience.playing and not w.fall.visible and w.wet==0.)
	await capture("12_clear",9)
	g.present("pause");g.photo=true
	var lens=Lens.new()
	lens.far=4800.;lens.fov=54.
	add_child(lens);lens.make_current()
	var eyes=[
		["13_reading",Vector3(37.,61.,196.),Vector3(-93.,10.,73.)],
		["14_west",Vector3(-340.,77.,217.),Vector3(-416.,26.,35.)],
		["15_field",Vector3(-194.,125.,341.),Vector3(-213.,8.,144.)],
		["16_axis",Vector3(39.,72.,179.),Vector3(-3.,-1.,61.)]]
	for view in eyes:
		lens.position=view[1];lens.look_at(view[2])
		s.recenter(lens.position);g.tour.illuminate(lens.position)
		await capture(view[0],10)
	lens.queue_free();cam.make_current()
	g.photo=false;g.present("")
	g.handle_key(KEY_T)
	ok("sun",s.time_id==0)
	for k in 3:g.handle_key(KEY_T)
	ok("rain_cycle",s.time_id==2 and w.enabled)
	await capture("10_day",135)
	g.handle_key(KEY_T)
	ok("rain_dark",s.time_id==3 and w.enabled)
	s.settings(1)
	await spot("rc_museum",-.32)
	await capture("11_lamps")
	g.handle_key(KEY_T)
	ok("dry_night",s.time_id==3 and not w.enabled)
	var report=FileAccess.open(folder+"/check.json",FileAccess.WRITE)
	report.store_string(JSON.stringify([failed,shots]))
	report.close()
	print("RAIN_FINISHED ",failed)
	get_tree().quit(failed)
