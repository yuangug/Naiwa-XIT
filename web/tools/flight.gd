extends Node
class Lens extends Camera3D:
	var reduce=false
var g
var s
var lens
var step=0.
var track=0
var recording=false
var timeline=[]
func draw():
	var u=step
	# B camera picks up at blue hour, above the Taiji slabs.
	if track==4:
		u=.232+.768*clampf((step*329.-165.)/164.,0.,1.)
	var x=1.-pow(1.-u,1.45)
	var left=1.-x
	var focus=Vector3(-25.02,-2.81,104.36)
	var a=Vector3(-16.39386,-1.314,103.9407)
	var eye:Vector3
	var look:Vector3
	var angle=.0
	match track:
		0:
			eye=a+Vector3(13.,0.,36.)*left+Vector3(5.,0.,-3.)*sin(x*PI)+Vector3.UP*(64.*pow(left,2.88)-.50*x)
			look=Vector3(-34.,3.,53.).lerp(Vector3(-30.,-1.18,98.),x)
			look.y-=maxf(0.,x-.70)*5.2
			angle=.045*left
		1,4:
			eye=focus+Vector3(5.+4.6*x,.91+51.*pow(left,2.43),1.+11.*left-1.*x)
			look=focus+Vector3(-6.+2.1*x,.12+2.*left,-13.+11.7*x)
			angle=.122*left
		2:
			eye=Vector3(-102.,1.96,-79.)+Vector3(17.,0.,13.)*left+Vector3.UP*34.*pow(left,2.87)
			look=Vector3(-109.,4.1,-97.)+Vector3(0.,0.,-4.)*left
			look.y-=2.32*x
			angle=-.07*left
		3:
			eye=Vector3(36.,-1.81,121.)+Vector3(22.,0.,31.)*left-Vector3(5.,0.,-3.)*sin(x*PI)+Vector3.UP*52.*pow(left,2.41)
			look=Vector3(8.,.3,78.).lerp(Vector3(25.,-2.47,108.),x)
			angle=.053*left
	if track==4 and step*329.<164.5:
		var t=step*329./165.
		var home=Vector3(35.512,0.,109.459)
		eye=home+Vector3(45.+24.*t,108.-32.*t,117.-47.*t)
		look=Vector3(-29.,13.,55.).lerp(Vector3(-36.,6.,59.),t)
		angle=-.043+.071*t
	lens.position=eye
	lens.look_at(look)
	lens.fov=lerpf(59.,73.,x)
	if track==4 and step*329.<164.5:lens.fov=64.-2.*step
	lens.rotate_object_local(Vector3.FORWARD,angle)
	g.weather.film=step
	if track==4:
		g.weather.film=clampf(step*1.194,0.,.502) if step<.5 else .502+.498*(step-.5)*2.
	s.recenter(eye)
	g.tour.illuminate(eye)
	s.water.draw(lens)
func _process(dt):
	if recording:
		draw()
		s.passers.tick(dt)
func run(parent,plan):
	g=parent;s=g.campus
	process_priority=210
	var film=plan=="stormfilm"
	var place=OS.get_environment("XIT_TAKE")
	if not place.is_absolute_path():get_tree().quit(1);return
	DirAccess.make_dir_recursive_absolute(place)
	g.dispatch("mode0");g.start_game()
	s.settings(2)
	g.ui.visible=false;g.player.visible=false
	g.present("pause")
	g.photo=true
	g.arena.mount.visible=false
	var win=get_window()
	win.size=Vector2i(540,960)
	win.content_scale_size=Vector2i(1440,2560) if film else Vector2i(540,960)
	win.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	win.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	for k in 4:await get_tree().process_frame
	var vp=get_viewport()
	vp.scaling_3d_scale=1.
	vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	vp.msaa_3d=Viewport.MSAA_4X if film else Viewport.MSAA_2X
	lens=Lens.new()
	lens.near=.077;lens.far=4800.;lens.keep_aspect=Camera3D.KEEP_HEIGHT
	add_child(lens)
	lens.make_current()
	s.set_light(0)
	g.weather.film=0.
	var routes=[1]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--route="):routes=[a.substr(8).to_int()]
	recording=true
	for r in routes:
		track=r
		step=0.
		for j in 8:await get_tree().process_frame
		var count=330 if track==4 else 270
		var first=0
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--first="):first=a.substr(8).to_int()
		for i in range(first,count):
			if not film and i not in [0,38,68,95,124,151,164,165,184,200,223,249,269,309,329]:continue
			step=i/float(count-1)
			await get_tree().process_frame
			if not film:
				for a in 4:await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img=vp.get_texture().get_image()
			if film:
				if img.get_size()!=Vector2i(1440,2560):get_tree().quit(3);return
				img.resize(1080,1920,Image.INTERPOLATE_LANCZOS)
			if img.save_jpg(place+"/arc%d_%03d.jpg"%[track,i],.984 if film else .92)!=OK:get_tree().quit(4);return
			timeline.append([i,step,g.weather.intensity,g.weather.pool,g.weather.covered,s.lights.light_energy,g.weather.lamp_mix])
			if i%30==0 or i==count-1:print("ARC ",r," ",timeline[-1])
	var report=FileAccess.open(place+"/timeline.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(timeline))
	report.close()
	print("FLIGHT_OK")
	get_tree().quit()
