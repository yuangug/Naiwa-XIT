extends Node3D
const Actor=preload("res://code/student.gd")
const Formats=preload("res://code/br_modes.gd")
const Rack=preload("res://code/br_rack.gd")
const Arms=preload("res://code/br_arsenal.gd")
const Barrier=preload("res://code/br_barrier.gdshader")
var g
var sim
var bank
var mobile=false
var cars=[]
var cockpit
var models=[]
var props={}
var halo
var fence
var inventory_timer=0.
var pings=[]
var effects=[]
var counter=0
var pace=0.
var marks={}
var shadow
var hats={}
var shot_mat
var dark
var cloth
var time=0.
func paint(html,rough=.77,metal=.04):
	var mat=StandardMaterial3D.new()
	mat.albedo_color=html if html is Color else Color(html);mat.roughness=rough;mat.metallic=metal
	return mat
func setup(game,rules,rack,phone):
	g=game;sim=rules;bank=rack;mobile=phone
	cockpit=preload("res://code/br_cockpit.gd").new()
	cockpit.field=self
	add_child(cockpit)
	shot_mat=paint("#ffda84")
	shot_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	dark=paint("#23282b",.56,.28);cloth=paint("#354440",.94,.0)
	for j in sim.field.parking.size():
		var v=sim.field.parking[j]
		var car=g.player.vehicles[v.type].duplicate()
		add_child(car);car.visible=false;car.position=v.pos;car.rotation.y=-v.yaw
		cars.append(car)
	var cast=g.campus.passers
	for s in sim.seats:
		var body=null
		if not cast.library.is_empty():
			body=Actor.new()
			add_child(body)
			dress(body,cast,s.skin,s.id)
			body.position=s.pos
			body.visible=false
		models.append({body=body,kind=-1,weapon=null,run=0.,lag=.0,at=s.pos,facing=s.yaw,vis=false})
	fence=MeshInstance3D.new()
	var surf=CylinderMesh.new()
	surf.top_radius=1.;surf.bottom_radius=1.;surf.height=91.
	surf.cap_bottom=false;surf.cap_top=false;surf.radial_segments=152
	var mat=ShaderMaterial.new()
	mat.shader=Barrier;surf.material=mat
	fence.mesh=surf;fence.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fence)
func model(node,mesh,p,mat):
	var object=MeshInstance3D.new();object.mesh=mesh;object.material_override=mat
	object.position=p;node.add_child(object)
	return object
func box(node,size,p,mat):
	var cube=BoxMesh.new();cube.size=size
	return model(node,cube,p,mat)
const Kit=preload("res://code/br_kit.gd")
static var guests={}
func dress(body,cast,skin,who):
	var guest="fish" if skin==9 else "dragon"
	var prefix="res://code/guests/"+guest
	if skin in [9,10] and ResourceLoader.exists(prefix+".res"):
		if not guests.has(guest):
			guests[guest]={
				"data":JSON.parse_string(FileAccess.get_file_as_string(prefix+".json")),
				"mesh":load(prefix+".res"),"motion":load(prefix+"_motion.gd")
			}
		var bundle=guests[guest]
		body.setup(bundle.data,bundle.mesh,61+skin)
		body.model.custom_aabb=AABB(Vector3(-1.61,-.45,-1.9),Vector3(3.22,3.1,3.8))
		return
	var index=skin if skin<9 else 5
	body.setup(cast.casting[index],cast.library[index],index+61)
	if body.props:body.props.visible=false
	body.model.set_instance_shader_parameter("outfit",Color("#146ca2" if skin==9 else Formats.COATS[index]))
	body.model.set_instance_shader_parameter("lower",Color("#162b42" if skin==9 else Formats.PANTS[index]))
	body.model.set_instance_shader_parameter("complexion",.86)
	var kit=Kit.new()
	var team=sim.roster[who] if sim.teams else -1
	for head in [false,true]:kit.mount(body,skin if skin<10 else index,team,head)
func animate_extra(body,t,armed):
	if guests.has(body.kind):guests[body.kind].motion.pose(body,t,armed)
func arms(body,side,target):
	var key="_l" if side>0 else "_r"
	var rig=body.skel
	var base=body.bones["upperarm"+key]
	var parent=rig.get_bone_global_pose(rig.get_bone_parent(base))
	var root=rig.get_bone_global_pose(base).origin
	var line=target-root
	var a=rig.get_bone_rest(body.bones["lowerarm"+key]).origin.length()
	var b=rig.get_bone_rest(body.bones["hand"+key]).origin.length()
	var distance=clampf(line.length(),absf(a-b)+.03,a+b-.001)
	var reach=(a*a+distance*distance-b*b)/(2.*distance)
	var bend=sqrt(maxf(.0001,a*a-reach*reach))
	var axis=line.normalized()
	var bias=Vector3(side*.38,-1.,-.16)
	var elbow=axis*reach+(bias-axis*bias.dot(axis)).normalized()*bend
	var arm=Quaternion(body.vectors["lowerarm"+key],elbow.normalized())
	var fore=Quaternion(arm*body.vectors["hand"+key],(line-elbow).normalized())*arm
	rig.set_bone_pose_rotation(base,parent.basis.get_rotation_quaternion().inverse()*arm)
	rig.set_bone_pose_rotation(body.bones["lowerarm"+key],arm.inverse()*fore)
	body.rotate_bone("hand"+key,1.75,2.71*side,5.2*side)
func human(row,s,d,dt):
	var body=row.body
	if not body:return
	var show=s.id!=g.battle.watching and s.hp>0. and d<(130. if mobile else 224.)
	body.visible=show
	if not show:row.at=s.pos;row.facing=s.yaw;return
	row.at=row.at.lerp(s.pos,1.-exp(-15.*dt)) if row.at.distance_squared_to(s.pos)<12. else s.pos
	row.facing=lerp_angle(row.facing,s.yaw,1.-exp(-dt*18.))
	body.position=row.at;body.rotation.y=PI-row.facing
	if s.car>=0:
		var v=sim.field.parking[s.car]
		body.position+=Vector3.UP*(.171 if v.type==1 else 1.01)-sim.direction(s.yaw,0.)*(.12 if v.type==1 else .71)
		body.scale=Vector3(1.,.875,1.)
	else:body.scale=Vector3.ONE
	row.lag-=dt
	if row.lag>0.:return
	var delta=dt-row.lag
	row.lag=.0 if d<24. else .033 if d<51. else .082
	var id=sim.gun(s) if s.car<0 else -1
	if id!=row.kind:
		if row.weapon:row.weapon.queue_free()
		row.kind=id;row.weapon=null
		if id>=0:
			row.weapon=bank.make(id)
			body.add_child(row.weapon)
	row.run+=clampf(absf(s.speed)*3.2,.0,13.4)*delta
	body.speed=absf(s.speed) if s.car<0 else 0.
	body.posture(time,row.run,body.speed)
	if s.car>=0:
		for side in [-1,1]:
			arms(body,side,Vector3(.213*side,1.104,.397))
			var key="_l" if side>0 else "_r"
			body.rotate_bone("thigh"+key,-79.,0.,-5.*side)
			body.rotate_bone("calf"+key,68.,0.,0.)
		animate_extra(body,time,true)
		return
	if id<0:animate_extra(body,time,false);return
	var gun=row.weapon
	var kick=clampf(1.-(sim.elapsed-s.last_shot)*8.,0.,1.)
	var loading=s.reload>0.
	var lift=sin(row.run)*.013 if s.speed>1. else 0.
	var x=-.125
	var y=body.peak*.786+lift+kick*.026
	gun.position=Vector3(x,y,.328-.055*kick)
	gun.rotation=Vector3(-clampf(s.pitch,-.64,.61)-kick*.082+(.42 if loading else 0.),PI,.42 if loading else -.07)
	arms(body,-1,gun.position+Vector3(.0,-.011,-.038))
	var loc=Vector3(x+.055,y+.017,.57)
	if loading:loc.y-=.145;loc.z-=.104
	arms(body,1,loc)
	animate_extra(body,time,true)
func loot(j,item):
	var node=Node3D.new()
	node.name="Pickup"+str(j);add_child(node)
	node.position=item.pos
	var gun=bank.make(item.kind)
	node.add_child(gun)
	gun.position.y=.106 if item.kind<6 else .146
	if item.kind<6:
		gun.rotation=Vector3(.0,-.47+j*.485,PI*.5)
		gun.position+=gun.basis*Vector3(.0,-.045,.084)
	else:gun.rotation.y=j*.723
	var glow=paint(Arms.COLORS[item.kind])
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.emission_enabled=true;glow.emission=Color(Arms.COLORS[item.kind]);glow.emission_energy_multiplier=.32
	var hoop=TorusMesh.new();hoop.inner_radius=.298;hoop.outer_radius=.315;hoop.rings=26;hoop.ring_segments=6
	var ring=model(node,hoop,Vector3.UP*.031,glow)
	ring.scale.y=.52;ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var marker=box(node,Vector3(.046,.046,.046),Vector3.UP*.448,glow)
	marker.rotation.z=.777;marker.rotation.y=.777
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props[j]=[node,item.kind,marker]
func sync_items(eye):
	for j in sim.field.loot.size():
		var v=sim.field.loot[j]
		var d=v.pos.distance_squared_to(eye)
		var render=not v.taken and d<(17.*17. if mobile else 32.*32.)
		if props.has(j) and (not render or props[j][1]!=v.kind):
			props[j][0].queue_free();props.erase(j)
		if render and not props.has(j):loot(j,v)
func trace(start,dest):
	var delta=dest-start
	var length=delta.length()
	if length<.15 or effects.size()>26:return
	var bright=box(self,Vector3(.012,.012,minf(1.23,length*.32)),start,shot_mat)
	bright.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bright.look_at(dest,Vector3.RIGHT if absf(delta.normalized().y)>.98 else Vector3.UP)
	effects.append([bright,start,dest,0.,clampf(length*.0027,.07,.195)])
func frame(dt,eye):
	time+=dt
	if sim.seats[g.battle.watching].car<0:cockpit.finish()
	inventory_timer-=dt
	if inventory_timer<=0.:sync_items(eye);inventory_timer=.159
	for j in props:
		var pin=props[j][2]
		pin.rotation.y+=dt*1.57
		pin.position.y=.448+.042*sin(time*2.91+j)
	for j in sim.seats.size():
		var s=sim.seats[j]
		human(models[j],s,s.pos.distance_to(eye),dt)
	for j in cars.size():
		var v=sim.field.parking[j]
		var mesh=cars[j]
		mesh.visible=v.owner!=sim.local and v.pos.distance_squared_to(eye)<(106.*106. if mobile else 160.*160.)
		if mesh.visible:
			mesh.position=v.pos if v.owner<0 else models[v.owner].at
			mesh.rotation.y=-v.yaw
	var field=sim.field
	fence.position=Vector3(field.center.x,18.,field.center.y)
	fence.scale=Vector3(maxf(.04,field.radius),1.,maxf(.04,field.radius))
	for j in range(effects.size()-1,-1,-1):
		var p=effects[j];p[3]+=dt
		if p[3]>=p[4]:
			p[0].queue_free();effects.remove_at(j)
		else:p[0].position=p[1].lerp(p[2],p[3]/p[4])
