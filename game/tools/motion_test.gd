extends SceneTree
const Hero = preload("res://code/player.gd")
const Campus = preload("res://code/campus.gd")
var player
var world
var cam
var root_node
var save_dir=ProjectSettings.globalize_path("res://../checks/game/")
func _initialize():start.call_deferred()
func start():
	root_node=Node3D.new()
	root.add_child(root_node)
	world=Campus.new();root_node.add_child(world);world.build()
	cam=Camera3D.new();root_node.add_child(cam);cam.make_current()
	player=Hero.new();root_node.add_child(player);player.build(world)
	await physics_frame
	for version in 4:
		var p=Vector3(-555.42,-7.1,99.22)
		p.y=world.cast(p+Vector3.UP*2.,p+Vector3.DOWN*5.).position.y+.035
		if version==3:p.y+=9.
		player.set_spawn(p,.948,version)
		for j in 24:
			await physics_frame
			player.tick(1./60.,{x=0.,z=0.,view=.948,jump=false,fast=false,brake=false,rise=0.})
		for side in [0.,2.42]:
			var away=Hero.forward(.948+side)
			var eye=[1.,1.,1.59,.81][version]
			cam.position=player.position-away*[3.36,6.8,8.4,5.97][version]+Vector3.UP*[1.58,2.29,3.24,2.45][version]
			cam.look_at(player.position+Vector3.UP*eye+Hero.forward(.948)*.2)
			cam.fov=44.
			cam.far=1650
			world.recenter(cam.position)
			for j in 5: await process_frame
			await RenderingServer.frame_post_draw
			var path=save_dir+"motion_"+str(version)+("_rear.jpg" if side==0. else "_front.jpg")
			print("POSE ",version," ",player.position," ",root.get_texture().get_image().save_jpg(path,.937))
	for key in ["mufeng_hall","gate_inner","a_houde","shiyu_roof"]:
		var c=world.world_info.cameras[key]
		cam.position=Campus.v(c.eye)
		cam.look_at(Campus.v(c.aim))
		cam.fov=rad_to_deg(2.*atan(10.125/c.lens))
		world.recenter(cam.position)
		for j in 5:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(save_dir+"baked_"+key+".jpg",.92)
	quit()
