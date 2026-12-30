extends SceneTree
func _initialize():main.call_deferred()
func main():
	var dest=OS.get_environment("XIT_PREVIEW")
	var rack=load("res://code/br_rack.gd").new()
	var hand=load("res://code/br_view.gd").new()
	root.add_child(hand);hand.setup(rack)
	var cam=Camera3D.new();root.add_child(cam);cam.near=.009;cam.fov=60.
	var env=Environment.new();cam.environment=env
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#71898e")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#d7efff");env.ambient_light_energy=1.
	env.sky=Sky.new();env.sky.sky_material=ProceduralSkyMaterial.new()
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	for cfg in [[-.92,.48,2.,Color("#ffeed6")],[-.5,-2.31,2.67,Color("#d9eeff")],[.17,-.7,.39,Color.WHITE]]:
		var sun=DirectionalLight3D.new();root.add_child(sun);sun.rotation=Vector3(cfg[0],cfg[1],0)
		sun.light_energy=cfg[2];sun.light_color=cfg[3]
	for n in [0,4,1,3,2,5]:
		var d={gun=n,speed=0.,run=false,ads=false,med=0.,reload=.0}
		for j in 230:
			hand.step(.02,d);await process_frame
			if rack.active==n or j>=170:break
			OS.delay_msec(7)
		hand.switching=0.
		for t in [["ready",0.,0.,false],["check",2.65,0.,false],["reload",0.,.183,false],["insert",0.,.798,false],["ads",0.,0.,true]]:
			d.reload=t[2];d.ads=t[3];hand.look=t[1]
			hand.step(.21 if d.ads else .006,d)
			for k in 2:await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(dest+"/hand"+str(n)+t[0]+".jpg",.93)
		print(n," ready ",rack.active)
	rack.close();print("HAND_OK");quit()
