extends SceneTree
const Actor = preload("res://code/actor.gd")
func _initialize():
	process_mode_setup.call_deferred()
func process_mode_setup():
	var vp=SubViewport.new()
	vp.size=Vector2i(352,352)
	vp.transparent_bg=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_4X
	vp.own_world_3d=true
	root.add_child(vp)
	var actor=Actor.new()
	vp.add_child(actor)
	var camera=Camera3D.new()
	vp.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.position=Vector3(.3,1.38,4)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#e6effc")
	env.ambient_light_energy=.423
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=.897
	camera.environment=env
	for pos in [Vector3(2.,3.,3.),Vector3(-1.,1.3,-2.)]:
		var light=DirectionalLight3D.new()
		vp.add_child(light)
		light.look_at(-pos)
		light.light_color=Color("#ffefdc") if pos.z>0 else Color("#fffddc")
		light.light_energy=1.315 if pos.z>0 else 1.86
	actor.goal_height=1.68
	for i in actor.avatars.size():
		actor.select(i,true)
		var box=actor.mesh_box
		var scale=actor.height/2.15
		camera.position.y=actor.height*.636
		camera.look_at(Vector3(0,actor.height*.5,0))
		camera.size=maxf(box.size.x,box.size.y)*scale*1.122
		if actor.key in ["side","pink"]:actor.rotation.y=.38
		else:actor.rotation.y=-.174
		for j in 3:await process_frame
		await RenderingServer.frame_post_draw
		var im=vp.get_texture().get_image()
		var bounds=im.get_used_rect()
		print("AVATAR ",actor.key," ",actor.mesh_box," ",bounds)
		assert(bounds.size.y>120 and bounds.size.x>95)
		im.save_png(ProjectSettings.globalize_path("res://art/portrait_"+actor.key+".png"))
	quit()
