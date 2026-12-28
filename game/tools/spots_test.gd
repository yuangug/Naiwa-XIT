extends SceneTree
const Hero=preload("res://code/player.gd")
const Campus=preload("res://code/campus.gd")
const Routes=preload("res://code/exploration.gd")
const Chase=preload("res://code/chase.gd")
func _initialize():
	begin.call_deferred()
func begin():
	var room=Node3D.new();root.add_child(room)
	var world=Campus.new();room.add_child(world);world.build()
	var hero=Hero.new();room.add_child(hero);hero.build(world)
	var route=Routes.new();room.add_child(route)
	var cam=Chase.new();room.add_child(cam);cam.setup(world,hero)
	await physics_frame;route.init(world,hero)
	var rows=[]
	for i in route.spots.size():
		var spot=route.spots[i]
		var place=route.land(i)
		cam.align(spot.yaw,clampf(spot.pitch,-.28,.12))
		for j in 19:
			await physics_frame
			hero.tick(1./60.,{x=0.,z=0.,view=spot.yaw,jump=false,fast=false,brake=false,rise=0.})
		cam.step(.14,true)
		var safe=route.valid[i] and hero.grounded and place.distance_to(hero.position)<.26
		var info=[spot.title,hero.position.x,hero.position.y,hero.position.z,safe,cam.arm,hero.rig.visible]
		print("SPOT ",i," ",info)
		rows.append(info)
	var f=FileAccess.open(ProjectSettings.globalize_path("res://../checks/game/spots.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(rows));f.close()
	quit()
