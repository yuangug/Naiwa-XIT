extends SceneTree
func _initialize():
	main.call_deferred()
func main():
	var dir=OS.get_environment("XIT_PREVIEW")
	var rack=load("res://code/br_rack.gd").new()
	var camera=Camera3D.new();root.add_child(camera);camera.near=.008
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=1.35
	camera.position=Vector3(0,1.14,3.6);camera.look_at(Vector3.ZERO)
	var env=Environment.new();camera.environment=env
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#465159")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#d3ecff");env.ambient_light_energy=.66
	env.sky=Sky.new();env.sky.sky_material=ProceduralSkyMaterial.new()
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	for cfg in [[-.9,.45,1.58,Color("#ffeed6")],[-.5,-2.3,2.3,Color("#d9eeff")],[.1,-.7,.46,Color.WHITE]]:
		var sun=DirectionalLight3D.new();root.add_child(sun);sun.rotation=Vector3(cfg[0],cfg[1],0)
		sun.light_energy=cfg[2];sun.light_color=cfg[3]
	var guns=[]
	for id in 6:
		var model=rack.make(id,true);root.add_child(model)
		model.rotation=Vector3(0,-1.37,-.06)
		model.position=Vector3(-.76+1.19*(id%2),.45-.454*(id/2),0)
		var anim=model.find_child("AnimationPlayer",true,false)
		if anim:anim.play("idle")
		guns.append(model)
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(dir+"/HD6.jpg",.96)
	for v in guns:v.visible=false
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE;camera.position=Vector3(-.07,.15,.365);camera.look_at(Vector3(.0,.064,-.13));camera.fov=32.
	for id in [0,1,2,3,4,5]:
		var model=guns[id];model.visible=true
		model.position=Vector3.ZERO;model.rotation=Vector3(-.12,1.01,-.17)
		rack.use(id)
		for j in 250:
			await process_frame
			rack.tick()
			if rack.active==id:break
			OS.delay_msec(9)
		print("texture ",id,"=",rack.active)
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(dir+"/HD"+str(id)+".jpg",.95)
		model.visible=false
	rack.close()
	print("DONE");quit()
