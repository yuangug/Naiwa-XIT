extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var rack=load("res://code/br_arsenal.gd").new()
	for id in 6:
		var gun=rack.instance(id)
		root.add_child(gun);gun.rotation=Vector3(.04,-1.24,.04);gun.position=Vector3(-.56+(id%2)*2.17,1.02-float(id/2)*.84,-2.)
		print(id," / ",gun.mesh.get_aabb())
	var cam=Camera3D.new();root.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.58;cam.position=Vector3(.81,.78,1.4);cam.look_at(Vector3(.81,.16,-2.))
	var env=Environment.new();cam.environment=env
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#778b95")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color.WHITE;env.ambient_light_energy=.75
	for a in [-.6,2.6]:
		var l=DirectionalLight3D.new();root.add_child(l);l.rotation=Vector3(-.77,a,.0);l.light_energy=1.45
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OS.get_environment("XIT_PREVIEW"),.94)
	print("ARMS_OK");quit()
