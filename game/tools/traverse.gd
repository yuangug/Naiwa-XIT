extends SceneTree
const Hero=preload("res://code/player.gd")
const Campus=preload("res://code/campus.gd")
var world
var hero
var actions:Dictionary
var report={}
var stats: Array=[]
func _initialize():start.call_deferred()
func step(dt,x,z,dir,jump=false,rise=0.,fast=false):
	hero.tick(dt,{x=x,z=z,view=dir,jump=jump,fast=fast,brake=false,rise=rise})
func start():
	var node=Node3D.new()
	root.add_child(node)
	world=Campus.new();node.add_child(world);world.build()
	hero=Hero.new();node.add_child(hero);hero.build(world)
	await physics_frame
	for mode in [0,1,2,3]:
		var route=world.world_info.roads["R02"].pts
		var p=Vector3(route[1][0],-7.16,route[1][1])
		hero.set_spawn(p,.9594,mode)
		var index=2
		var starty=p.y
		var times=[]
		for i in range(1560 if mode==0 else 1370):
			await physics_frame
			var flat=Vector3(hero.position.x,0.,hero.position.z)
			var goal=Vector3(route[index][0],0.,route[index][1])
			if flat.distance_to(goal)<2.724:
				index+=1
				if index>= (5 if mode==0 else 6):break
				goal=Vector3(route[index][0],0.,route[index][1])
			var target=Hero.yaw_to(goal-flat)
			var turn=clamp(angle_difference(hero.heading,target)*4.15,-1.,1.)
			if mode==3:turn=0.
			step(1./60,turn if mode in [1,2] else 0.,1.,target,false,1. if mode==3 and i<135 else 0.,mode!=1)
			if i%60==0:times.append([i,hero.position.x,hero.position.y,hero.position.z,hero.speed,index])
		print("TRAVEL ",mode," node ",index," change ",hero.position.y-starty," position ",hero.position," anchor ",hero.speed)
		report[str(mode)]={"path":times,"waypoint":index,"end":[hero.position.x,hero.position.y,hero.position.z]}
	for key in ["mufeng_hall","mufeng_steps2","court_walk","dorm_up","zhuo_bench","houde_walkway","mufeng","gate1","gate_inner"]:
		var c=world.world_info.cameras[key]
		var place=Campus.v(c.eye)
		var dir=Hero.yaw_to(Campus.v(c.aim)-place)
		if key=="mufeng_steps2":dir+=.716
		var hit=world.cast(place,place+Vector3.DOWN*14.,1)
		if hit:
			place=hit.position+Vector3.UP*.01
			hero.set_spawn(place,dir)
			var rows=[]
			for n in 190:
				await physics_frame
				var heading=dir if n<71 else dir+PI
				step(1./60,0.,1.,heading)
				if n%7==0:rows.append([n,hero.position.x,hero.position.y,hero.position.z,hero.speed])
			print("FLOOR ",key," ",place," -> ",rows[10]," -> ",hero.position)
			report[key]=rows
	var f=FileAccess.open(ProjectSettings.globalize_path("res://../checks/game/motion.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()
	quit()
