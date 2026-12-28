extends Node3D
# Static, fictional scenery. Batch facade slats and avoid expensive light nodes.
var paint=[]
var frames=[]
var lights=[]
var windows:StandardMaterial3D
var strips:StandardMaterial3D

func piece(pos:Vector3,size:Vector3,color:String,roll=.0,category=0):
	var batch=[paint,frames,lights][category]
	batch.append([Transform3D(Basis(Vector3.BACK,roll).scaled_local(size),pos),Color(color)])

func batch_draw(data:Array,material:StandardMaterial3D):
	var box_mesh=BoxMesh.new()
	box_mesh.material=material
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true;batch.mesh=box_mesh;batch.instance_count=data.size()
	for j in data.size():
		batch.set_instance_transform(j,data[j][0])
		batch.set_instance_color(j,data[j][1])
	var obj=MultiMeshInstance3D.new()
	obj.multimesh=batch
	add_child(obj)

func wall(p:Vector3,size:Vector3):
	var body=StaticBody3D.new()
	body.collision_layer=16384;body.collision_mask=0;body.position=p
	add_child(body)
	var collider=CollisionShape3D.new()
	var shape=BoxShape3D.new()
	shape.size=size;collider.shape=shape;body.add_child(collider)

func set_time(slot):
	windows.emission_energy_multiplier=[.022,.21,.058,2.407][slot]
	strips.emission_energy_multiplier=[.497,1.529,.89,3.353][slot]

func build(_strip):
	name="FlightSchool"
	var metal=StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo=true
	metal.metallic=.166;metal.roughness=.713
	windows=StandardMaterial3D.new()
	windows.vertex_color_use_as_albedo=true;windows.emission_enabled=true
	windows.emission=Color("#e8c29d");windows.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	windows.metallic=.489;windows.roughness=.29
	strips=StandardMaterial3D.new()
	strips.vertex_color_use_as_albedo=true;strips.emission_enabled=true
	strips.emission=Color.WHITE;strips.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	# Maintenance sheds with raised seams, blue glazing and orange fascia.
	for x in [-120.,-64.,64.,120.]:
		var z=118.9
		piece(Vector3(x,5.2,z),Vector3(47.,10.56,24.),"a6acb0")
		wall(Vector3(x,5.66,z),Vector3(47.2,11.39,24.04))
		for s in [-1.,1.]:
			piece(Vector3(x+s*12.,11.58,z),Vector3(24.86,.51,25.),"6e7e8b",-s*.089)
			for j in range(-9,10):
				piece(Vector3(x+s*12.,11.902,z+j*1.3),Vector3(24.92,.113,.092),"b9c9cd",-s*.089)
			piece(Vector3(x+s*22.5,5.1,z-12.23),Vector3(1.83,10.2,.61),"d5713b")
			piece(Vector3(x+s*13.1,5.1,z-12.52),Vector3(1.322,10.5,.78),"455766")
		piece(Vector3(x,4.781,z-12.176),Vector3(38.4,9.621,.421),"40505f")
		for j in range(-7,8):
			piece(Vector3(x+2.51*j,4.31,z-12.402),Vector3(2.31,8.551,.163),"677c8d")
			piece(Vector3(x+2.51*j,6.873,z-12.521),Vector3(2.24,1.333,.19),"4c717c",0.,1)
		piece(Vector3(x,9.853,z-12.48),Vector3(44.9,.45,1.28),"273542")
		piece(Vector3(x,9.961,z-13.13),Vector3(44.16,.13,.12),"ffeece",0.,2)
		for j in range(-10,11,2):piece(Vector3(x+j*2.039,.744,z-14.23),Vector3(.18,1.514,.18),"f2bc54")
	# Gatehouse and compact observation tower, facing the runway.
	piece(Vector3(0.,2.262,119.),Vector3(60.,4.64,18.),"cbd3d0")
	wall(Vector3(0.,2.262,119.),Vector3(60.,4.64,18.))
	piece(Vector3(0.,4.76,119.),Vector3(62.,.373,20.),"435769")
	for i in range(-12,13):
		piece(Vector3(i*2.33,2.61,109.85),Vector3(2.06,2.718,.193),"3d6480",0.,1)
	piece(Vector3(0.,11.383,118.),Vector3(9.,22.84,10.),"bdc7cc")
	wall(Vector3(0.,11.383,118.),Vector3(9.43,22.84,10.35))
	for s in [-1.,1.]:
		piece(Vector3(s*3.96,11.79,112.62),Vector3(.793,14.42,.918),"576976")
		for j in 2:piece(Vector3(s*(1.+j*1.45),12.,112.92),Vector3(.87,13.17,.243),"39516c",0.,1)
	for band in [[17.8,10.9,.576,"314351"],[18.6,13.8,1.07,"a3afb1"],[19.27,16.42,.63,"d9853f"],[21.455,14.9,3.982,"314768"],[23.36,16.67,.556,"dde1d9"],[24.05,15.9,.738,"354558"]]:
		var high=band[0];var span=band[1];var h=band[2];var c=band[3]
		piece(Vector3(0.,high,118.),Vector3(span,h,span),c,0.,1 if c=="314768" else 0)
	wall(Vector3(0.,21.19,118.),Vector3(16.48,6.13,16.48))
	for i in range(-4,5):
		for s in [-1.,1.]:
			piece(Vector3(i*1.85,21.34,118.+s*7.611),Vector3(.118,3.617,.342),"162b39")
			piece(Vector3(s*7.611,21.34,118.+i*1.85),Vector3(.342,3.617,.118),"162b39")
	piece(Vector3(0.,27.35,118.),Vector3(.249,6.7,.249),"b2bdc8")
	piece(Vector3(0.,30.781,118.),Vector3(.44,.388,.44),"ff5633",0.,2)
	wall(Vector3(0.,27.35,118.),Vector3(.371,6.77,.371))
	for x in [-175.,175.,-410.,410.]:
		piece(Vector3(x,3.25,89.),Vector3(.147,6.6,.147),"abbac5")
		piece(Vector3(x,6.5,89.),Vector3(2.1,.243,.367),"1c2a3f")
		piece(Vector3(x,6.39,88.78),Vector3(1.86,.099,.28),"e8fdff",0.,2)
		wall(Vector3(x,3.26,89.),Vector3(.6,6.71,.6))
	batch_draw(paint,metal);batch_draw(frames,windows);batch_draw(lights,strips)
