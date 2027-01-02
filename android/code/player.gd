extends CharacterBody3D

const Actor = preload("res://code/actor.gd")
const WALKS = ["步行","敞篷跑车","履带推土机","动力滑翔翼","夜鸢　·　飞翼轰炸机"]
const CAR = ["","roadster","loader","glider","nightwing"]
var wing=preload("res://code/nightwing.gd").new()
const MASK=1|2|4
# Ground is followed by the suspension. Only obstacles and intact walls block the chassis.
const CHASSIS=2|4|128
var probe_y:=PackedFloat32Array([0.,0.,0.,0.,0.])
var tire_rest: Array=[]
var tire_contact:=PackedFloat32Array([0.,0.,0.,0.])
var blocked:=0.
var assistance:=0.
var assist_steer:=0.
var air_height:=0.
var ascent:=0.
var floor_lost:=0.
var last_grade:=0.
var previous_safe_yaw:=0.
var wheel_travel:=0.
var current_rise:=0.
var bump_normal:=Vector3.ZERO
var bump_obstacle:=0
var road_recoveries:=0
var escape_cool:=0.
var last_board:=Vector3.ZERO
var world
var avatar
var rig:Node3D
var arms:Node3D
var vehicles: Array = [null]
var tires := []
var rollers := []
var blade
var jets := []
var lamps := []
var beam:SpotLight3D
var contact:Decal
var shapes := []
var mode=0
var speed=0.
var zoom=1.
var lateral=0.
var immersion:=0.
var steer=0.
var plate=0.
var heading=0.
var track_pitch=0.
var track_roll=0.
var idle=0.
var lift=0.
var land=0.
var airborne=0.
var grounded=false
var boosting=false
var boost=100.
var hit_speed=0.
var odometer=0.
var checkpoint=Vector3.ZERO
var steering=0.
var fall=0.
var up_speed=0.
var drift=0.
var brake=0.
var drive_height=0.
var near_ground=true
var visual_step=0.
var test_normal=Vector3.UP
var previous_mode=1
var over_ground=0.0
var step_clock=0.
var headlight=false
var low_height=0.
var current_floor=Vector3.ZERO
var last_collision_time=0.
var hard_land=0.
var last_safe=Vector3.ZERO
var has_checkpoint=false
signal bump(point:Vector3,energy:float,object)
signal trunk_contact(point:Vector3,energy:float,id:int,shake:bool)
signal footstep(energy:float)
signal sweep_body(body,dt:float,throttle:float)

func _init():
	floor_snap_length=.362
	floor_max_angle=deg_to_rad(53.)
	floor_stop_on_slope=true
	floor_constant_speed=true
	floor_block_on_wall=false
	wall_min_slide_angle=.025
	safe_margin=.006
	max_slides=6
	collision_layer=8
	collision_mask=MASK

static func forward(yaw:float):
	return Vector3(sin(yaw),0.,-cos(yaw))

static func right(yaw:float):
	return Vector3(cos(yaw),0.,sin(yaw))

static func yaw_to(d:Vector3):
	return atan2(d.x,-d.z)

func make_shape(shape:Shape3D,center:Vector3):
	var root=CollisionShape3D.new()
	root.shape=shape;root.position=center;root.disabled=true
	add_child(root);shapes.append(root)

func build(w,idx=0):
	world=w
	var shell=CapsuleShape3D.new()
	shell.height=1.494
	shell.radius=.331
	make_shape(shell,Vector3.UP*.747)
	for s in [Vector3(2.016,.849,4.263),Vector3(2.85,1.894,4.698)]:
		var hull=BoxShape3D.new()
		hull.size=s
		make_shape(hull,Vector3(0.,s.y*.5+.317,-.216 if s.x>2. else .014))
	shell=CapsuleShape3D.new();shell.height=1.526;shell.radius=.443
	make_shape(shell,Vector3.UP*.793)
	make_shape(wing.hull(),Vector3.ZERO)
	rig=Node3D.new()
	add_child(rig)
	for i in range(1,CAR.size()):
		var v=load("res://vehicles/"+CAR[i]+".glb").instantiate()
		rig.add_child(v);vehicles.append(v)
		v.visible=false
		for obj in v.find_children("*","Node3D",true,false):
			if obj.name.begins_with("Wheel_"):
				tires.append(obj);tire_rest.append(obj.position)
			if obj.name.begins_with("Roller_"):rollers.append(obj)
			if obj.name=="Blade":blade=obj
	wing.build(vehicles[4])
	avatar=Actor.new()
	rig.add_child(avatar)
	avatar.select(idx,true)
	avatar.rotation.y=PI
	beam=SpotLight3D.new()
	beam.light_color=Color("#e5f3ff");beam.light_energy=12.
	beam.spot_range=37.;beam.spot_angle=31.;beam.spot_angle_attenuation=.54
	beam.spot_attenuation=1.17;beam.shadow_enabled=false
	rig.add_child(beam)
	beam.rotation.x=-.136
	for s in [-1.,1.]:
		var fx=MeshInstance3D.new()
		var c=CylinderMesh.new()
		c.bottom_radius=.015;c.top_radius=.092;c.height=.68;c.radial_segments=12
		var m=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color=Color(.39,.952,1.,.44);m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled=true;m.emission=Color(.143,.754,1.);m.emission_energy_multiplier=1.97
		c.material=m
		fx.mesh=c;fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vehicles[3].add_child(fx)
		fx.position=Vector3(.337*s,-.083,.51);fx.rotation.x=-.25
		jets.append(fx)
	contact=Decal.new()
	var shadow=GradientTexture2D.new()
	shadow.width=128
	shadow.height=128
	shadow.fill=GradientTexture2D.FILL_RADIAL
	shadow.fill_from=Vector2(.5,.5)
	shadow.fill_to=Vector2(.994,.5)
	shadow.gradient=Gradient.new()
	shadow.gradient.offsets=PackedFloat32Array([0.,.27,.67,1.])
	shadow.gradient.colors=PackedColorArray([Color(0,0,0,.67),Color(.02,.026,.037,.587),Color(.024,.036,.047,.184),Color(0.,0.,0.,0.)])
	contact.texture_albedo=shadow
	contact.normal_fade=.61
	contact.upper_fade=.61
	contact.lower_fade=.61
	add_child(contact)
	print("VEHICLES wheels ",tires.size()," rollers ",rollers.size()," blade ",blade!=null)
	change(0,true)

func change(to:int,force:=false):
	if to==mode and not force:return true
	if to<0 or to>=CAR.size():return false
	if to==4 and not force:
		var free=wing.arrive(self,mode==3 and air_height>9.)
		if free==null:return false
		position=free
	if not force and to in [1,2]:
		var old_heading=heading
		# A walker at either mouth faces the trees; let a nearly parallel
		# vehicle face along the chosen lane. Explicit steering is untouched.
		if mode==0:
			var lane=divided_street(Vector2(position.x,position.z),6.1)
			if not lane.is_empty() and absf(lane.side)>1.72 and absf(lane.side)<2.81:
				var advance=Vector2(sin(heading),-cos(heading))
				var aim:Vector2=lane.along
				if advance.dot(aim)<0.:aim=-aim
				if advance.dot(aim)>.981:heading=atan2(aim.x,-aim.y)
		var found=car_clearance(to)
		if found==null:
			heading=old_heading
			return false
		global_position=found
	if to==3 and not force:
		var hit=world.cast(position+Vector3.UP*1.4,position+Vector3.UP*4.1,MASK)
		if hit:return false
		position.y+=.58
	if mode in [1,2,4]:previous_mode=mode
	visible=true
	mode=to
	collision_mask=CHASSIS if mode in [1,2] else wing.FLIGHT_MASK if mode==4 else MASK
	for j in [1,2]:
		shapes[j].rotation=Vector3.ZERO
		shapes[j].position=Vector3(0.,shapes[j].shape.size.y*.5+.317,-.216 if j==2 else .014)
	for i in shapes.size():shapes[i].disabled=i!=mode
	for i in range(1,CAR.size()):vehicles[i].visible=i==mode
	avatar.scale=Vector3.ONE*[1.,.601,.704,1.,.556][mode]
	avatar.position=[Vector3.ZERO,Vector3(0.,.792,.045),Vector3(0.,1.411,.824),Vector3(0.,.06,0.),Vector3(.0,1.796,-1.044)][mode]
	avatar.rotation.y=PI
	beam.position=[Vector3(0.,1.16,-.42),Vector3(0.,.698,-2.062),Vector3(0.,1.95,-1.69),Vector3(0.,.82,-.521),Vector3(0.,.89,-4.61)][mode]
	beam.rotation.x=-.427 if mode==4 else -.136
	beam.spot_range=89. if mode==4 else 37.
	contact.size=[Vector3(1.836,.478,1.467),Vector3(3.,.579,6.3),Vector3(3.94,.674,6.177),Vector3(2.3,.571,2.4),Vector3(13.7,.61,7.8)][mode]
	contact.visible=mode<3
	contact.position.y=-.037
	beam.light_energy=[2.1,13.2,17.,4.15,32.7][mode]
	floor_snap_length=.362 if mode==0 else 0.
	motion_mode=CharacterBody3D.MOTION_MODE_GROUNDED if mode==0 else CharacterBody3D.MOTION_MODE_FLOATING
	clear_motion()
	rotation=Vector3(0.,-heading,0.)
	if mode==4:wing.launch(self)
	return true

func clear_motion():
	wing.reset()
	velocity=Vector3.ZERO;speed=0.;lateral=0.;land=0.;steer=0.;steering=0.
	boosting=false;idle=0.;up_speed=0.;airborne=0.;lift=0.
	grounded=false;fall=0.;visual_step=0.;hit_speed=0.
	track_roll=0.;track_pitch=0.;drift=0.;brake=0.;rig.rotation=Vector3.ZERO
	plate=0.
	blocked=0.;assistance=0.;escape_cool=0.;wheel_travel=0.;air_height=0.;ascent=0.
	current_rise=0.;floor_lost=0.;bump_obstacle=0;last_grade=0.
	rig.position=Vector3.ZERO
	for j in tires.size():tires[j].position=tire_rest[j]

func car_clearance(to):
	var shape=shapes[to]
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=shape.shape;q.collision_mask=CHASSIS
	q.exclude=[get_rid()]
	var fwd=forward(heading)
	for dist in [0.,-1.35,1.35,-2.83,2.83]:
		var pos=position+fwd*dist
		var h=world.cast(pos+Vector3.UP*.627,pos+Vector3.DOWN*2.4,1)
		if not h or absf(h.normal.y)<.82:continue
		pos.y=h.position.y+.035
		q.transform=Transform3D(Basis(Vector3.UP,-heading),pos)*Transform3D(Basis.IDENTITY,Vector3(0.,shape.shape.size.y*.5+.317,-.216 if to==2 else .014))
		if get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			return pos
	return null

func set_spawn(p:Vector3,yaw:float,version=0):
	world.space.follow(p)
	heading=yaw
	global_position=p
	rotation.y=-yaw
	change(version,true)
	checkpoint=p;boost=100.;over_ground=0.;immersion=0.
	last_safe=p;previous_safe_yaw=yaw;has_checkpoint=true
	near_ground=true
	last_collision_time=0.

func step_up(dir:Vector3,dt:float):
	if dir.length_squared()<.01 or not (is_on_floor() or grounded) or velocity.y>1.:return
	var d=dir.normalized()
	var delta=clampf(dir.length()*dt,.022,.158)
	var test=KinematicCollision3D.new()
	if not test_move(global_transform,d*delta,test,.004):return
	if test.get_normal().y>.8:return
	# Lift only if the capsule fits above the riser and lands on the next tread.
	var from=position+d*(.342+delta)+Vector3.UP*.338
	var top=world.cast(from,from+Vector3.DOWN*.435,1|4)
	if not top or absf(top.normal.y)<.76:return
	var dh=top.position.y-position.y
	if dh<.019 or dh>.308:return
	var raised=global_transform
	raised.origin.y+=dh+.022
	if not test_move(raised,d*delta,null,.003) and not test_move(global_transform,Vector3.UP*(dh+.02),null,.002):
		global_position.y+=dh+.017
		visual_step-=dh
		velocity.y=0.

func walk(dt,x,z,view,jump,fast):
	var move:Vector3=forward(view)*z+right(view)*x
	if move.length()>1.:move=move.normalized()
	var limit=(7.49 if fast else 3.98)*(1.-.551*immersion)
	var horizontal=Vector3(velocity.x,0,velocity.z)
	var grounded_recent=grounded or is_on_floor()
	if grounded_recent:
		airborne=0.
	else:airborne+=dt
	var approach=29. if grounded_recent else 13.31
	if move.length_squared()<.05:approach=36. if grounded_recent else 5.94
	horizontal=horizontal.move_toward(move*limit,dt*approach)
	if move.length_squared()>.002:
		var wish=yaw_to(move)
		var turn=angle_difference(heading,wish)
		steering=clampf(turn,-1.,1.)
		heading=lerp_angle(heading,wish,1.-exp(-dt*15.))
	else:steering=0.
	rotation.y=-heading
	velocity=Vector3(horizontal.x,velocity.y,horizontal.z)
	if jump and airborne<.107 and velocity.y<=.001:
		velocity.y=6.677
		grounded=false;airborne=.171
		footstep.emit(.75)
	else:
		velocity.y=maxf(-32.,velocity.y-dt*18.2) if not grounded_recent else minf(0.,velocity.y)
		step_up(horizontal,dt)
	var falling=velocity.y
	var before=position
	move_and_slide()
	for n in get_slide_collision_count():
		var c=get_slide_collision(n)
		if absf(c.get_normal().y)<.624:tree_contact(c,horizontal,false)
	grounded=is_on_floor()
	if grounded and falling<-3.8:
		land=clampf(-falling*.098,.4,1.5)
		footstep.emit(land)
	if grounded and before.y-position.y>.044:visual_step+=minf(.28,before.y-position.y)
	speed=Vector2(position.x-before.x,position.z-before.z).length()/maxf(.001,dt)
	if grounded and speed>.655 and move.length()>.12:
		step_clock+=speed*dt
		if step_clock>=.476+.112*speed:
			step_clock=0.;footstep.emit(.306+.043*speed)
	over_ground=0. if grounded else over_ground+dt

func ground_heights(length:float,width:float):
	var fwd=forward(heading);var rgt=right(heading)
	var hit_count=0
	# Probe the actual front and rear wheel tracks and the centre. The ray origins follow
	# the previous chassis plane instead of hitting the underside of a hill.
	var offsets=[Vector2(1.,1.),Vector2(-1.,1.),Vector2(-1.,-1.),Vector2(1.,-1.),Vector2.ZERO]
	for j in offsets.size():
		var side=offsets[j].x*width*cos(track_roll)
		var along=offsets[j].y*length*cos(track_pitch)
		var at=position+fwd*along+rgt*side
		var wish=position.y+tan(track_pitch)*along+tan(track_roll)*side
		at.y=maxf(position.y+.64,wish+(.89 if grounded else 1.255))
		var end=at;end.y=position.y-5.36
		var hit=world.cast(at,end,1)
		if hit and (absf(hit.normal.y)<.54 or (hit.position.y>wish+.596 and (int(hit.collider.collision_layer)&32)==0)):
			var lower=at
			lower.y=minf(wish+.465,at.y)
			hit=world.cast(lower,end,1)
		if hit and absf(hit.normal.y)>.39:
			probe_y[j]=hit.position.y
			hit_count+=1
		else:probe_y[j]=-999.
	if hit_count<3:return null
	var missing=probe_y[4]
	if missing< -500.:
		missing=0.
		for h in probe_y:
			if h> -500.:missing+=h
		missing/=float(hit_count)
	for j in 5:
		if probe_y[j]< -500.:probe_y[j]=missing
	var ys=probe_y
	var middle=(ys[0]+ys[1]+ys[2]+ys[3])*.25
	var lx=atan2((ys[0]+ys[1]-ys[2]-ys[3])*.5,length*2.*cos(track_pitch))
	var lz=atan2((ys[0]+ys[3]-ys[1]-ys[2])*.5,width*2.*cos(track_roll))
	var center=maxf(middle,ys[4]-.113)
	return Vector3(clampf(lx,-.594,.594),center,clampf(lz,-.565,.565))

func tilt_shape():
	var b=Basis.from_euler(Vector3(track_pitch,0.,track_roll))
	shapes[mode].transform=Transform3D(b,b*Vector3(0.,shapes[mode].shape.size.y*.5+.317,-.216 if mode==2 else .014))

func suspension(dt,car):
	var ground=ground_heights(1.333 if car else 1.57,.956 if car else 1.13)
	var target=ground.y+.009 if ground!=null else position.y-5.4
	var dy=target-position.y
	var droop=.165+absf(speed)*dt*.344
	var catch_floor=ground!=null and dy<=maxf(.62,absf(speed)*dt*.718)
	var has_contact=catch_floor and dy>=-droop and (grounded or up_speed<=0.)
	if has_contact:
		var direct=not grounded
		var hardness=clampf(-up_speed*.061,0.,1.)
		if not grounded and up_speed< -2.7:
			hard_land=hardness
			visual_step-=.067*hardness
		up_speed=0.;grounded=true;over_ground=0.;floor_lost=0.
		visual_step-=clampf(dy-last_grade,-.084,.084)*.497
		last_grade=dy
		position.y=target
		var ease=1. if direct else 1.-exp(-dt*(21.+absf(speed)*.94))
		track_pitch=lerpf(track_pitch,ground.x,ease)
		track_roll=lerpf(track_roll,ground.z,ease)
		tilt_shape()
	else:
		# Airborne chassis keep their vertical momentum and can land on a lower surface.
		if grounded:up_speed=clampf(last_grade/maxf(dt,.001),-4.,4.1)
		grounded=false;over_ground+=dt
		up_speed=maxf(-36.,up_speed-dt*9.81)
		if catch_floor and position.y+up_speed*dt<target:
			position.y=target
		else:
			position.y+=up_speed*dt
		if ground==null or dy>.73:floor_lost+=dt
		else:floor_lost=0.
		track_pitch=move_toward(track_pitch,-.14,.359*dt)
		track_roll=move_toward(track_roll,0.,.69*dt)
		if floor_lost>1.22 and position.y< -11.8:recover_road()
	hard_land=move_toward(hard_land,0.,dt*3.1)

func drive(dt,x,z,fast,handbrake,raise_blade):
	var car=mode==1
	var max_speed=(39.5 if boosting else 26.4) if car else (13.39 if boosting else 8.4)
	escape_cool=maxf(0.,escape_cool-dt)
	if assistance>0.:
		assistance=maxf(0.,assistance-dt)
		if z<.1 or handbrake:assistance=0.
		else:
			z=-.416
			x=assist_steer
	var prev_speed=speed
	brake=1. if handbrake or speed*z<-.07 else 0.
	var rolling=absf(speed)
	if handbrake:
		speed=move_toward(speed,0.,dt*(17.8 if car else 10.))
	elif absf(z)>.1:
		var target=max_speed*z if z>=0. else (9.6 if car else 5.7)*z
		var acc=25. if brake>.5 else (15.4 if boosting else 10.841) if car else 6.15
		var throttle=1.-.46*clampf(rolling/max_speed,0.,1.)
		speed=move_toward(speed,target,dt*acc*throttle)
		if grounded and brake<.5:speed-=sin(track_pitch)*dt*5.67
	else:speed=move_toward(speed,0.,dt*(3.25+rolling*.092 if car else 4.28))
	if immersion>.0:speed*=exp(-dt*immersion*(1.317 if car else .619))
	steer=move_toward(steer,x,dt*(3.79 if absf(x)>.03 else 5.456))
	var yaw_change=steer*signf(speed)*minf(rolling*.246,1.927)/(1.+rolling*.027) if car else steer*1.475
	if car and handbrake:yaw_change*=1.518
	if not grounded and over_ground>.19:yaw_change*=.123
	var prev_basis=global_basis
	heading+=dt*yaw_change
	rotation.y=-heading
	if absf(yaw_change)>.01 and test_move(global_transform,Vector3.ZERO,null,.002,true):
		heading-=dt*yaw_change
		global_basis=prev_basis
	steering=yaw_change*.55
	var fwd=forward(heading)
	var rgt=right(heading)
	lateral=lerpf(lateral,clampf(-yaw_change*rolling*.154,-7.6,7.6),minf(1.,dt*(3.4 if handbrake else 6.2))) if car else 0.
	drift=absf(lateral)
	velocity=speed*fwd+rgt*lateral
	if grounded:velocity.y=clampf(tan(track_pitch)*speed+tan(track_roll)*lateral,-10.,10.)
	# Predict contact after braking and steering, before the engine stops the chassis.
	sweep_body.emit(self,dt,z)
	velocity.x=fwd.x*speed+rgt.x*lateral
	velocity.z=fwd.z*speed+rgt.z*lateral
	var old=position
	hit_speed=absf(speed)
	bump_obstacle=0
	move_and_slide()
	collision_events(hit_speed,speed*fwd+rgt*lateral)
	var actual=(position-old).dot(fwd)/maxf(dt,.001)
	if absf(actual)<.72*absf(speed):
		speed=lerpf(speed,actual,.89)
	if z>.15 and not handbrake and absf(actual)<.445 and bump_obstacle!=0:
		blocked+=dt
		if blocked>.48 and escape_cool<=0. and (car or (bump_obstacle&2)!=0):
			assistance=.452
			escape_cool=1.74
			var across=bump_normal.dot(rgt)
			assist_steer=signf(across) if absf(across)>.12 else -1.
			speed=-1.85
			blocked=0.
	else:blocked=0.
	suspension(dt,car)
	var accel=clampf((speed-prev_speed)/maxf(dt,.001),-15.,13.)
	var squat=clampf(accel*.00146,-.018,.017) if car else .0
	rig.rotation.x=track_pitch+squat-.024*hard_land
	rig.rotation.z=track_roll+clampf(yaw_change*rolling*.0027,-.06,.06)
	plate=wrapf(plate-speed*dt/(.367 if car else .454),-PI,PI)
	for wheel in (tires if car else rollers):wheel.rotation=Vector3(plate,-steer*.467 if wheel.name.ends_with("F") else 0.,0.)
	if not car and blade!=null:
		if raise_blade:lift=1.-lift
		blade.rotation.x=move_toward(blade.rotation.x,.282*lift,dt*.52)
		var dx=sin(blade.rotation.x)
		blade.position.z=-.412+dx*.082
	step_clock=0.

func apply_wheels():
	if mode!=1:return
	var n=0
	wheel_travel=0.
	for j in tires.size():
		var wheel=tires[j]
		var p:Vector3=tire_rest[j]
		if grounded:
			var k=(0 if p.x>0 else 1) if p.z<0. else (3 if p.x>0 else 2)
			var tire_axis=rig.global_transform*p
			var goal=probe_y[k]+.365
			var travel=clampf((goal-tire_axis.y)/maxf(.72,rig.global_basis.y.y),-.181,.168)
			p.y+=travel
			wheel_travel=maxf(absf(travel),wheel_travel)
			tire_contact[k]=(rig.global_transform*p).y-goal
		wheel.position=p

func intersects_building():
	if mode<0 or mode>=shapes.size():return false
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=shapes[mode].shape
	q.collision_mask=256|2|4
	q.transform=shapes[mode].global_transform
	q.margin=.0
	return not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func divided_street(point:Vector2,overrun:float)->Dictionary:
	for row in world.world_info.get("medians",[]):
		var a=Vector2(row.start[0],row.start[1])
		var b=Vector2(row.end[0],row.end[1])
		var axis=(b-a).normalized()
		var station=(point-a).dot(axis)
		if station< -overrun or station>a.distance_to(b)+overrun:continue
		var normal=Vector2(-axis.y,axis.x)
		var side=(point-a).dot(normal)
		if absf(side)>3.97:continue
		return {"middle":point-normal*side,"along":axis,"side":side,"offset":row.offset,"normal":normal}
	return {}
func return_spots(candidates:Array,flat:Vector2,point:Vector2,yaw:float,penalty:float):
	var lane=divided_street(point,4.23)
	if lane.is_empty():
		candidates.append([point.distance_to(flat)+penalty,point,yaw])
		return
	var axis:Vector2=lane.along
	if axis.dot(Vector2(sin(heading),-cos(heading)))<0.:axis=-axis
	for sign_dir in [1.,-1.]:
		var q:Vector2=lane.middle+lane.normal*(lane.offset*sign_dir)
		candidates.append([q.distance_to(flat)+penalty,q,atan2(axis.x,-axis.y)])

func recover_road():
	# Choose a real nearby road sample, then test the entire footprint including room to reverse.
	var flat=Vector2(position.x,position.z)
	var candidates=[]
	var ahead=Vector2(sin(heading),-cos(heading))
	for road in world.world_info.roads.values():
		if road.width<3.17 or road.get("kind","drive")=="walk":continue
		for j in range(1,road.pts.size()):
			var a=Vector2(road.pts[j-1][0],road.pts[j-1][1])
			var b=Vector2(road.pts[j][0],road.pts[j][1])
			if a.distance_to(b)<.96:continue
			var dir=(b-a).normalized()
			if dir.dot(ahead)<0.:dir=-dir
			var point=Geometry2D.get_closest_point_to_segment(flat,a,b)
			var diff=point.distance_to(flat)
			var yaw=atan2(dir.x,-dir.y)
			return_spots(candidates,flat,point,yaw,0.)
			if diff<100.:
				for step in [-6.,6.,-13.,13.,-24.,24.]:
					var pos=Geometry2D.get_closest_point_to_segment(point+dir*step,a,b)
					if pos.distance_to(point)<2.2:continue
					return_spots(candidates,flat,pos,yaw,.45)
	# Off-grid practice flights return to a campus road. In the mapped district, G
	# keeps the closest driveable carriageway and prefers the current deck height.
	if world.city and absf(position.x)<=2340. and absf(position.z)<=2040. and not world.city.inside(position):
		var ext=world.city.nearest(position,ahead,2,true)
		if ext.is_empty():ext=world.city.nearest(position,ahead,9,true)
		candidates.append_array(ext)
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	var q=PhysicsShapeQueryParameters3D.new()
	var car=mode in [1,2]
	var box=BoxShape3D.new()
	box.size=Vector3(3.56,2.34,6.87) if mode==2 else Vector3(2.39,1.31,6.124) if mode==1 else Vector3(1.173,1.61,1.28)
	q.shape=box;q.collision_mask=CHASSIS
	var lane_box=BoxShape3D.new()
	if car:
		# Retain the reverse clearance. On a divided carriageway the original
		# generic search hull is wider than a lane and can touch an uphill kerb.
		lane_box.size=Vector3(shapes[mode].shape.size.x+.103,box.size.y,box.size.z)
	for op in candidates:
		var above=Vector3(op[1].x,op[3]+1.1 if op.size()>3 else 55.,op[1].y)
		var road=world.cast(above,above+Vector3.DOWN*83.,64)
		if not road or absf(road.normal.y)<.878:continue
		if op.size()>3 and absf(road.position.y-op[3])>1.3:continue
		var pt=road.position
		var on_lane=car and not divided_street(op[1],4.23).is_empty()
		q.shape=lane_box if on_lane else box
		var base=.311 if on_lane else .217
		q.transform=Transform3D(Basis(Vector3.UP,-op[2]),pt+Vector3.UP*(base+.5*box.size.y))
		if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():continue
		heading=op[2];rotation.y=-heading
		position=pt+Vector3.UP*(.048 if mode!=3 else 1.838)
		clear_motion()
		if car:suspension(.016,mode==1)
		road_recoveries+=1
		checkpoint=position
		last_safe=position;previous_safe_yaw=heading
		return true
	return false

func tree_contact(hit:KinematicCollision3D,incoming:Vector3,shake:bool):
	var ob=hit.get_collider()
	if not ob is CollisionObject3D or (ob.collision_layer&2)==0:return false
	var shape=hit.get_collider_shape()
	if not shape or not shape.has_meta("grove"):return false
	var normal_speed=maxf(.0,-incoming.dot(hit.get_normal()))
	trunk_contact.emit(hit.get_position(),normal_speed,shape.get_meta("grove"),shake)
	return true

func collision_events(impact,incoming:Vector3):
	for n in get_slide_collision_count():
		var c=get_slide_collision(n)
		var ob=c.get_collider()
		if not is_instance_valid(ob) or absf(c.get_normal().y)>.624:continue
		bump_normal=c.get_normal()
		if ob is CollisionObject3D:bump_obstacle=ob.collision_layer
		var strong=impact>2.6 and last_collision_time<.01
		var trunk=tree_contact(c,incoming,strong)
		if strong:
			last_collision_time=.197
			if not trunk:bump.emit(c.get_position(),impact,ob)
			break

func fly(dt,x,z,view,rise):
	var dir=forward(view)*z+right(view)*x
	var v=dir.limit_length(1.)*(39. if boosting else 17.5)
	var s=Vector3(velocity.x,0.,velocity.z).move_toward(v,dt*(42. if dir.length()>.03 else 51.))
	current_rise=clampf(rise,-1.,1.)
	var target=current_rise*(19.57 if boosting else 10.86)
	var vert=move_toward(velocity.y,target,dt*(48. if current_rise!=0 else 64.))
	if position.y>=146. and vert>0.:vert=0.
	var under=world.cast(position+Vector3.UP*.071,position+Vector3.DOWN*360.,1)
	if under:
		air_height=maxf(0.,position.y-under.position.y)
		if vert<0.:
			# A flare before contact allows the same key to settle the glider on the ground.
			vert=maxf(vert,-maxf(.0,air_height-.064)/maxf(.001,dt))
			if air_height<1.51:vert=maxf(vert,-.915-5.64*air_height)
	else:air_height=maxf(0.,position.y+11.)
	velocity=s+Vector3.UP*vert
	var wish=yaw_to(dir) if dir.length()>.1 else view
	var diff=angle_difference(heading,wish)
	steering=clampf(diff*.784,-1.,1.)
	heading=lerp_angle(heading,wish,1.-exp(-6.41*dt))
	rotation.y=-heading;rig.rotation.z=lerpf(rig.rotation.z,-steering*.372,dt*6.)
	rig.rotation.x=lerpf(rig.rotation.x,velocity.y*.013,dt*6.)
	var prev=position
	var entering=velocity
	move_and_slide()
	if position.y>146.2:position.y=146.2
	speed=position.distance_to(prev)/maxf(.001,dt)
	ascent=(position.y-prev.y)/maxf(.001,dt)
	air_height=maxf(0.,air_height+position.y-prev.y)
	collision_events(speed,entering)
	for j in jets:
		var h=.617+.108*sin(idle*51.)+(.367 if ascent>1. else -.337 if ascent< -1. else .061)+speed*.013
		j.scale.y=h
		j.position.y=.226-.32*h
	grounded=air_height<.127;over_ground=0.

func tick(dt:float,d:Dictionary):
	world.space.follow(position)
	idle+=dt
	last_collision_time=maxf(0.,last_collision_time-dt)
	land=maxf(land-3.68*dt,0.)
	var before=position
	boosting=d.fast and boost>1. and mode in [1,2,3] and absf(d.z)+absf(d.x)+absf(d.rise)>.2
	if boosting:boost=maxf(0.,boost-14.*dt)
	elif not d.fast or mode==0:boost=minf(100.,boost+9.2*dt)
	if mode==0:walk(dt,d.x,d.z,d.view,d.jump,d.fast)
	elif mode==3:fly(dt,d.x,d.z,d.view,d.rise)
	elif mode==4:wing.step(self,dt,d)
	else:drive(dt,d.x,d.z,d.fast,d.brake,d.jump)
	odometer+=position.distance_to(before)
	visual_step=lerpf(clampf(visual_step,-.266,.266),0.,1.-exp(-dt*14.6))
	rig.position.y=visual_step
	apply_wheels()
	beam.visible=(world.time_id==3 or headlight)
	avatar.material.set_shader_parameter("seated",float(mode==4))
	avatar.update_pose(dt,absf(speed),velocity.y,steering,1 if mode in [1,2,4] else 2 if mode==3 else 0,land)
	if mode==0:
		if grounded:
			contact.position.y=-.016
			contact.visible=true
		else:
			var feet=world.cast(position+Vector3.UP*.156,position+Vector3.DOWN*1.615,1)
			contact.visible=not feet.is_empty()
			if feet:contact.position.y=feet.position.y-position.y
	elif mode==1 or mode==2:
		contact.rotation.x=track_pitch
		contact.rotation.z=track_roll
		contact.visible=grounded
	if mode==4:return
	if grounded and idle>1.1 and position.y> -40. and absf(position.x)<2305. and absf(position.z)<2005.:
		last_safe=position;previous_safe_yaw=heading
	if position.y< -49. or absf(position.x)>2360. or absf(position.z)>2060.:
		position=last_safe if mode!=3 else checkpoint
		clear_motion()
