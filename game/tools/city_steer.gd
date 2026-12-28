extends RefCounted
# Closed-loop test driver. It can press the same axes as a person and reads the car position.
# Never writes the position, orientation, speed, collision layer or suspension during a drive.
var path=PackedVector2Array()
var at=0
var previous=0.
var ticks=0
var distance=0.
var most=0.
var jump=0.
var ground=0
var stale=0
var speed=7.
var mode=1
var last=Vector3.ZERO
var hit=null
var samples=[]
var first=Vector2.ZERO
var finished=false
var fail=""
var worst=0
var name=""
var report={}
var heading=0.
var steering=0.
var resume=0.

func start(entry,code,target=7.,drive_mode=1):
	speed=target
	mode=drive_mode
	name=code
	for p in entry.path:path.append(Vector2(p[0],p[1]))
	first=path[0]
	heading=entry.yaw

func spawn(world):
	var high=Vector3(first.x,52.,first.y)
	var road=world.cast(high,high+Vector3.DOWN*92.,64)
	if not road:road=world.cast(high,high+Vector3.DOWN*92.,32)
	if not road:return null
	return road.position+Vector3.UP*.051

func pt(v):
	return [snappedf(v.x,.001),snappedf(v.y,.001),snappedf(v.z,.001)]

func input(hero):
	var f=Vector2(hero.position.x,hero.position.z)
	var best=INF
	var next=at
	for j in range(maxi(0,at-2),mini(path.size(),at+18)):
		var dist=path[j].distance_to(f)
		if dist<best:best=dist;next=j
	if next>at:stale=0
	else:stale+=1
	at=maxi(at,next)
	if best>most:most=best;worst=at
	var far=clampi(7+int(absf(hero.speed)*.31),7,18)
	var dir=path[mini(at+far,path.size()-1)]-f
	var yaw=atan2(dir.x,-dir.y)
	var diff=wrapf(yaw-hero.heading,-PI,PI)
	var advance=path[mini(at+far+10,path.size()-1)]-path[mini(at+far,path.size()-1)]
	var swing=absf(advance.angle_to(dir)) if advance.length()>.3 else 0.
	var target=lerpf(speed,minf(speed,4.91),clampf((swing-.05)*2.94,0.,1.))
	steering=clampf(diff*2.74,-1.,1.)
	var gas=clampf(target/(26.4 if mode==1 else 8.4)+(target-hero.speed)*.312,-.45,1.)
	return {x=steering,z=gas,view=hero.heading,fast=false,brake=false,jump=false,rise=0.}

func observe(hero):
	if ticks>0:
		distance+=hero.position.distance_to(last)
		jump=maxf(jump,absf(hero.position.y-last.y))
	last=hero.position
	if not hero.grounded:ground+=1
	ticks+=1
	if ticks%8==1:samples.append([at,pt(hero.position),snappedf(hero.speed,.01),snappedf(steering,.02),snappedf(hero.heading,.01),hero.grounded])
	if hero.get_slide_collision_count()>0 and not hit:
		var col=hero.get_slide_collision(0)
		if col and col.get_collider():
			var obj=col.get_collider()
			hit=[at,str(obj.name),int(obj.collision_layer),pt(col.get_position()),pt(col.get_normal()),str(obj.get_parent().name)]
	if stale>133:fail="stuck"
	if most>3.2:fail="off_course"
	if jump>1.05:fail="vertical"
	if ticks>path.size()*20:fail="no_progress"
	finished=at>=path.size()-3 or not fail.is_empty()
	if finished:
		report={name=name,finish=fail.is_empty(),reason=fail,at=at,n=path.size(),ticks=ticks,meters=snappedf(distance,.01),dev=snappedf(most,.001),high=snappedf(jump,.001),air=ground,hit=hit,end=pt(last),worst=worst}
	return finished
