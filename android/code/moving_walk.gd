extends RefCounted
# The outer belt rises toward local +Y, the inner one descends.
# The same phase that moves the rider in physics time moves the visible joints.
var world
var runs=[]
var anchor:Vector3
var right:Vector3
var uphill:Vector3
var split:float
var offset:float
var speed:float
var pitch:float
var phase:=0.
var mat:ShaderMaterial
var riding:=0
func setup(campus,spec):
	world=campus
	var area=world.world_info.labels[spec.site]
	var angle=deg_to_rad(area.a)
	right=Vector3(cos(angle),0.,-sin(angle))
	uphill=Vector3(-sin(angle),0.,-cos(angle))
	anchor=Vector3(area.xy[0],area.z,-area.xy[1])
	split=spec.x;offset=spec.offset;speed=spec.speed;pitch=spec.pitch
	for row in spec.runs:runs.append(Vector4(row[0],row[1],row[2],row[3]))
	mat=world.lm[0]
	mat.set_shader_parameter("walk_place",Vector4(anchor.x,anchor.z,anchor.y,split))
	mat.set_shader_parameter("walk_axes",Vector4(right.x,right.z,uphill.x,uphill.z))
	mat.set_shader_parameter("walk_config",Vector2(offset,pitch))
	mat.set_shader_parameter("walk_low",runs[0])
	mat.set_shader_parameter("walk_high",runs[1])
func local_point(x:float,y:float,h:float)->Vector3:
	return anchor+x*right+y*uphill+h*Vector3.UP
func surface(run:Vector4,t:float)->float:
	return lerpf(run.z,run.w,clampf((t-run.x)/(run.y-run.x),0.,1.))
func tick(person,dt:float,jumping:bool):
	riding=0
	var p:Vector3=person.position-anchor
	if p.length_squared()>126.*126.:return
	phase=fposmod(phase+dt*speed,pitch)
	mat.set_shader_parameter("walk_phase",phase)
	if person.mode!=0 or jumping or not person.is_on_floor() or p.y<.64 or p.y>8.:return
	var x:=p.dot(right)-split
	if absf(absf(x)-offset)>.744:return
	var t:=p.dot(uphill)
	var dir:=1 if x<0. else -1
	for r:Vector4 in runs:
		var low:=r.x-(.35 if dir==1 else .72)
		var high:=r.y+(.72 if dir==1 else .35)
		if t<low or t>high:continue
		var z:=surface(r,t)
		if absf(p.y-z)>.106:return
		# Check the live floor after a cut. A void or rubble cannot carry a rider.
		var contact=world.cast(person.position+Vector3.UP*.147,person.position-Vector3.UP*.184,1)
		if not contact or absf(contact.position.y-anchor.y-z)>.076 or contact.normal.y<.87:return
		var grade:float=(r.w-r.z)/(r.y-r.x) if t>r.x and t<r.y else 0.
		var dy:=dir*speed*dt/sqrt(1.+grade*grade)
		var dz:=surface(r,t+dy)-z
		# Travel just clear of the existing mesh. Normal walking snaps to the real floor
		# immediately afterwards, respecting railings, the end plates and falling debris.
		var delta:=uphill*dy+Vector3.UP*(dz+.0016)
		var prior:Vector3=person.position
		person.move_and_collide(delta,false,.00052)
		if absf((person.position-prior).dot(uphill))>.25*absf(dy):riding=dir
		return
