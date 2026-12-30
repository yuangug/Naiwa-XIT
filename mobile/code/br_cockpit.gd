extends Node3D
# Vehicle-local coordinates. Roadster has a single centre seat, the loader
# driver sits behind the engine housing. Both models face -Z.
const EYES=[Vector3.ZERO,Vector3(0.,1.413,.259),Vector3(0.,2.407,.86)]
const RELAXED=[0.,-.101,-.136]
var field
var dashboards={}
var wheels={}
var needles={}
var local_body
var original
var driving_mesh
var active_type=0
var active_car=-1
var steer_out=0.
var materials={}

func drive(cam,p,dt,car_view,heading_before):
	# Accumulate this physics step's actual turn, including any collision
	# correction. Preserve the user's relative free-look while cornering.
	var offset=angle_difference(heading_before,cam.yaw)
	var look=clampf(offset,-1.39,1.39)
	var tilt=clampf(cam.pitch,-.64,.51)
	if car_view<=0.:
		look=lerpf(look,.0,1.-exp(-dt*6.8))
		tilt=lerpf(tilt,RELAXED[p.mode],1.-exp(-dt*6.5))
	cam.yaw=p.heading+look
	cam.pitch=tilt

func finish():
	if active_type==0:return
	dashboards[active_type].visible=false
	if is_instance_valid(local_body):
		local_body.mesh=original
	local_body=null
	active_type=0
	active_car=-1

func _exit_tree():
	finish()

func view(cam,p,s,fp,pos):
	var car=field.sim.field.parking[s.car]
	var kind=int(car.type)
	var own=fp and p.mode==kind
	var root=p.vehicles[kind] if own else field.cars[s.car]
	if active_type!=kind or active_car!=s.car:
		finish()
		if not dashboards.has(kind):build(kind)
		dashboards[kind].visible=true
		active_type=kind
		active_car=s.car
		steer_out=.0
		if kind==1:
			var body=root.find_child("Monocoque*",true,false)
			if body is MeshInstance3D:
				local_body=body
				original=body.mesh
				if not driving_mesh:driving_mesh=windscreen(original)
				body.mesh=driving_mesh
	var base=root.global_transform if own else Transform3D(Basis(Vector3.UP,-s.yaw),pos)
	global_transform=base
	var steer=p.steer if own else 0.
	steer_out=lerpf(steer_out,steer,1.-exp(-16.*get_process_delta_time()))
	wheels[kind].rotation.z=-steer_out*(1.56 if kind==1 else .92)
	needles[kind].rotation.z=2.22-4.44*clampf(absf(s.speed)/(41. if kind==1 else 13.),0.,1.)
	var yaw=angle_difference(p.heading,cam.yaw) if own else .0
	var pitch=cam.pitch if own else RELAXED[kind]
	var mount=Basis(Vector3.UP,-yaw)*Basis(Vector3.RIGHT,pitch)
	return Transform3D(base.basis*mount,base*EYES[kind])

func windscreen(src):
	# The original low wind deflector crosses the first-person sight line.
	# Keep the sill and the bonnet, extend only the glass and upper frame.
	# Override the occupied car only. Never edit a shared imported mesh.
	var copy=ArrayMesh.new()
	for i in src.get_surface_count():
		var mat=src.surface_get_material(i)
		var data=src.surface_get_arrays(i)
		var verts=data[Mesh.ARRAY_VERTEX]
		var glass=mat is StandardMaterial3D and mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED
		if glass:
			mat=mat.duplicate()
			mat.albedo_color=Color(.54,.76,.84,.053)
			mat.metallic=.0;mat.roughness=.77
		for k in verts.size():
			var v=verts[k]
			if v.y>1.225 and v.z<-.23 and v.z>-.42 and absf(v.x)<.74:
				v.y+=.52
				verts[k]=v
		data[Mesh.ARRAY_VERTEX]=verts
		copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		copy.surface_set_material(i,mat)
	return copy

func finish_material(key):
	if materials.has(key):return materials[key]
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(key);m.roughness=.68
	if key=="#717e87":m.metallic=.67;m.roughness=.34
	if key in ["#79efdf","#ffaf42","#ff7244","#d3e8ed"]:
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	materials[key]=m
	return m

func piece(parent,shape,at,tone):
	var node=MeshInstance3D.new()
	node.mesh=shape
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override=finish_material(tone)
	parent.add_child(node)
	node.position=at
	return node

func block(parent,at,size,tone):
	var shape=BoxMesh.new();shape.size=size
	return piece(parent,shape,at,tone)

func disk(parent,at,r,h,tone):
	var shape=CylinderMesh.new()
	shape.top_radius=r;shape.bottom_radius=r;shape.height=h;shape.radial_segments=32
	var d=piece(parent,shape,at,tone)
	d.rotation.x=PI*.5
	return d

func build(kind):
	var car=kind==1
	var line="#79efdf" if car else "#ffaf42"
	var panel=Node3D.new();add_child(panel);dashboards[kind]=panel
	var dash=Node3D.new();panel.add_child(dash)
	dash.position=Vector3(0.,.959,-.581) if car else Vector3(0.,1.95,.164)
	dash.rotation.x=-.148
	block(dash,Vector3(0.,-.065,-.071),Vector3(1.27 if car else 1.01,.222,.172),"#191f25")
	block(dash,Vector3(0.,.044,-.07),Vector3(1.255 if car else 1.,.014,.178),"#323940")
	for sign_value in [-1.,1.]:
		var side=sign_value*(.474 if car else .401)
		block(dash,Vector3(side,.002,.019),Vector3(.171,.067,.008),"#070e13")
		for j in 4:
			block(dash,Vector3(side,.026-.015*j,.024),Vector3(.154,.004,.009),"#414c54")
		block(dash,Vector3(side,-.047,.02),Vector3(.20,.004,.007),line)
	# Recessed instrument cluster and a moving speed needle. Offset it
	# slightly from the hub to keep its upper arc visible while turning.
	var meter=Node3D.new();dash.add_child(meter)
	meter.position=Vector3(-.346,.067,.025) if car else Vector3(-.352,.078,.025)
	if not car:meter.scale=Vector3.ONE*.85
	disk(meter,Vector3.ZERO,.097,.038,"#363f47")
	disk(meter,Vector3(0.,0.,.02),.09,.006,"#081217")
	for m in 13:
		var a=2.22-4.44*m/12.
		block(meter,Vector3(-sin(a)*.076,cos(a)*.076,.025),Vector3(.0035,.013 if m%3==0 else .007,.003),line if m<10 else "#ff7244").rotation.z=a
	var needle=Node3D.new();meter.add_child(needle);needles[kind]=needle
	block(needle,Vector3(.0,.033,.028),Vector3(.004,.066,.003),"#ff7244")
	disk(meter,Vector3(.0,.0,.03),.008,.006,"#717e87")
	var axis=Node3D.new();panel.add_child(axis)
	axis.position=Vector3(0.,1.013,-.42) if car else Vector3(0.,2.006,.248)
	axis.rotation.x=.445 if car else -.385
	var hub=Node3D.new();axis.add_child(hub);wheels[kind]=hub
	# The roadster contains a round steering rim in its GLB.
	if not car:
		var rim=TorusMesh.new();rim.outer_radius=.219;rim.inner_radius=.174
		rim.rings=40;rim.ring_segments=12
		piece(hub,rim,Vector3.ZERO,"#202328").rotation.x=PI*.5
		disk(axis,Vector3(0.,0.,-.071),.036,.182,"#333d44")
	for ang in [-1.33,1.33,PI]:
		var axis_vec=Vector3(-sin(ang),cos(ang),0.)
		block(hub,axis_vec*.109,Vector3(.034,.17,.023),"#303940").rotation.z=ang
		block(hub,axis_vec*.119+Vector3.BACK*.014,Vector3(.016,.092,.006),"#717e87").rotation.z=ang
	disk(hub,Vector3(0.,0.,.029),.067,.04,"#12191d")
	disk(hub,Vector3(0.,0.,.052),.022,.01,"#717e87")
	block(hub,Vector3(.0,.194,.0),Vector3(.019,.04,.046),line)
