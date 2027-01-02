extends "res://code/fixed_wing.gd"
# Nightwing 08. The player is the single authoritative collision body.
const JET=preload("res://materials/ion.gdshader")
const FLIGHT_MASK=1|2|4|1024|16384
var flaps=[]
var bays=[]
var gear_nodes=[]
var jets=[]
var ribbons=[]
var streak_nodes=[]
var ghost:StandardMaterial3D
var canopy
var bay=0.
var glow=0.
var time_left=0.
var last_safe=Vector3.ZERO
var field=PhysicsShapeQueryParameters3D.new()
var extents=Vector3(15.9,2.93,8.89)
var boost_fx=0.
var engine_seen=0.
var flare_clock=0.
var closest_surface=Vector3.ZERO
var in_boost=false
var hint_timer=0.
# Impact is separate from a failed approach, runway excursion or leaving the map.
const IMPACT_TIME=2.16
var air_restart=false
var crash_at=Vector3.ZERO
var crash_normal=Vector3.UP
var crash_left=0.
signal collision_burst(point:Vector3,normal:Vector3,velocity:Vector3,collider)
signal reentered
var crash_reason=""
var recoveries=0
var touchdowns=0
var crash_entry=0
var took_off=false
var first_warning=false
signal cue(name:String,volume:float,pitch:float)

func hull():
	var craft=ConvexPolygonShape3D.new()
	var points=PackedVector3Array([Vector3(0.,1.,-4.919),Vector3(0.,.14,.3),Vector3(0.,2.695,-.89)])
	for side in [-1.,1.]:
		points.append_array([Vector3(.685*side,.784,-4.),Vector3(.69*side,.14,1.21),
			Vector3(1.96*side,.47,3.52),Vector3(3.39*side,2.753,3.598),
			Vector3(3.42*side,.721,-1.379),Vector3(7.942*side,1.35,2.673),
			Vector3(7.945*side,1.461,3.312),Vector3(1.04*side,.94,3.873)])
	craft.points=points
	return craft

func nacelle():
	var body=ArrayMesh.new()
	var vertices=PackedVector3Array()
	var tex=PackedVector2Array()
	var idx=PackedInt32Array()
	var m=ShaderMaterial.new();m.shader=JET
	for j in 21:
		var t=j/20.
		var w=(1.-pow(t,1.253))*(.944+.113*cos(t*16.42))+.018
		for i in 25:
			var a=i/24.*TAU
			vertices.append(Vector3(.421*cos(a)*w,.181*sin(a)*w,t*1.445))
			tex.append(Vector2(i/24.,t))
			if j<20 and i<24:
				var k=j*25+i
				idx.append_array([k,k+1,k+25,k+1,k+26,k+25])
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=tex;arrays[Mesh.ARRAY_INDEX]=idx
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);body.surface_set_material(0,m)
	return body

func build(model:Node3D):
	for obj in model.find_children("*","Node3D",true,false):
		if obj.name.begins_with("Flap"):flaps.append([obj,-1. if obj.name.begins_with("FlapL") else 1.])
		if obj.name.begins_with("Bay"):bays.append([obj,-1. if obj.name.begins_with("BayL") else 1.])
		if obj.name.begins_with("Gear"):
			gear_nodes.append([obj,0. if obj.name.begins_with("GearN") else 1. if obj.name.begins_with("GearL") else -1.])
		if obj.name.begins_with("TintedDome"):
			canopy=obj
			canopy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost=StandardMaterial3D.new()
	ghost.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	ghost.vertex_color_use_as_albedo=true
	ghost.cull_mode=BaseMaterial3D.CULL_DISABLED
	var exhaust=nacelle()
	for side in [-1.,1.]:
		var out=MeshInstance3D.new()
		model.add_child(out);jets.append(out)
		out.mesh=exhaust
		out.position=Vector3(side*1.95,.996,3.535)
		out.extra_cull_margin=6.
		out.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var strip=MeshInstance3D.new()
		model.add_child(strip)
		strip.mesh=ImmediateMesh.new()
		strip.top_level=true;strip.global_transform=Transform3D.IDENTITY
		strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streak_nodes.append(strip)
		ribbons.append([])
	field.shape=BoxShape3D.new()
	field.shape.size=extents+Vector3(.45,1.1,.45)
	field.collision_mask=FLIGHT_MASK
	print("NIGHTWING ",flaps.size()," flaps, ",bays.size()," bay doors, ",jets.size()," engines, canopy ",is_instance_valid(canopy))

func reset():
	air_restart=false
	clear_controls()
	time_left=0.;bay=0.;glow=0.;boost_fx=0.;engine_seen=0.;in_boost=false
	hint_timer=0.;flare_clock=0.;crash_left=0.;crash_reason="";took_off=false;first_warning=false
	for row in bays:row[0].rotation.z=0.
	for row in flaps:row[0].rotation.x=0.
	for row in gear_nodes:row[0].visible=false
	for strip in streak_nodes:strip.mesh.clear_surfaces()
	for history in ribbons:history.clear()

func bay_pulse(amount=.456):
	time_left=maxf(amount,time_left)
	glow=1.

func reset_bay():
	time_left=0.;bay=0.;glow=0.
	for row in bays:row[0].rotation.z=0.

func deck(body,p:Vector3):
	var hit=body.world.cast(p+Vector3.UP*.024,p+Vector3.DOWN*2160.,1|4|4096|16384)
	return hit.position if hit else Vector3(p.x,-10.81,p.z)

func free_box(body,p:Vector3,yaw:float):
	field.transform=Transform3D(Basis(Vector3.UP,-yaw),p+Vector3.UP*1.38)
	return body.get_world_3d().direct_space_state.intersect_shape(field,1).is_empty()

func arrive(body,keep=false):
	var p=body.position
	var high=p;high.y=1220.
	var h=deck(body,high).y
	p.y=clampf(maxf(h+(41. if keep else 102.),p.y),78.,MAX_LEVEL-112.)
	for i in 20:
		if free_box(body,p,body.heading):
			last_safe=p
			return p
		p.y+=5.2
		if p.y>MAX_LEVEL:break
	return null

func launch(body,entry=0):
	reset()
	body.visible=true
	setup(body,entry)
	closest_surface=deck(body,body.position)
	body.air_height=maxf(.0,body.position.y-closest_surface.y-wheels_height()*gear)
	body.rig.rotation=Vector3.ZERO;body.rig.position=Vector3.ZERO
	body.visual_step=0.
	update_model(body,.0)
	last_safe=body.position

func trails(body,dt):
	var power=clampf((body.speed-29.)/37.,.0,1.)*(.326+minf(.719,absf(bank)*.45+absf(load_g-1.)*.24+spool*.49)) if not body.grounded else 0.
	flare_clock+=dt
	var add=flare_clock>.021
	if add:flare_clock=0.
	for side in 2:
		var path=ribbons[side]
		var mesh=streak_nodes[side].mesh
		if path.is_empty() and power<.03:continue
		mesh.clear_surfaces()
		while not path.is_empty() and body.idle-path[0][1]>.527:path.pop_front()
		var p=body.rig.to_global(Vector3((-1. if side==0 else 1.)*7.876,1.468,3.301))
		if not path.is_empty() and path[-1][0].distance_to(p)>6.7:path.clear()
		if add and power>.03:path.append([p,body.idle,power])
		if path.size()<2:continue
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,ghost)
		for k in path.size():
			var el=path[k];var t=clampf((body.idle-el[1])/.527,.0,1.)
			var point=el[0]+Vector3.UP*.426*t
			var wide=(.032+.328*t)*body.rig.global_basis.x
			wide.y+=.021+.11*t
			var alpha=pow(1.-t,1.938)*el[2]*.319
			mesh.surface_set_color(Color(.638,.927,1.,alpha))
			mesh.surface_add_vertex(point-wide)
			mesh.surface_set_color(Color(.266,.89,1.,alpha))
			mesh.surface_add_vertex(point+wide)
		mesh.surface_end()

func update_model(body,dt):
	time_left=maxf(0.,time_left-dt)
	bay=move_toward(bay,1. if time_left>.0 else .0,dt*6.8)
	glow=move_toward(glow,0.,dt*2.7)
	for row in flaps:
		row[0].rotation.x=clampf(.119*flap_value+.247*body.brake-.245*stick-body.steering*row[1]*.326,-.48,.48)
	for row in bays:row[0].rotation.z=row[1]*smoothstep(.0,1.,bay)*1.221
	for row in gear_nodes:
		row[0].visible=gear>.026
		var fold=1.-smoothstep(.0,1.,gear)
		row[0].scale=Vector3(1.,1.-.723*fold,1.)
		row[0].rotation=Vector3(1.48*fold,0.,0.) if row[1]==.0 else Vector3(.0,.0,1.46*fold*row[1])
	var high_power=spool>.91
	boost_fx=move_toward(boost_fx,1. if high_power else 0.,dt*2.09)
	for jet in jets:
		jet.set_instance_shader_parameter("drive",.057+spool*.94)
		jet.set_instance_shader_parameter("pulse",boost_fx+.096*glow)
		jet.set_instance_shader_parameter("clock_time",body.idle)
	if high_power and not in_boost and body.idle>engine_seen:
		cue.emit("aether_boost",-22.,.967)
		engine_seen=body.idle+3.57
	in_boost=high_power
	body.rig.rotation=Vector3(.006*cos(body.idle*34.)*buffet,0.,.013*sin(body.idle*28.)*buffet)
	trails(body,dt)

func strike(body,contact:KinematicCollision3D):
	if crash_left>0.:return
	var incoming:Vector3=body.velocity
	crash_at=contact.get_position()
	crash_normal=contact.get_normal().normalized()
	if crash_normal.length_squared()<.1:crash_normal=Vector3.UP
	air_restart=true
	incident(body,"机体接触障碍物")
	# Keep the single player body in place for the camera, with no ghost jet or ribbon.
	body.visible=false
	body.grounded=false
	reset_bay()
	for history in ribbons:history.clear()
	collision_burst.emit(crash_at,crash_normal,incoming,contact.get_collider())

func incident(body,reason:String,boundary=false):
	if crash_left>0.:return
	crash_left=IMPACT_TIME if air_restart else 1.46
	crash_reason=reason
	crash_entry=0 if boundary or air_restart else launch_mode
	body.velocity=Vector3.ZERO;body.speed=0.;body.ascent=0.;body.current_rise=0.
	gear_down=gear>.5
	spool=0.;throttle=0.;mouse=0.;stick=0.
	for strip in streak_nodes:strip.mesh.clear_surfaces()
	if not boundary and not air_restart:cue.emit("bump",-11.,.738)

func recover(body):
	var entry=crash_entry
	var after_burst=air_restart
	if entry==0:
		if Vector2(body.position.x,body.position.z).length()>AIRSPACE-340.:
			body.position=Vector3(15.,138.,41.)
			body.heading=.415
		var target=arrive(body)
		if after_burst:
			# Check the corridor in front, not only the point above a broken facade.
			var dir=body.forward(body.heading)
			var ceiling=124.
			for distance in [0.,35.,77.,122.,169.]:
				var top=body.position+dir*distance
				top.y=1220.
				ceiling=maxf(ceiling,deck(body,top).y+90.)
			if target!=null:
				target.y=maxf(ceiling,target.y)
				if target.y>MAX_LEVEL-36. or not free_box(body,target,body.heading):
					target=null
			if target==null:
				body.heading=.415
				target=Vector3(15.,201.,41.)
				while not free_box(body,target,body.heading) and target.y<MAX_LEVEL-42.:
					target.y+=24.
		if target!=null:body.position=target
		else:entry=1
	recoveries+=1
	launch(body,entry)
	if after_burst:reentered.emit()
	cue.emit("return",-19.,1.045)

func touchdown(body):
	if gear<.988 or not gear_down:return "起落架未锁定"
	if absf(bank)>.162:return "机翼未平，翼尖触地"
	if tilt< -.067 or tilt>.264:return "接地姿态过大"
	if body.ascent< -4.14:return "下沉过快"
	if absf(body.velocity.z)>5.7 or absf(slip)>.104:return "偏离跑道方向"
	if body.speed>57.:return "接地速度过高"
	last_sink=body.ascent
	body.grounded=true
	tilt=maxf(.0,tilt);zero_roll();slip=0.;flight_angle=0.;pitch_rate=0.;yaw_rate=0.
	stalled=false;buffet=0.
	body.heading=atan2(body.velocity.x,-body.velocity.z)
	body.velocity.y=0.;body.speed=body.velocity.length()
	body.position.y=Field.CENTER.y+wheels_height()
	ground_roll=0.;touchdowns+=1
	warning="接地　·　收油并按空格刹车";warning_left=2.8
	cue.emit("wing_touch",-17.72+absf(last_sink),.946)
	return ""

func step(body,dt:float,input:Dictionary):
	if crash_left>0.:
		crash_left=maxf(0.,crash_left-dt)
		if crash_left<=0.:recover(body)
		return
	var transit=gear>0. and gear<1.
	pilot(body,dt,input)
	if transit and (gear<=0. or gear>=1.):cue.emit("wing_lock",-15.,.948)
	var previous=body.grounded
	if previous:
		on_wheels(body,dt)
		body.position.y=Field.CENTER.y+wheels_height()
		if not body.grounded:took_off=true
	else:in_air(body,dt)
	var collision=body.move_and_collide(body.velocity*dt)
	body.ascent=body.velocity.y
	var p=body.position
	var at_strip=Field.on_strip(p,.74)
	closest_surface=deck(body,p)
	var clearance=p.y-closest_surface.y
	body.air_height=maxf(.0,clearance-wheels_height()*gear)
	if collision:
		strike(body,collision)
		return
	if body.grounded:
		if not at_strip and (body.speed>24. or not Field.on_apron(p)):
			incident(body,"偏离滑行道" if body.speed<24. else "冲出跑道")
			return
		body.air_height=0.
	elif body.ascent<=.0 and at_strip and p.y<=Field.CENTER.y+wheels_height()+.004:
		var reason=touchdown(body)
		if reason!="":incident(body,reason)
	elif not at_strip and clearance<.076+gear*STANCE and body.ascent<=0.:
		incident(body,"离开跑道接地")
	elif p.y< -69. or p.y>MAX_LEVEL or Vector2(p.x,p.z).length()>AIRSPACE:
		incident(body,"超出练习空域",true)
	if not body.grounded and not stalled and body.air_height>18.:last_safe=p
	if stalled and not first_warning:cue.emit("wing_tone",-17.,1.)
	first_warning=stalled
	body.visual_step=0.
	body.over_ground=0.
	update_model(body,dt)
