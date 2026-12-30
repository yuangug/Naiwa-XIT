extends SceneTree
# Developer-only. Render the local cubemaps from the actual PC world at the native probe origins.
const Lamps=preload("res://code/precinct_light.gd")
const Campus=preload("res://code/campus.gd")
const dirs=[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
const ups=[Vector3.UP,Vector3.UP,Vector3.BACK,Vector3.FORWARD,Vector3.UP,Vector3.UP]
func _initialize():
	begin.call_deferred()

func frames(n):
	for j in n:await RenderingServer.frame_post_draw

func begin():
	var path=OS.get_environment("XIT_PROBES")
	if path.is_empty() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	var world=Campus.new()
	root.add_child(world)
	world.build()
	world.settings(2)
	world.env.ssr_enabled=false
	world.env.ssil_enabled=false
	world.district_reflection.invalidate()
	world.passers.visible=false
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	cam.fov=90.
	cam.near=.11
	cam.far=220.
	cam.cull_mask=1|(1<<18)
	root.msaa_3d=Viewport.MSAA_2X
	root.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	root.use_occlusion_culling=false
	root.scaling_3d_scale=1.
	for hour in range(4):
		world.set_light(hour)
		for idx in Lamps.BOXES.size():
			var b=Lamps.BOXES[idx]
			var center=Lamps.ORIGIN+Lamps.EAST*b[0]+Lamps.NORTH*b[1]+Vector3.UP*b[2]
			cam.position=center
			world.recenter(center)
			world.district_reflection.invalidate()
			world.passers.visible=false
			world.follow_target(center,center,0)
			for side in 6:
				cam.look_at(center+dirs[side],ups[side])
				await frames(3 if side==0 else 2)
				var im=root.get_texture().get_image()
				if im.get_width()!=im.get_height() or im.is_empty():
					print("FAIL SIZE ",im.get_size())
					quit(2)
					return
				im.resize(256,256,Image.INTERPOLATE_LANCZOS)
				if im.save_jpg(path.path_join("%02d-%02d-%d.jpg"%[hour,idx,side]),.91)!=OK:
					quit(3)
					return
			print("CUBE ",hour," ",idx," ",center)
	print("CAPTURED ",Lamps.BOXES.size()*24)
	quit()
