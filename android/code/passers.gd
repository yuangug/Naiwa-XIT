extends Node3D
# Only the daily walk draws pedestrians. The simulation never touches collision layers.
const Person=preload("res://code/student.gd")
var casting=[]
var library=[]
var group=[]
var active=[]
var candidates=[]
var tracks=[]
var last=Vector3.INF
var time=.0
var sync=.0
var detail=1
var viewpoint=Vector3.INF
var shade:PlaneMesh

func build(world):
	casting=world.json("students")
	if DisplayServer.get_name()=="headless":return
	shade=PlaneMesh.new()
	shade.size=Vector2(.912,.652)
	shade.material=world.sh("shoes")
	for row in casting:library.append(Person.load_mesh(row))
	var paths=world.json("footways")
	var ordinal=0
	for path in paths:
		var pose=world.v(path.start);var to=world.v(path.to)
		var idx=int(path.model)
		var student=Person.new()
		add_child(student)
		student.setup(casting[idx],library[idx],ordinal)
		student.visible=false
		student.anchor=pose
		student.course=path.place
		student.track=path.profile
		student.position=pose
		student.faced=path.yaw
		student.speed=path.pace
		if path.place.begins_with("track") and student.props:student.props.visible=false
		student.central=pose.distance_to(to)
		student.destination=to
		if student.central>0.:
			var az=to-pose
			student.faced=atan2(az.x,az.z)
			student.phase=fposmod(ordinal*.628012+sin(float(ordinal))*.13,1.)
			tracks.append(student)
		student.rotation.y=student.faced
		var contact=MeshInstance3D.new()
		contact.mesh=shade
		contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		contact.position.y=.011
		student.add_child(contact)
		group.append(student)
		ordinal+=1
	print("CAMPUS WALK ",group.size()," / ",tracks.size())

func seek(p,t):
	if p.speed<=0.:return
	var run_time=p.central/p.speed
	var pause=.698 if p.speed<1.9 else .568
	var full=run_time+pause
	var since=fposmod(t+p.phase*(2.*full),2.*full)
	var elapsed=fposmod(since,full)
	var alpha=clampf(elapsed/run_time,0.,1.)
	var reverse=since>=full
	if reverse:alpha=1.-alpha
	var mid=p.anchor.lerp(p.destination,alpha)
	var segment=alpha*(p.track.size()-1)
	var index=mini(floori(segment),p.track.size()-2)
	mid.y=lerpf(p.track[index],p.track[index+1],segment-index)
	p.position=mid
	var rotation_part=smoothstep(run_time+.03,full-.03,elapsed)
	p.rotation.y=p.faced+PI*(float(int(reverse))+rotation_part)
	p.strength=p.speed*smoothstep(.0,.316,elapsed)*(1.-smoothstep(run_time-.289,run_time,elapsed))
	p.cycle=elapsed*p.speed*TAU/(1.34 if p.speed<1.72 else 2.01)

func regions(eye,q):
	viewpoint=eye
	if group.is_empty():return
	if eye.distance_squared_to(last)<8. and detail==q and sync<.323:return
	detail=q;sync=0.;last=eye
	var maximum=[59.,94.,119.][detail]
	active.clear()
	for p in group:
		seek(p,time)
		var range2=p.position.distance_squared_to(eye)
		p.visible=range2<maximum*maximum and range2>.26
		if not p.visible:continue
		active.append(p)
		p.posture(time,p.cycle,p.strength)
		p.clock=time

func tick(dt:float):
	if group.is_empty() or not visible:return
	time+=minf(.062,dt)
	sync+=dt
	if sync>.323:regions(viewpoint,detail)
	for p in active:
		var distance2=p.position.distance_squared_to(viewpoint)
		if distance2>2500. and time-p.clock<.123:continue
		if distance2>636. and time-p.clock<.048:continue
		p.clock=time
		seek(p,time)
		p.posture(time,p.cycle,p.strength)
