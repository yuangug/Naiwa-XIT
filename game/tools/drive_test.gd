extends SceneTree
# Walk the road centre-lines and both wheel paths, then drive the actual vehicle
# through each long asphalt segment with the static campus and trees enabled.
const Hero=preload("res://code/player.gd")
const Campus=preload("res://code/campus.gd")
var world
var hero
var report={"profile":{},"runs":[],"gaps":[],"steep":[],"blocked":[]}
var count=0
var road_samples=0
var runs=0
var length=0.
func _initialize():start.call_deferred()
func v(p):return Vector3(float(p[0]),0.,float(p[1]))
func point(p):return [snappedf(p.x,.01),snappedf(p.y,.01),snappedf(p.z,.01)]
func surface(p,mask):
	return world.cast(p+Vector3.UP*15.,p+Vector3.DOWN*26.,mask)
func profile(k,road):
	var meters=0.
	var asphalt=0
	var n=0
	var changes=[]
	var edge=0.
	var prev=null
	var segments=[]
	for j in range(1,road.pts.size()):
		var a=v(road.pts[j-1]);var b=v(road.pts[j])
		var len=a.distance_to(b)
		if len<.01:continue
		var dir=(b-a).normalized()
		var side=Vector3(-dir.z,0.,dir.x)
		var t=ceili(len/.575)
		var centre=0
		var last=[null,null,null]
		for i in t+1:
			var c=a.lerp(b,float(i)/t)
			var has_road=surface(c,64)
			if has_road:
				centre+=1;asphalt+=1
			n+=1
			for s in 3:
				var p=c+side*float(s-1)*.936
				var ground=surface(p,32)
				count+=1
				if not ground:
					if i>0 and i<t:report.gaps.append([k,j,s,point(p)])
					continue
				var h=ground.position.y
				if last[s]!=null and i>0:
					var jump=absf(h-last[s])
					if jump>.32 and has_road:
						report.steep.append([k,j,s,point(ground.position),snappedf(jump,.001)])
					if jump>edge:edge=jump
				last[s]=h
		meters+=len
		if len>=9.3 and centre>.78*t:segments.append([k,j,a,b])
	length+=meters;road_samples+=asphalt
	report.profile[k]={"name":road.name,"length":meters,"road":asphalt,"samples":n,"biggest":edge,"test":segments.size()}
	return segments
func drive(row,reverse:bool,mode:int):
	var k=row[0];var j=row[1]
	var a=row[3] if reverse else row[2];var b=row[2] if reverse else row[3]
	var dir=(b-a).normalized()
	var yaw=atan2(dir.x,-dir.z)
	var pos=a+dir*2.44
	var ground=surface(pos,64)
	if not ground:ground=surface(pos,32)
	if not ground:return
	var p=ground.position
	var dist=(b-a).length()-4.82
	hero.set_spawn(p+Vector3.UP*.044,yaw,mode)
	await physics_frame
	hero.speed=12.165 if mode==1 else 7.31
	var start=hero.position
	var stuck=0;var high=0.;var progress=0.
	var prev=hero.position
	var record=null
	var stray=0.
	var ticks=0
	var far=0.
	for i in ceili(dist*(7.7 if mode==1 else 13.1)+102):
		await physics_frame
		hero.tick(1./60.,{x=0.,z=1.,view=yaw,jump=false,fast=false,brake=false,rise=0.})
		var delta=hero.position-start
		var step=hero.position-prev
		high=maxf(high,absf(step.y))
		progress=dir.dot(delta)
		stray=maxf(stray,absf(dir.x*delta.z-dir.z*delta.x))
		if progress>far+.02:stuck=0;far=progress
		else:stuck+=1
		ticks=i
		if hero.get_slide_collision_count()>0 and not record:
			var c=hero.get_slide_collision(0)
			var obj=c.get_collider()
			if obj:
				record=[obj.name,int(obj.collision_layer),point(c.get_position()),point(c.get_normal())]
		prev=hero.position
		if progress>=dist or stuck>39 or stray>1.6:break
	var result={"road":k,"segment":j,"reverse":reverse,"mode":mode,"delta":progress-dist,"rise":high,"distance":dist,"driven":progress,"tick":ticks,"end":point(hero.position),"side":stray,"hit":record}
	if progress<dist-.48 or stray>1.42 or high>.403:
		report.blocked.append(result)
		print("ROAD_ANOMALY ",k," ",j," ",reverse," ",point(hero.position)," ",record)
	report.runs.append(result)
	runs+=1
func start():
	var node=Node3D.new();root.add_child(node)
	world=Campus.new();node.add_child(world);world.build()
	hero=Hero.new();node.add_child(hero);hero.build(world)
	await physics_frame
	await physics_frame
	var destinations=[]
	for k in world.world_info.roads:
		var road=world.world_info.roads[k]
		if road.width>=3.15:destinations.append_array(profile(k,road))
	print("SURVEY ",report.profile.size()," streets ",count," traces ",road_samples," asphalt points ",report.gaps.size()," gaps ",report.steep.size()," fast changes ",destinations.size()," long segments")
	var mode=2 if "--track" in OS.get_cmdline_user_args() else 1
	for row in destinations:
		await drive(row,false,mode)
		await drive(row,true,mode)
	var id="loader" if mode==2 else "roadster"
	report.summary={"profile_samples":count,"roads":report.profile.size(),"length":length,"attempts":runs,"flagged":report.blocked.size(),"gaps":report.gaps.size(),"steep":report.steep.size()}
	var f=FileAccess.open("res://../checks/game/v3/road_"+id+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(report));f.close()
	print("SUMMARY ",report.summary)
	node.queue_free()
	await process_frame
	quit()
