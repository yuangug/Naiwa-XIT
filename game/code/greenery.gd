extends RefCounted
# The original trees are GPU instances. Extract just the struck plant. A trunk
# capsule and a compressible-sized crown move together until the wood settles.
const Hero=preload("res://code/player.gd")
const FALL=preload("res://materials/foliage_fall.gdshader")
# Use the same units as the speedometer, with no rounding before impact.
const TREE_KMH:=30.
const SPORT=0
const LOADER=1
const BLAST=2
var host
var world
var rng=RandomNumberGenerator.new()
var stump_mesh:Array=[]
var stumps:Dictionary={}
var drift:Array=[]
var leaf_mesh:ArrayMesh
var fallen_by_source:Array=[0,0,0]
var bushes:=0
var tree_count:=0
var last_slow=-100.
var last_tree_kmh:=0.
var foley=preload("res://code/plant_sound.gd").new()
var landings:=0
var last_frame=-1
var moving:=0
var last_pos:=Vector3.ZERO

func init(a):
	host=a;world=a.world
	foley.init(a)
	rng.seed=58508
	leaf_mesh=leaf()
	for s in 4:stump_mesh.append(wood(s))

func reset():
	stumps.clear()
	drift.clear()
	fallen_by_source=[0,0,0]
	tree_count=0;bushes=0;landings=0;moving=0
	foley.reset()
	last_slow=-100.;last_tree_kmh=0.

func leaf():
	var s=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m=ShaderMaterial.new();m.shader=FALL;s.set_material(m)
	var verts=[Vector3(-.082,-.008,-.001),Vector3(-.009,.0,-.044),Vector3(.129,.029,.0),Vector3(.018,.011,.054),Vector3(.002,.034,.0)]
	for j in 4:
		for p in [j,4,(j+1)%4]:s.add_vertex(verts[p])
	s.generate_normals()
	return s.commit()

func tri(s,a,b,c,col):
	s.set_color(col)
	for v in [a,b,c]:s.add_vertex(v)

func wood(seed_id):
	var s=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true;m.roughness=.944;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	s.set_material(m)
	var count=14
	var root=[];var rim=[];var heart=[]
	var inner=Color("#d99b5c").srgb_to_linear()
	var bark=Color("#493126").srgb_to_linear()
	for i in count:
		var a=TAU*i/count
		var v=Vector3(cos(a),0.,sin(a))
		root.append(v*rng.randf_range(1.,1.66)-Vector3.UP*.44)
		var end=v*rng.randf_range(.72,.983)+Vector3.UP*(rng.randf_range(.79,1.09)+(.52 if posmod(i+seed_id,4)==0 else 0.))
		rim.append(end)
		heart.append(end*.748+Vector3.UP*.121)
	for i in count:
		var k=posmod(i+1,count)
		var color=bark*rng.randf_range(.75,1.42)
		tri(s,root[i],rim[k],rim[i],color)
		tri(s,root[i],root[k],rim[k],color*.83)
		tri(s,rim[i],rim[k],heart[i],inner*.76)
		tri(s,heart[i],rim[k],heart[k],inner*.82)
		tri(s,heart[i],heart[k],Vector3.UP*.74,inner*rng.randf_range(.78,1.12))
	s.generate_normals()
	return s.commit()

func scatter(pos:Vector3,vel:Vector3,size:float,num:int,floral:bool=false):
	while drift.size()>=19:
		var gone=drift.pop_front()
		gone[0].queue_free()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.use_colors=true
	mm.mesh=leaf_mesh
	mm.instance_count=num
	var palette=["#647536","#497332","#85943b","#41592f","#8eaf46","#bfd15d","#c2a34d"]
	if floral:palette.append_array(["#dc547a","#ee8790","#b9365f","#eec9c0"])
	for i in num:
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(rng.randfn(),rng.randfn()*.52,rng.randfn())*size))
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
		mm.set_instance_color(i,Color(palette[rng.randi_range(0,palette.size()-1)]).srgb_to_linear())
	var node=MultiMeshInstance3D.new()
	node.multimesh=mm
	node.custom_aabb=AABB(Vector3(-13,-15,-13),Vector3(26,29,26))
	node.position=pos;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_instance_shader_parameter("burst",Vector4(vel.x,vel.y,vel.z,6.9+size*4.1))
	host.props.add_child(node)
	drift.append([node,host.active_time])

func tick():
	for i in range(drift.size()-1,-1,-1):
		var spr=drift[i]
		var age=host.active_time-spr[1]
		if age>3.25:
			spr[0].queue_free();drift.remove_at(i)
		else:spr[0].set_instance_shader_parameter("seconds",age)

func cut_root(id:int,pos:Vector3,thickness:float,height:float):
	var base=StaticBody3D.new()
	base.position=pos
	base.collision_layer=2048;base.collision_mask=0
	var model=MeshInstance3D.new()
	model.mesh=stump_mesh[id%4]
	model.scale=Vector3(thickness,height,thickness)
	model.rotation.y=float(id)
	base.add_child(model)
	var stub=CylinderShape3D.new()
	stub.radius=thickness;stub.height=height*1.17
	var column=CollisionShape3D.new();column.shape=stub
	column.position.y=height*.5;column.set_meta("grove",id);base.add_child(column)
	host.props.add_child(base);stumps[id]=base

func pulverize(id):
	if not stumps.has(id):return
	var stub=stumps[id]
	splinters(stub.position+Vector3.UP*.25,Vector3.UP,1.6,4)
	stub.collision_layer=0
	stub.queue_free()
	stumps.erase(id)

func splinters(here:Vector3,dir:Vector3,force:float,n:int):
	for k in n:
		var side=rng.randf_range(.024,.087)
		var sz=Vector3(side,rng.randf_range(.112,.479),side*.83)
		var mat=host.material(["#714423","#996239","#cca067","#633d2d","#ae794c"][k%5],.024,.927)
		var velocity=(dir*1.1+host.scatter(1.45)+Vector3.UP*1.295)*force
		var shard=host.new_body(here+host.scatter(.19),sz,Basis.from_euler(host.scatter(2.31)),host.chip_meshes[k%5],mat,.18,velocity,host.scatter(9.7),rng.randf_range(2.84,5.71))
		shard.collision_mask=1

func landed(other_rid,ob,_other_shape,local_shape,rb,branches,born,h):
	if not ob is StaticBody3D or not is_instance_valid(rb) or rb.is_queued_for_deletion():return
	# The foot of the trunk often hits first while the canopy is still high up.
	# Only the separate crown collider can produce the broad leafy landing.
	if host.active_time-born<.23 or rb.has_meta("grounded"):return
	if rb.shape_owner_get_owner(rb.shape_find_owner(local_shape))!=branches:return
	rb.set_meta("grounded",true)
	landings+=1
	var tip:Vector3=branches.global_position
	# Read the contact point itself. A downward ray from the sphere center
	# misses sloping edges, the corner of a step or a vertical facade.
	var direct=PhysicsServer3D.body_get_direct_state(rb.get_rid())
	var found=false
	if direct:
		for j in direct.get_contact_count():
			if direct.get_contact_local_shape(j)==local_shape and direct.get_contact_collider(j)==other_rid:
				tip=direct.get_contact_collider_position(j)
				found=true
				break
	if not found:
		var floor_hit=world.cast(tip,tip-Vector3.UP*(branches.shape.radius+.85),1)
		if floor_hit:tip=floor_hit.position
	var vel=rb.linear_velocity
	scatter(tip+Vector3.UP*.22,vel*.51+Vector3.UP*.84,.99,31)
	foley.settle(rb.get_meta("plant",-1),tip,vel.length()+rb.angular_velocity.length()*h*.318,h)

func fell(id:int,direction:Vector3,source:int,energy:float):
	var data=world.release_tree(id)
	if data==null:return false
	if host.room:host.room.publish([2,id,direction.x,direction.y,direction.z,source,energy])
	var frame=Engine.get_physics_frames()
	if last_frame!=frame:last_frame=frame;moving=0
	var info=world.plant_info[id]
	var t:Transform3D=data[0]
	var dir=Vector3(direction.x,.0,direction.z).normalized()
	if dir.length_squared()<.5:dir=Vector3.FORWARD.rotated(Vector3.UP,1.742*id)
	var h=info.height
	var tree=info.tree
	var root=t.origin
	var flow=dir*clampf(energy,.58,1.84)
	var r=clampf(info.w*(.29 if tree else .57),.132,.84)
	var stump=clampf(h*.045,.23,.46) if tree else 0.
	var force=clampf(energy,.31,1.71)
	var species=info.name
	var floral=species.begins_with("red") or species.begins_with("pink")
	fallen_by_source[source]+=1
	if tree:
		tree_count+=1
		cut_root(id,root,r,stump)
		foley.snap(id,root+Vector3.UP*.86,force,h)
		if moving<8:splinters(root+Vector3.UP*stump,dir,force*1.95,5 if moving<3 else 2)
	else:
		bushes+=1
		var strength=force*.83
		if source!=BLAST and is_instance_valid(host.controller):
			strength=clampf(absf(host.controller.speed)*.065+.306,.36,1.)
		foley.brush(id,root+Vector3.UP*minf(.67,h*.58),strength)
	last_pos=root
	if moving<8 or tree:
		scatter(root+Vector3.UP*h*.664,flow*2.37+Vector3.UP*.83,minf(.98,info.w*(1.07 if tree else .32)),51 if tree else 21,floral)
		var dusts=3 if tree else 1
		for j in dusts:host.dust(root+Vector3.UP*.39,flow+host.scatter(),Color("#a28a6b"),1.84 if tree else .82,.78,0.)
	moving+=1
	if not tree and moving>8:return true
	var offset=Vector3.UP*(h*(.441 if tree else .462))
	var axis=Vector3.UP.cross(dir)
	var fall_speed=clampf((1.14+.697*force)*sqrt(8.7/maxf(h,4.)),.9,2.84)
	var vel=dir*clampf(fall_speed*offset.y*.73,1.37,9.78)+Vector3.UP*(.56+.78*force)
	if source==BLAST:vel+=flow*1.316+Vector3.UP*(1.366*force)
	if not tree:vel+=Vector3.UP*1.129
	var spin=axis*fall_speed+host.scatter(.19 if tree else 3.54)
	var rb=host.new_body(root+offset,Vector3(r*2.,h*.87,r*2.),Basis.IDENTITY,data[1],null,clampf(h*3.09,8.,48.) if tree else 1.95,vel,spin,14.41 if tree else 4.79,true)
	rb.set_meta("plant",id)
	rb.collision_mask=1|16|8
	rb.physics_material_override.bounce=.083
	rb.physics_material_override.friction=.853
	rb.angular_damp=.413 if tree else .791
	var view=rb.get_child(0)
	view.transform=Transform3D(t.basis,-offset)
	view.set_instance_shader_parameter("break_y",stump/t.basis.y.length())
	host.fragments[-1][3]=view.scale
	var bounds=view.transform*view.mesh.get_aabb()
	host.fragments[-1][5]=bounds
	host.fragments[-1][6]=bounds.get_center().length()+bounds.size.length()*.5+.43
	var stem=rb.get_child(1)
	if tree:
		var trunk=CapsuleShape3D.new()
		trunk.radius=r*.87
		trunk.height=maxf(h*.748-stump,2.*trunk.radius+.04)
		stem.shape=trunk
		stem.position.y=stump+trunk.height*.5-offset.y
		var crown=SphereShape3D.new()
		crown.radius=clampf(info.w*1.168,.48,h*.239)
		var branches=CollisionShape3D.new();branches.shape=crown
		branches.position.y=h*.763-offset.y;rb.add_child(branches)
		rb.contact_monitor=true;rb.max_contacts_reported=4
		rb.body_shape_entered.connect(landed.bind(rb,branches,host.active_time,h))
	return true

func blast(at:Vector3,dir:Vector3,radius:float,normal:Vector3,direct:int):
	var prev=world.fallen_trees.size()
	# Second hit clears a remaining stump, including a direct small-caliber hit.
	for id in stumps.keys():
		if direct==id or stumps[id].position.distance_squared_to(at)<radius*radius*.64:pulverize(id)
	if direct>=0:fell(direct,dir,BLAST,1.36)
	var origin=at+normal*.113
	for id in world.plants_near(at,radius+2.43):
		var info=world.plant_info[id]
		var root:Vector3=world.tree_trunks[id]
		var place=root+Vector3.UP*clampf(at.y-root.y,.13,info.height*.86)
		var reach=radius*(.948 if info.tree else 1.02)+info.w*(.342 if info.tree else .685)
		var distance=at.distance_to(place)
		if distance>=reach:continue
		if distance>1.27:
			var cover=world.cast(origin,place+Vector3.UP*.31,256)
			if cover and cover.position.distance_squared_to(place)>.26:continue
		fell(id,place-at+dir*.57,BLAST,1.711-1.056*distance/reach)
	return world.fallen_trees.size()-prev

func blade_contact(id:int,dir:Vector3,car):
	if not fell(id,dir,LOADER,.89):return false
	record_vehicle(car,true,1,1)
	return true
func record_vehicle(car,loader:bool,count:int,trunks:int):
	host.counter=host.atlas.broken+host.broken_crates+world.fallen_trees.size()
	host.all_broken+=count
	if trunks:
		last_tree_kmh=absf(car.speed)*3.6
		car.speed*=pow(.926 if loader else .776,mini(trunks,2))
		host.last_impact="推倒树木" if loader else "撞断树木"
		host.action.emit(last_pos,.419 if loader else .59,-trunks)

func sweep(car,dt:float,throttle:float):
	if absf(car.speed)<.156 and absf(throttle)<.055:return 0
	var mode=car.mode
	var forward=Hero.forward(car.heading)
	var side=Hero.right(car.heading)
	var sign_dir=signf(car.speed if absf(car.speed)>.222 else throttle)
	var dir=forward*sign_dir
	var trailer=sign_dir<0.
	var dist=absf(car.speed)*dt+.028
	var loader=mode==2
	var width=1.647 if loader and not trailer else 1.432 if loader else 1.008
	var head=(2.146 if trailer else 2.119) if not loader else 2.193 if trailer else 3.183
	var old=world.fallen_trees.size()
	var n=tree_count
	var speed=absf(car.speed)
	var can_break_trunk=loader or speed*3.6>=TREE_KMH
	var power=clampf(speed*.049+.397,.53,1.81) if not loader else .894
	var source=LOADER if loader else SPORT
	var delta=car.lateral*dt
	for id in world.plants_near(car.position,head+dist+2.3):
		var info=world.plant_info[id]
		var t=world.tree_trunks[id]-car.position
		var z=t.dot(dir)
		var radius=.286 if info.tree else clampf(info.w*.608,.214,1.05)
		var travel=clampf((z-head)/maxf(.028,dist),0.,1.)
		var x=t.dot(side)-delta*travel
		if z< -radius-.46 or z>head+dist+radius or absf(x)>width+radius:continue
		if t.y>(2.43 if loader else 1.282) or t.y+info.height<.123:continue
		if Vector2(maxf(0.,absf(x)-width),maxf(0.,z-head-dist)).length_squared()>radius*radius:continue
		if info.tree and not can_break_trunk:
			if host.active_time-last_slow>3.3 and z>=0. and throttle*sign_dir>.03:
				last_slow=host.active_time
				host.status.emit("树干挡路　·　跑车需达到 "+str(int(TREE_KMH))+" km/h，或用推土机",1.83)
			continue
		if z>1.6:
			var from=car.position+side*clampf(x,-width,width)+Vector3.UP*.68
			var cover=world.cast(from,world.tree_trunks[id]+Vector3.UP*.681,256)
			if cover and cover.position.distance_squared_to(from)<(z-.22)*(z-.22):continue
		fell(id,dir+side*clampf(x*.417,-.67,.67),source,power)
	for idx in (car.get_slide_collision_count() if can_break_trunk else 0):
		var c=car.get_slide_collision(idx)
		if c.get_collider()==null or not (int(c.get_collider().collision_layer)&2):continue
		if (c.get_position()-car.position).dot(dir)<-.52:continue
		var shape=c.get_collider_shape()
		if shape and shape.has_meta("grove"):fell(shape.get_meta("grove"),dir,source,power)
	var count=world.fallen_trees.size()-old
	if count:record_vehicle(car,loader,count,tree_count-n)
	return count
