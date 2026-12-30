extends Node3D
# All mutable objects live in this layer. Architectural ownership stays in the game campus.
signal action(point:Vector3,power:float,count:int)
signal status(text:String)
var world
var enabled=false
var room
var props:Node3D
var fragments:Array=[]
var deferred_parts:Array=[]
var last_work_frame:=-1
var last_prefetch:=-1.
var opened_frame:=-1
var work_usec:=0
var peak_impact:=0
var peak_debris:=0
var wing_gun=preload("res://code/wing_gun.gd").new()
var sky=preload("res://code/sky_orbs.gd").new()
var marks=preload("res://code/ground_marks.gd").new()
var green=preload("res://code/greenery.gd").new()
var contact_delay:=0.
var solid_cooldown:=0.
var next_stone:=false
var next_grit:=false
var sweep_shape=BoxShape3D.new()
var vehicle_query=PhysicsShapeQueryParameters3D.new()
var effects=preload("res://code/impact_fx.gd").new()
var crates:Array=[]
var counter:=0
var pulse_time:=0.
var heat:=0.
var mat_cache={}
var rng=RandomNumberGenerator.new()
var active_time:=0.
var all_broken=0
var reset_count=0
const Atlas=preload("res://code/fracture.gd")
const Hero=preload("res://code/player.gd")
const NAMES=["火箭筒","连发冲击炮","重力榴弹炮"]
const LOCKS=[.815,.134,1.156]
const TINT=["#ffb144","#45f5eb","#df8bff"]
const VFX=preload("res://materials/cloud.gdshader")
const MISSILE=preload("res://vehicles/tailstar.glb")
var atlas=Atlas.new()
var weapon:=0
var guns: Array=[]
var mount:Node3D
var kick:=0.
var clouds: Array=[]
var smoke: QuadMesh
var rockets: Array=[]
var dozer_wait:=0.
var projectiles_hit:=0
var active_mode:=0
var blade_breaks:=0
var last_point:=Vector3.ZERO
var panel_counts: Array=[0,0,0]
var failed_shots:=0
var last_impact:=""
var chip_meshes: Array=[]
var real_shards:=0
var secondary_hits:=0
var last_blast_from:=Vector3.ZERO
var last_shot_msec:=0
var impacts_pending: Array=[]
var crumble_clock:=0.
var land_events:=0
var stop_repeat:=0.
var controller
signal quiet_scene
signal positioned(point:Vector3,name:String,volume:float,pitch:float)
signal sound(name:String,volume:float,pitch:float)

var collision_defer:=false
var limit=168
var broken_crates:=0
var shots:=0

func build(scene):
	world=scene
	rng.seed=142931
	props=Node3D.new();add_child(props)
	atlas.init(world)
	green.init(self);marks.init(world);sky.build(self)
	mount=Node3D.new();add_child(mount)
	for name1 in ["comet","flux","orbit"]:
		var gun=load("res://vehicles/"+name1+".glb").instantiate()
		guns.append(gun)
		mount.add_child(gun)
	mount.visible=false
	smoke=QuadMesh.new()
	var m=ShaderMaterial.new()
	m.shader=VFX
	smoke.material=m
	add_child(effects);effects.build(self)
	for j in 5:
		var stone=PrismMesh.new()
		stone.left_to_right=.18+j*.129
		chip_meshes.append(stone)
	choose(0,false)

func material(color:String,metal:float=0.,rough:float=.39):
	var key=color+str(metal)
	if not mat_cache.has(key):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(color);m.metallic=metal;m.roughness=rough
		mat_cache[key]=m
	return mat_cache[key]

func piece_box(par:Node3D,center:Vector3,size:Vector3,color,rot:Vector3=Vector3.ZERO):
	var v=MeshInstance3D.new()
	var m=BoxMesh.new();m.size=size;m.material=color
	v.mesh=m;v.position=center;v.rotation=rot
	par.add_child(v)
	return v

func shaped(body:CollisionObject3D,size:Vector3):
	var collider=CollisionShape3D.new()
	var box=BoxShape3D.new();box.size=size
	collider.shape=box
	body.add_child(collider)

var crate_models={}
var shared_chip=BoxMesh.new()
var pooled_boxes=[]
func crate_model(id:int,width:Vector3,wood,shell,panel):
	if crate_models.has(id):return crate_models[id]
	var holder=Node3D.new()
	piece_box(holder,Vector3.ZERO,width*.933,wood)
	for s in [-1,1]:
		for t in [-1,1]:
			piece_box(holder,Vector3(s*.502,t*.484,0),Vector3(.104,.112,1.117),shell)
			piece_box(holder,Vector3(s*.505,0,t*.5),Vector3(.105,1.1,.11),shell)
			piece_box(holder,Vector3(0,t*.488,s*.497),Vector3(1.12,.124,.123),shell)
		for t in [-1,1]:
			piece_box(holder,Vector3(.0,.0,s*.539),Vector3(1.173,.099,.046),panel,Vector3(0.,0.,PI*.25*t))
		for idx in range(-1,2):piece_box(holder,Vector3(s*.537,.0,idx*.2),Vector3(.05,.539,.094),panel,Vector3(-.393,0,0))
	var dest=ArrayMesh.new()
	for surface in [wood,shell,panel]:
		var combine=SurfaceTool.new()
		combine.begin(Mesh.PRIMITIVE_TRIANGLES)
		combine.set_material(surface)
		for item in holder.get_children():
			if item.mesh.material==surface:
				combine.append_from(item.mesh,0,item.transform)
		combine.commit(dest)
	holder.free()
	crate_models[id]=dest
	return dest

func crate(site:Vector3,basis:Basis,kind:int):
	var b=StaticBody3D.new()
	b.collision_layer=4;b.collision_mask=0
	var color=["#e99424","#da633c","#39a294"][kind%3]
	var wood=material(color,.088,.597)
	var shell=material("#222f3b",.398,.42)
	var panel=material("#ffdb85",.057)
	var width=Vector3(1.136,1.115,1.136)
	var model=MeshInstance3D.new()
	model.mesh=crate_model(kind%3,width,wood,shell,panel)
	b.add_child(model)
	shaped(b,width)
	b.set_meta("crate",kind)
	b.transform=Transform3D(basis,site)
	props.add_child(b);crates.append(b)

func stack(at:Vector3,angle:float,width:int,levels:int):
	var basis=Basis(Vector3.UP,-angle)
	for k in levels:
		for j in width-k:
			var p=at+basis.x*((j-(width-k-1)*.5)*1.176)
			var hit=world.cast(p+Vector3.UP*1.5,p-Vector3.UP*3.,1)
			if not hit:continue
			p.y=hit.position.y+.558+k*1.124
			crate(p,basis,crates.size())

func place_props():
	if not pooled_boxes.is_empty():
		for box in pooled_boxes:
			box.collision_layer=4
			box.visible=true
			crates.append(box)
		return
	# Sandbox-only course on the straight sections, away from the spawn and the pavement.
	stack(Vector3(-558.115,-7.2,100.99),.954,3,2)
	stack(Vector3(-514.723,-6.3,69.766),.922,3,2)
	stack(Vector3(-454.92,-2.,24.17),.939,4,3)
	stack(Vector3(76.31,-2.87,173.52),-.606,3,2)
	stack(Vector3(101.76,-2.73,171.05),-.606,4,3)
	stack(Vector3(-23.571,.0,35.39),-2.19,3,2)
	stack(Vector3(-139.98,.2,27.76),.967,3,2)
	stack(Vector3(-58.87,-2.53,-3.3),1.31,3,2)
	stack(Vector3(-562.34,-5.,190.),.691,4,3)

func choose(id:int,notify=true):
	weapon=posmod(id,3)
	for k in guns.size():guns[k].visible=k==weapon
	kick=0.
	if notify:
		var visible_name=NAMES[weapon]
		if controller and controller.mode==4:
			visible_name=sky.NAMES[weapon]+"  ·  "+str(sky.COUNTS[weapon])+" 枚"
			if sky.remaining>0 and weapon!=sky.pattern:visible_name="下一串　"+visible_name
		status.emit(str(weapon+5)+"　"+visible_name,1.04)
		sound.emit("select",-22.,1.13+weapon*.07)

func pose(cam,player,dt):
	controller=player
	active_mode=player.mode
	mount.visible=enabled and player.rig.visible and active_mode!=4
	if not enabled:return
	kick=move_toward(kick,0.,dt*4.2)
	# Keep a clear view behind the vehicle when debris passes through the chase arm.
	var eye=cam.global_position
	if (active_mode in [2,4] or absf(player.speed)>7.) and active_time>=last_prefetch and atlas.dirty.is_empty():
		last_prefetch=active_time+.135
		var f=Hero.forward(player.heading)
		var o=player.position+Vector3.UP if active_mode==2 else eye
		var upcoming=world.cast(o,o+f*19. if active_mode==2 else o-cam.global_basis.z*237.,256)
		if upcoming and upcoming.collider.has_meta("panel"):
			atlas.prime(int(upcoming.collider.get_meta("panel")))
			atlas.prime_point(upcoming.position,3.2 if active_mode==2 else 4.8)
	var target=player.position+Vector3.UP*[1.,1.04,1.81,1.06,1.2][player.mode]
	var delta=target-eye
	var length=maxf(.001,delta.length_squared())
	for frag in fragments:
		var rb=frag[0]
		if not is_instance_valid(rb):continue
		# A tree has a wide, mostly empty canopy. Only clip the narrow part
		# between the camera and the driver, leaving the falling trunk visible.
		if rb.has_meta("plant"):
			frag[1].set_instance_shader_parameter("sight",Vector4(target.x,target.y,target.z,.691 if player.mode==0 else .988))
			continue
		var t=clampf((rb.position-eye).dot(delta)/length,0.,1.)
		var closest=eye+delta*t
		var radius=frag[6]
		var fade=0.
		var d2=rb.position.distance_squared_to(closest)
		if d2<radius*radius:
			if frag[4]:
				var to_local_space=rb.basis.transposed()
				var local_eye=to_local_space*(eye-rb.position)
				var local_target=to_local_space*(target-rb.position)
				var limits:AABB=frag[5]
				# Catch flying slabs and especially frames that can span several metres.
				if limits.has_point(local_eye) or limits.intersects_segment(local_eye,local_target)!=null:
					fade=1.
				elif t<.98 and limits.grow(.37).intersects_segment(local_eye,local_target)!=null:
					fade=.679
			elif t<.96:fade=clampf(1.29-sqrt(d2)/radius,0.,.94)
		var old=frag[1].transparency
		if fade>=1.:frag[1].transparency=1.
		elif old>0. or fade>0.:
			frag[1].transparency=move_toward(old,fade,dt*(24. if fade>old else 6.8))
	if active_mode==4:return
	var h=player.avatar.height
	var side=Hero.right(cam.yaw)
	var forward=Hero.forward(cam.yaw)
	var y=[clampf(h*.736,.81,1.285),1.47,2.613,1.28][active_mode]
	var shift=[.477,.718,.672,.569][active_mode]
	var size=[.926,.78,.93,.812][active_mode]
	var grip=player.position+Vector3.UP*(y+player.visual_step)+side*shift+forward*(.07-.154*kick)
	if active_mode==2:grip+=Hero.forward(player.heading)*.06
	if active_mode==0:
		var diff=angle_difference(player.heading,cam.yaw)
		player.avatar.rotation.y=lerp_angle(player.avatar.rotation.y,PI-diff,1.-exp(-dt*18.))
	mount.position=grip
	var aim=(-cam.global_basis.z+Vector3.UP*kick*.084).normalized()
	mount.basis=Basis.looking_at(aim).scaled(Vector3.ONE*size)

func clear_objects():
	quiet_scene.emit()
	for o in props.get_children():
		if o.has_meta("crate"):
			o.collision_layer=0
			o.visible=false
			if not pooled_boxes.has(o):pooled_boxes.append(o)
			continue
		if o is CollisionObject3D:o.collision_layer=0
		if o is RigidBody3D:o.freeze=true
		props.remove_child(o);o.queue_free()
	deferred_parts.clear()
	sky.reset()
	wing_gun.reset()
	crates.clear();fragments.clear();effects.reset();clouds.clear();rockets.clear()
	atlas.restore()
	green.reset();marks.reset();contact_delay=0.;solid_cooldown=0.
	world.reset_trees()
	heat=0.;pulse_time=0.;counter=0;broken_crates=0;shots=0
	dozer_wait=0.;kick=0.;last_impact="";panel_counts=[0,0,0]
	projectiles_hit=0;blade_breaks=0;real_shards=0
	failed_shots=0;secondary_hits=0
	impacts_pending.clear();land_events=0;crumble_clock=0.;stop_repeat=0.

func set_mode(value:bool):
	enabled=value
	mount.visible=enabled
	if not enabled and controller!=null:controller.avatar.rotation.y=PI
	world.set_activity(enabled)
	reset(false)

func reset(notify:=true):
	clear_objects()
	if enabled:place_props()
	if notify:
		if room:room.publish([0])
		reset_count+=1
		stop_repeat=.22
		status.emit("建筑、物件和植被已全部复原")

func dust(at:Vector3,vel:Vector3,color:Color,scale:float,life:float,fire:float):
	if clouds.size()>[88,166,210][world.quality]:
		var old=clouds.pop_front()
		old[0].queue_free()
	var puff=MeshInstance3D.new()
	puff.mesh=smoke
	puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.extra_cull_margin=4.
	props.add_child(puff)
	puff.position=at
	puff.scale=Vector3.ONE*scale*.247
	var gain=[1.02,.85,.96,.32][world.time_id]
	puff.set_instance_shader_parameter("shade",color)
	var param=Vector4(.0,rng.randf()*17.2,fire,gain)
	puff.set_instance_shader_parameter("flow",param)
	clouds.append([puff,vel,active_time,life,scale,param])

func scatter(scale=1.):
	return Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()*scale

func hot_material(tone:String):
	if mat_cache.has(tone):return mat_cache[tone]
	var glow=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color=Color(tone)
	glow.emission_enabled=true;glow.emission=Color(tone)
	glow.emission_energy_multiplier=3.22
	mat_cache[tone]=glow
	return glow

func flash(at:Vector3,n:Vector3,power:float,color:String,kind:int):
	effects.burst(at,n,power,kind)

func new_body(loc:Vector3,extent:Vector3,basis:Basis,model,skin,mass:float,vel:Vector3,spin:Vector3,life:float,chunk:=false):
	var rb=RigidBody3D.new()
	rb.collision_layer=16
	rb.collision_mask=1|2|4|16|8
	rb.mass=clampf(mass,.108,49.)
	rb.angular_damp=.28 if chunk else .417
	rb.linear_damp=.083
	rb.gravity_scale=1.
	rb.continuous_cd=chunk and vel.length()>5.
	var phys=PhysicsMaterial.new()
	phys.friction=rng.randf_range(.53,.86)
	phys.bounce=rng.randf_range(.086,.219) if chunk else rng.randf_range(.224,.426)
	rb.physics_material_override=phys
	rb.transform=Transform3D(basis,loc)
	var view=MeshInstance3D.new()
	view.mesh=model
	if skin:
		view.material_override=skin
		view.scale=extent
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	rb.add_child(view)
	if chunk and model is ArrayMesh and model.has_meta("physical"):
		var poly=ConvexPolygonShape3D.new()
		poly.margin=.011
		poly.points=atlas.solid_envelope()
		var collider=CollisionShape3D.new();collider.shape=poly
		rb.add_child(collider)
		rb.contact_monitor=true
		rb.max_contacts_reported=2
		rb.body_entered.connect(on_landing.bind(rb,active_time))
	else:
		shaped(rb,(extent*(.616 if chunk else .83)).max(Vector3(.091,.091,.091)))
	props.add_child(rb)
	rb.linear_velocity=vel.limit_length(25.4)
	rb.angular_velocity=spin
	var box=AABB(-extent*.5,extent)
	if chunk:
		box=model.get_aabb().grow(.185)
	var radius=(box.get_center().length()+box.size.length()*.5+.48) if chunk else .564
	fragments.append([rb,view,active_time+life,view.scale,chunk,box,radius])
	while fragments.size()>limit:
		var entry=fragments.pop_front()
		entry[0].collision_layer=0
		entry[0].queue_free()
	return rb

func chip(loc:Vector3,tone:Color,r:float,v:Vector3,glass:=false):
	var dims=Vector3(r*rng.randf_range(.57,1.4),r*rng.randf_range(.61,1.32),r*(.128 if glass else rng.randf_range(.36,1.01)))
	var col=tone.lerp(Color("#84cae1") if glass else Color("#9d9485"),.43)
	var skin=material(col.to_html(false),.41 if glass else .087,.213 if glass else .768)
	var rotation=Basis.from_euler(scatter(2.4))
	new_body(loc,dims,rotation,chip_meshes[rng.randi_range(0,4)],skin,maxf(.13,r*r*r*6.5),v,scatter(rng.randf_range(3.,12.4)),rng.randf_range(3.3,7.6))

func release(ids:Array,point:Vector3,dir:Vector3,power:float,kind:int):
	if ids.is_empty():return
	var collapse=kind==-2
	var blade=kind==-1
	var budget=clampi(6+int(power*10),4,22) if not collapse else 10
	if kind==1:budget=4
	# Mix detached window frames and original slabs with a small amount of loose rubble.
	ids.sort_custom(func(a,b):return atlas.sizes[a]>atlas.sizes[b])
	var block_count=0
	var goal=min(budget,ids.size())
	var density=clampi(ceili(float(ids.size())/float(goal)),1,4)
	for j in ids.size():
		var k=ids[j]
		var p=atlas.box_centers[k]
		var dv=p-point
		var col=atlas.color_of(k)
		var glass=(atlas.shade[k]>>24)==1
		var push=(dv.normalized()*.77+dir*.697+Vector3.UP*.528+scatter(.353)).normalized()
		if blade:push=(dir+Vector3.UP*.236+scatter(.247)).normalized()
		var impulse=push*power*rng.randf_range(4.62,9.73)
		if collapse:impulse=scatter(.768)+Vector3.DOWN*1.44
		if (j%density==0 or ids.size()-j<=goal-block_count) and block_count<goal and atlas.sizes[k]>.085:
			if deferred_parts.size()>=72:deferred_parts.pop_front()
			deferred_parts.append([k,p,impulse,glass,collapse,active_time,blade])
			block_count+=1
		if j<min(14,ids.size()) and j%2==0 and kind not in [0,2]:
			var dust_tint=col.lerp(Color("#b2aba5"),.591)
			dust_tint.a=.624
			dust(p,impulse*.26+Vector3.UP*.779,dust_tint,2.856,rng.randf_range(.725,1.361),.0)
		if j<(4 if blade or kind==1 else 12):
			chip(p+scatter(.349),col,rng.randf_range(.137,.507),impulse+scatter(4.81),glass)
		if j>24 and block_count>=goal:break

func emit_chunk(item):
	var k:int=item[0]
	var p:Vector3=item[1]
	var impulse:Vector3=item[2]
	var glass:bool=item[3]
	var collapse:bool=item[4]
	var delay=clampf(active_time-item[5],0.,.083)
	var mi=atlas.detached_mesh(k)
	if not mi:return
	var ext=(atlas.half[k]*2.).max(Vector3(.076,.076,.076))
	var m=clampf(atlas.sizes[k]*(.711 if glass else 1.54),.32,48.)
	var spin=scatter(rng.randf_range(.541,1.773) if collapse else rng.randf_range(1.172,5.43))
	mi.set_meta("physical",true)
	p+=impulse*delay*.46
	var body=new_body(p,ext,Basis.IDENTITY,mi,null,m,impulse,spin,rng.randf_range(10.2,15.6),true)
	body.set_meta("source_panel",k)
	if item[6]:body.set_meta("blade_debris",true)
	real_shards+=1

func background_work():
	var frame=Engine.get_process_frames()
	if last_work_frame==frame:return
	last_work_frame=frame
	var t=Time.get_ticks_usec()
	atlas.drain_reads(false)
	if opened_frame==frame:return
	if not atlas.dirty.is_empty():atlas.flush(3270)
	var before=Time.get_ticks_usec()
	for a in 4:
		if deferred_parts.is_empty():break
		var k=deferred_parts[0][0]
		var ready=true
		for j in range(atlas.tile_offsets[k],atlas.tile_offsets[k+1]):
			var tile=atlas.links[j]
			if not atlas.cache.has(tile):
				atlas.prime(tile)
				ready=false
		if not ready:break
		emit_chunk(deferred_parts.pop_front())
		if Time.get_ticks_usec()-t>5130 or Time.get_ticks_usec()-before>1910:break
	peak_debris=maxi(peak_debris,Time.get_ticks_usec()-before)
	work_usec=maxi(work_usec,Time.get_ticks_usec()-t)

func _exit_tree():
	atlas.drain_support()

func break_crate(obj:Node3D,point:Vector3,impact:Vector3):
	if not obj.visible or obj.collision_layer==0:return 0
	if room:room.publish([3,crates.find(obj),point.x,point.y,point.z,impact.x,impact.y,impact.z])
	obj.visible=false;obj.collision_layer=0
	var basis=obj.global_basis;var at=obj.global_position
	var c=int(obj.get_meta("crate"))
	var skin=material(["#e99424","#da633c","#39a294"][c%3],.088,.597)
	for i in 2:
		for j in 2:
			for k in 2:
				var loc=at+basis*Vector3((i-.5)*.557,(j-.5)*.55,(k-.5)*.541)
				var vel=((loc-point).normalized()+impact*.89+Vector3.UP*.48+scatter(.29)).normalized()*rng.randf_range(5.,11.19)
				new_body(loc,Vector3(.532,.511,.521),basis,shared_chip,skin,.693,vel,scatter(6.4),rng.randf_range(5.5,9.27))
	broken_crates+=1
	return 1

func scatter_loose(point:Vector3,normal:Vector3,distance:float,strength:float):
	# Re-energise only the existing debris. Keep direct hits distinct from
	# rebounds and do not affect the third-person camera rig.
	var range_sq=distance*distance
	var probe=point+normal*.38
	for entry in fragments:
		var rb=entry[0]
		if not is_instance_valid(rb) or rb.freeze or rb.is_queued_for_deletion():continue
		var delta=rb.position-probe
		var dsq=delta.length_squared()
		if dsq>=range_sq:continue
		var d=sqrt(dsq)
		if d>.8:
			var wall=world.cast(probe,rb.position,1|4)
			if wall and (wall.position-rb.position).length_squared()>.34:continue
		var fade=pow(1.-d/distance,1.48)
		var radial=delta.normalized()+Vector3.UP*.52+normal*.143
		var kick_speed=clampf(strength*fade/(.81+sqrt(rb.mass)*.138),.0,17.)
		if kick_speed<.315:continue
		rb.sleeping=false
		rb.apply_central_impulse(radial.normalized()*kick_speed*rb.mass)
		rb.angular_velocity=(rb.angular_velocity+scatter(kick_speed*.45)).limit_length(13.4)
		if kick_speed>4.31:
			rb.remove_meta("landed")
			rb.continuous_cd=true
		secondary_hits+=1

func impact(at:Vector3,dir:Vector3,object,amt:float,kind:int=0,normal=Vector3.UP,plant:int=-1):
	if not enabled:return 0
	var t_before=Time.get_ticks_usec()
	var n=0
	var blade=kind==-1
	last_impact=""
	var r=3.14 if blade else [6.05,1.62,7.8][kind]
	var power=2.41 if blade else [2.69,1.4,3.26][kind]
	var tile=-1
	var plants=0
	if kind>=0:
		last_blast_from=at
		scatter_loose(at,normal,r*1.67,[19.64,6.88,22.14][kind])
		plants=green.blast(at,dir,r,normal,plant)
	if object!=null and object.has_meta("panel"):tile=int(object.get_meta("panel"))
	if object!=null and object.has_meta("crate"):n+=break_crate(object,at,dir)
	for c in crates:
		if c.visible and c.position.distance_to(at)<(1.83 if blade else r*.76):
			n+=break_crate(c,at,dir)
	if blade and object!=null and object.get_meta("family","") in ["fixture","lamp","vehicle","edge"]:
		r=1.444
	var count_before=atlas.rebuilds
	var ids=atlas.hit(at,dir,r,power,blade,tile)
	marks.stamp(at,r,ids,atlas,blade)
	if room and (not blade or not ids.is_empty()):
		room.panels(ids,at,dir,amt,kind,normal,r)
	if atlas.rebuilds>count_before:opened_frame=Engine.get_process_frames()
	var mass=ids.size()
	if mass>0:
		last_impact=atlas.last_label
		release(ids,at,dir,amt,kind)
		if blade:blade_breaks+=mass
		else:panel_counts[kind]+=mass
	else:last_impact="木箱" if n else ""
	n+=mass
	if plants>0:
		last_impact=("植被" if n==0 else last_impact+" · 植被 "+str(plants)+" 株")
	counter=atlas.broken+broken_crates+world.fallen_trees.size()
	all_broken+=n+plants
	last_point=at
	if not blade or n>0:
		var tint="#ffd17f" if blade else TINT[kind]
		flash(at,normal,amt,tint,kind)
		if not blade and object and int(object.collision_layer)&4096:effects.splash(at,kind)
		action.emit(at,amt,n if n else -plants)
		if n>0:surface_cue(at,ids,blade,plants)
		if not blade:
			var dist=at.distance_to(controller.position) if controller!=null else 0.
			if kind!=1:positioned.emit(at,"eruption",-8.8-minf(20.,dist*.145),.824 if kind==2 else rng.randf_range(.92,1.077))
			elif n>0:positioned.emit(at,"rubble",-23.,1.37)
	peak_impact=maxi(peak_impact,Time.get_ticks_usec()-t_before)
	return n+plants

# A planter, curb or stone arch can break in the same pass as its hedge.
# Use the fractured pieces rather than treating every destruction event as glass.
func surface_cue(at:Vector3,ids:Array,blade:bool,plants:int):
	if blade and solid_cooldown>0.:return
	var distance=at.distance_to(controller.position) if controller!=null else 0.
	var loss=minf(22.,distance*.239)
	var panes=0
	for id in ids:
		if atlas.shade[id]>>24==1:panes+=1
	if blade:solid_cooldown=.281
	if ids.is_empty():
		# Wooden boxes are counted separately from architectural panels.
		positioned.emit(at,"bark_b",-17.8-loss,1.16)
	elif panes>0 and (panes*5>=ids.size() or panes>=4):
		positioned.emit(at,"shatter",(-18.9 if blade else -14.8)-loss,1.017 if panes>4 else 1.126)
	elif blade:
		next_stone=not next_stone
		var force=minf(1.,sqrt(float(ids.size()))*.23)
		positioned.emit(at,"masonry" if next_stone else "masonry_b",-21.1+force*4.1-loss,1.094-force*.193)
	elif plants==0:
		# Explosions and foliage have their own attack when uprooting plants.
		positioned.emit(at,"masonry",-17.3-loss,.925)

func plow(car,dt:float,throttle:float):
	if not enabled or car.mode!=2 or stop_repeat>0.:return
	dozer_wait=maxf(0.,dozer_wait-dt)
	var dir=Hero.forward(car.heading)
	var side=Hero.right(car.heading)
	if throttle<.04 and car.speed<.49:return
	var bottom=.103+car.lift*.654
	var origin=car.position+dir*1.98+Vector3.UP*(bottom+car.track_pitch*2.16)
	var dist=1.046+maxf(0.,car.speed*dt)+.137
	# Sweep the cutting edge and its upper lip. Contact works even on a dead stop.
	for chunk in fragments:
		var rb=chunk[0]
		if not is_instance_valid(rb) or rb.is_queued_for_deletion():continue
		var d:Vector3=rb.position-origin
		if absf(d.dot(side))<2.12 and d.dot(dir)>-.68 and d.dot(dir)<dist+.68 and d.y>-.41 and d.y<1.866:
			var boost=(dir*(maxf(1.,car.speed-rb.linear_velocity.dot(dir))+.3)+Vector3.UP*.47)
			rb.apply_central_impulse(boost*rb.mass*.39)
	if dozer_wait>0.:return
	# Resolve the exact contact left by the previous swept chassis movement too.
	# Thin oblique slivers or a lintel between the blade samples must not catch the cab.
	for k in car.get_slide_collision_count():
		var c=car.get_slide_collision(k)
		var obj=c.get_collider()
		if not is_instance_valid(obj) or (c.get_position()-car.position).dot(dir)<-.172:continue
		if (obj.collision_layer&2)>0:
			var shape=c.get_collider_shape()
			if shape and green.blade_contact(shape.get_meta("grove",-1),dir,car):dozer_wait=.048
			return
		if obj.has_meta("panel") or obj.has_meta("crate"):
			if impact(c.get_position(),dir,obj,.63,-1,c.get_normal())>0:
				dozer_wait=.053
				car.speed=maxf(car.speed,1.915)
				return
	var best=null
	var closest=10.
	for off in [0.,-.831,.831,-1.602,1.602]:
		for y in [.238,.782,1.29,1.967]:
			var begin=origin+side*off+Vector3.UP*y
			var test=world.cast(begin-dir*.66,begin+dir*dist,256|4|2)
			if test and test.position.distance_to(begin)<closest:
				best=test
				closest=test.position.distance_to(begin)
	if best!=null:
		if (best.collider.collision_layer&2)>0:
			var oid=best.collider.shape_find_owner(best.shape)
			if green.blade_contact(best.collider.shape_owner_get_owner(oid).get_meta("grove",-1),dir,car):dozer_wait=.053
			return
		var p=best.position
		p.y=clampf(p.y,origin.y+.634,origin.y+1.48)
		var result=impact(p,dir,best.collider,.73,-1,-dir)
		dozer_wait=.083 if result else .033
		if result:
			car.speed=maxf(car.speed*.864,minf(2.42,throttle*2.42))

func shoot(camera:Camera3D,player):
	if not enabled or pulse_time>0.:return
	pose(camera,player,0.)
	if player.mode==4:
		sky.fire(player,weapon)
		return
	pulse_time=LOCKS[weapon]
	shots+=1
	kick=[1.,.217,.91][weapon]
	var start=camera.global_position
	var d=-camera.global_basis.z
	var projectile_mask=1|2|4|1024|2048|(4096 if d.y<0. else 0)
	var target=world.cast(start,start+d*245.,projectile_mask)
	if target and (int(target.collider.collision_layer)&2048) and (target.position-mount.position).dot(d)<.0:
		target=world.cast(mount.position,mount.position+d*245.,projectile_mask)
	var to=target.position if target else start+d*202.
	if target:
		if target.collider.has_meta("panel"):atlas.prime(int(target.collider.get_meta("panel")))
		atlas.prime_point(to,[6.05,1.62,7.8][weapon])
	var p=mount.position
	var origin=mount.to_global(Vector3(0.,0.,-[1.034,.745,.669][weapon]))
	var clear=world.cast(player.position+Vector3.UP*[1.081,1.116,1.88,1.178][player.mode],origin,1|2|4|1024)
	var aim=(to-origin).normalized()
	if aim.dot(d)<.043:aim=d
	sound.emit(["whoosh","flux","thunk"][weapon],[-12.9,-17.3,-11.9][weapon],rng.randf_range(.937,1.037))
	if clear:
		impact(clear.position,d,clear.collider,[1.153,.47,1.372][weapon],weapon,clear.normal,world.plant_id(clear))
		projectiles_hit+=1
		return
	var ball=Node3D.new()
	props.add_child(ball)
	ball.position=origin
	var tone=hot_material(TINT[weapon])
	var light=OmniLight3D.new()
	light.light_color=Color(TINT[weapon]);light.light_energy=ifast(weapon)
	light.omni_range=4.22
	ball.add_child(light)
	var vel=aim*[68.,138.,35.6][weapon]
	if weapon==0:
		var model=MISSILE.instantiate()
		ball.add_child(model)
		model.scale=Vector3.ONE*1.21
		dust(origin,-aim*.853,Color("#f1c497"),1.36,.31,1.21)
	elif weapon==1:
		piece_box(ball,Vector3.ZERO,Vector3(.071,.071,1.184),tone)
	else:
		var orb=MeshInstance3D.new()
		var mesh=SphereMesh.new();mesh.radius=.211;mesh.height=.422
		mesh.material=tone;orb.mesh=mesh;ball.add_child(orb)
		for k in 2:
			var ring=TorusMesh.new();ring.inner_radius=.188;ring.outer_radius=.266
			ring.material=material("#34253e",.39)
			var m=MeshInstance3D.new();m.mesh=ring;ball.add_child(m);m.rotation.z=PI*.5*k
		vel.y+=clampf(to.distance_to(origin)*.146,1.12,8.37)
	ball.basis=Basis.looking_at(vel.normalized())
	rockets.append([ball,vel,weapon,active_time,0,active_time])
	last_shot_msec=Time.get_ticks_msec()

func ifast(index):
	return [5.47,2.989,4.45][index]

func trajectories(dt:float):
	for i in range(rockets.size()-1,-1,-1):
		var p=rockets[i]
		var ball=p[0]
		var mode=p[2]
		var age=active_time-p[3]
		var g=Vector3.DOWN*9.81 if mode==2 else Vector3.ZERO
		var ray_end=ball.position+p[1]*dt+g*dt*dt*.5
		p[1]+=g*dt
		var hit=world.cast(ball.position,ray_end,1|2|4|1024|2048|(4096 if p[1].y<0. else 0))
		var wing_round=p.size()>6 and p[6]
		var expired=age>(wing_gun.LIFE if wing_round else [3.7,1.95,2.82][mode])
		if hit or expired:
			var n=hit.normal if hit else Vector3.UP
			var obj=hit.collider if hit else null
			if hit and mode==2 and not (int(obj.collision_layer)&4096) and p[4]==0 and n.y>.628 and (obj.has_meta("pavement") or (not obj.has_meta("panel") and not obj.has_meta("crate") and world.plant_id(hit)<0)) and age<2.36:
				ball.position=hit.position+n*.036
				p[1]=p[1].bounce(n)*.497
				p[4]=1
				sound.emit("bump",-18.,1.62)
				continue
			if hit or mode==2:
				impact(hit.position if hit else ball.position,p[1].normalized(),obj,[1.153,.47,1.372][mode],mode,n,world.plant_id(hit))
				projectiles_hit+=1
				if wing_round:
					wing_gun.hits+=1;wing_gun.hit_age=0.
			else:failed_shots+=1
			ball.queue_free()
			rockets.remove_at(i)
			continue
		ball.position=ray_end
		if wing_round:ball.scale.z=minf(1.,maxf(.016,(age+dt)*18.52))
		if mode==2:ball.rotate_object_local(Vector3.RIGHT,dt*6.18)
		if mode!=1 and active_time>=p[5]:
			var launch=mode==0
			var c=Color("#e2ded4") if launch else Color("#cfabf7")
			c.a=.204 if launch else .31
			var dir=p[1].normalized()
			dust(ball.position-dir*.563,Vector3.UP*.38-dir*1.965,c,.81 if launch else .557,.407 if launch else .321,.393 if launch else .0)
			p[5]=active_time+.014

func crash_fx(point:Vector3,normal:Vector3,velocity:Vector3,obstacle):
	var power=clampf(.95+velocity.length()*.006,1.,1.42)
	if enabled:
		var dir=velocity.normalized() if velocity.length_squared()>.04 else -normal
		impact(point,dir,obstacle,power,2,normal)
	else:
		# Only smoke, light and sound in free roam. Never call the fracture system.
		effects.burst(point,normal,power,2)
		positioned.emit(point,"eruption",-8.8,.824)

func tick(dt):
	green.foley.tick(dt)
	if not enabled:
		if effects.get_child_count() or not clouds.is_empty() or not effects.thermal.is_empty():
			active_time+=dt
			tick_effects(dt)
		return
	active_time+=dt
	process_lands(dt)
	green.tick();marks.tick()
	contact_delay=maxf(0.,contact_delay-dt)
	solid_cooldown=maxf(0.,solid_cooldown-dt)
	pulse_time=maxf(0.,pulse_time-dt)
	trajectories(dt)
	sky.tick(self,dt)
	var falling=atlas.settle(dt)
	if not falling.is_empty():
		var mid=atlas.box_centers[falling[0]]
		if room:room.panels(falling,mid,Vector3.DOWN,1.,-2,Vector3.UP,0.)
		release(falling,mid,Vector3.DOWN,1.,-2)
		if falling.size()>3:positioned.emit(mid,"rubble",-16.,rng.randf_range(.661,1.108))
		counter=atlas.broken+broken_crates+world.fallen_trees.size()
	background_work()
	tick_effects(dt)

func tick_effects(dt):
	effects.tick(dt)
	for i in range(clouds.size()-1,-1,-1):
		var fx=clouds[i]
		var t=(active_time-fx[2])/fx[3]
		if t>=1.:
			fx[0].queue_free();clouds.remove_at(i);continue
		fx[0].position+=(fx[1]*(1.-t)+Vector3.UP*t*.78)*dt
		fx[0].scale=Vector3.ONE*fx[4]*(.247+sqrt(t))
		var v:Vector4=fx[5];v.x=t
		fx[0].set_instance_shader_parameter("flow",v)
	for i in range(fragments.size()-1,-1,-1):
		var e=fragments[i];var remaining=e[2]-active_time
		if remaining<0. or e[0].position.y< -27.:
			e[0].queue_free();fragments.remove_at(i)
		elif remaining<.758:
			e[1].scale=e[3]*maxf(.001,remaining/.758)
			e[0].collision_layer=0;e[0].collision_mask=0;e[0].freeze=true

func sweep_vehicle(car,dt:float,throttle:float):
	if not enabled or car.mode not in [1,2] or stop_repeat>0.:return
	green.sweep(car,dt,throttle)
	if (absf(throttle)<.05 and absf(car.speed)<.188) or contact_delay>0.:return
	# The leading face is swept over the entire next physics step. Small street
	# fittings and parked cars use a separate query layer so a pole cannot pin a wheel.
	var rev=(car.speed if absf(car.speed)>.213 else throttle)<0.
	var dir=Hero.forward(car.heading)*(-1. if rev else 1.)
	var loader=car.mode==2
	var depth=absf(car.speed)*dt+.323
	var far_edge=2.164 if not loader else 2.143 if rev else 3.139
	var high=.94 if not loader else 1.587
	var bottom=.16+(.591*car.lift if loader and not rev else .0)
	sweep_shape.size=Vector3(2.01 if not loader else 2.814 if rev else 3.284,high,depth)
	var origin=car.position+dir*(far_edge+depth*.5-.203)+Vector3.UP*(high*.5+bottom+tan(car.track_pitch)*far_edge*(-1. if rev else 1.))
	var q=vehicle_query
	q.shape=sweep_shape;q.collision_mask=1024
	q.transform=Transform3D(Basis.looking_at(dir),origin)
	var hit=world.get_world_3d().direct_space_state.get_rest_info(q)
	if not hit:return
	var ob=instance_from_id(hit.collider_id)
	if not is_instance_valid(ob) or not ob.has_meta("panel"):return
	var family=ob.get_meta("family","")
	if family in ["plinth","stairs","edge"] and hit.normal.y>.525:return
	if hit.point.y<car.position.y+.131 and hit.normal.y>.52:return
	var n=impact(hit.point,dir,ob,.513 if not loader else .67,-1,hit.normal)
	if n>0:
		contact_delay=.086
		car.speed*=.912 if loader else .798

func on_landing(ob,shard,born):
	if not enabled or not is_instance_valid(shard) or not ob is StaticBody3D:return
	if shard.has_meta("plant"):return
	if active_time-born<.16 or shard.has_meta("landed"):return
	var energy=shard.linear_velocity.length()+shard.angular_velocity.length()*.5
	if energy<1.6:return
	shard.set_meta("landed",true)
	if impacts_pending.size()<6:impacts_pending.append([shard.position,clampf(energy*.112,.316,1.54),shard.has_meta("blade_debris")])

func process_lands(dt):
	crumble_clock-=dt
	stop_repeat=maxf(0.,stop_repeat-dt)
	for pair in impacts_pending:
		var pos=pair[0]
		var strength=pair[1]
		land_events+=1
		dust(pos,Vector3.UP*1.245+scatter(.633),Color(.762,.736,.674,.537),2.057*strength,.667,0.)
		if crumble_clock<0. and controller!=null:
			var loss=minf(21.,controller.position.distance_to(pos)*.353)
			if pair[2]:
				next_grit=not next_grit
				positioned.emit(pos,"grit" if next_grit else "grit_b",-25.8+strength*1.68-loss,1.169-strength*.141)
				crumble_clock=.354
			else:
				positioned.emit(pos,"rubble",-18.1-loss,rng.randf_range(.85,1.25))
				crumble_clock=.187
	impacts_pending.clear()
