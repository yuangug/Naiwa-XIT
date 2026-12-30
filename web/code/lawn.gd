extends RefCounted
# A moving patch, snapped to the SAME spacing used by the shader. No geometry on paths.
# Sampling the highest surface includes revised grading at Shide Road and the stepped plaza.
var layer:ImageTexture
var tufts:Node3D
var near_tiles=[]
var chosen_tiles=[]
var occupancy=PackedByteArray()
var shader:ShaderMaterial
var last:=Vector2i(-9999,-9999)
const PITCH=.143
const SIZE=218
const MEDIUM=156

func load_into(world,facade):
	var bytes=FileAccess.get_file_as_bytes("res://campus/outdoor.dat")
	var w=bytes.decode_u32(0)
	var h=bytes.decode_u32(4)
	var raw=bytes.slice(8).decompress(w*h*4,FileAccess.COMPRESSION_DEFLATE)
	assert(raw.size()==4*w*h)
	var surface=Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,raw)
	layer=ImageTexture.create_from_image(surface)
	facade.set_shader_parameter("ground_cover",layer)
	if DisplayServer.get_name()=="headless":return
	shader=world.sh("lawn")
	shader.set_shader_parameter("ground_cover",layer)
	shader.set_shader_parameter("grass",load("res://art/leafy_grass_color.jpg"))
	shader.set_shader_parameter("pitch",PITCH)
	var pos=PackedVector3Array()
	var vertex=PackedColorArray()
	var faces=PackedInt32Array()
	var dice=RandomNumberGenerator.new()
	dice.seed=70893
	for i in 8:
		var t=TAU*i/8.+dice.randf_range(-.20,.20)
		var root=Vector3(sin(t),0,cos(t))*dice.randf_range(.005,.061)
		var arc=Vector3(sin(t+.58),0,cos(t+.58))*dice.randf_range(.019,.042)
		var a=t+dice.randf_range(-.71,.71)
		var edge=Vector3(cos(a),0.,-sin(a))*dice.randf_range(.0031,.0068)
		var reach=Vector3.UP*dice.randf_range(.038,.089)
		var origin=pos.size()
		var foot=root-Vector3.UP*.014
		var mid=root+reach*.477+arc*.27
		pos.append_array(PackedVector3Array([foot-edge,foot+edge,mid-edge*.756,mid+edge*.756,root+arc+reach]))
		var variation=dice.randf()
		for y in [0.,0.,.492,.492,1.]:
			vertex.append(Color(variation,dice.randf_range(.31,.63),y,1))
		for p in [0,2,3,0,3,1,2,4,3]:faces.append(origin+p)
	var parts=[]
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX]=pos
	parts[Mesh.ARRAY_COLOR]=vertex
	parts[Mesh.ARRAY_INDEX]=faces
	var model=ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,parts)
	model.surface_set_material(0,shader)
	# Split by original grid coordinates. The same ArrayMesh, shader,
	# jitter, pitch and transforms are used at each of the three settings.
	occupancy=FileAccess.get_file_as_bytes("res://campus/lawn_mask.dat").decompress(3584*1856,FileAccess.COMPRESSION_DEFLATE)
	tufts=Node3D.new()
	tufts.name="LawnDetail"
	world.add_child(tufts)
	var bands=[]
	for band in [Vector2i(-109,-78),Vector2i(-78,78),Vector2i(78,109)]:
		for p in range(band.x,band.y,13):
			bands.append(Vector2i(p,mini(13,band.y-p)))
	var variants={}
	var done=0
	for ax in bands:
		for az in bands:
			var dx=ax.y
			var dz=az.y
			var size_id=dx+32*dz
			if not variants.has(size_id):
				var mm=MultiMesh.new()
				mm.transform_format=MultiMesh.TRANSFORM_3D
				mm.mesh=model
				mm.instance_count=dx*dz
				for j in dx:
					for k in dz:
						mm.set_instance_transform(j*dz+k,Transform3D(Basis.IDENTITY,Vector3(j*PITCH,0.,k*PITCH)))
				variants[size_id]=mm
			var tile=MultiMeshInstance3D.new()
			tile.multimesh=variants[size_id]
			tile.position=Vector3(ax.x*PITCH,0.,az.x*PITCH)
			tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Covers gusts, random offsets, blade bend and all encoded surface heights.
			tile.custom_aabb=AABB(Vector3(-.36,-27.5,-.36),Vector3(dx*PITCH+.72,66.6,dz*PITCH+.72))
			tile.visible=false
			tufts.add_child(tile)
			near_tiles.append([tile,ax.x,az.x])
			done+=dx*dz
	assert(done==SIZE*SIZE)
	print("TURF ",w," x ",h," / ",done)

func quality(i):
	if not shader:return
	last=Vector2i(-9999,-9999)
	chosen_tiles=[]
	var half=[0,78,109][i]
	for rec in near_tiles:
		rec[0].visible=false
		if rec[1]>=-half and rec[1]<half and rec[2]>=-half and rec[2]<half:
			chosen_tiles.append(rec)
	shader.set_shader_parameter("extent",[0.,10.48,14.99][i])

func follow(world,where):
	if not shader:return
	var draw=world.quality>0 and where.y<13. and where.x> -643. and where.x<788. and where.z> -416. and where.z<324. and not world.up_in_air
	tufts.visible=draw
	if not draw:return
	var cell=Vector2i(roundi(where.x/PITCH),roundi(where.z/PITCH))
	if cell==last:return
	last=cell
	tufts.position=Vector3(cell.x*PITCH,0.,cell.y*PITCH)
	for rec in chosen_tiles:
		var x=floori(((cell.x+rec[1])*PITCH+640.)*2.5)
		var z=floori(((cell.y+rec[2])*PITCH+416.)*2.5)
		var keep=occupancy.is_empty() or x<0 or z<0 or x>=3584 or z>=1856 or occupancy[z*3584+x]!=0
		if rec[0].visible!=keep:rec[0].visible=keep

func damage(enabled:bool,cut):
	if shader:
		shader.set_shader_parameter("disturbed",enabled)
		if cut:shader.set_shader_parameter("cut",cut)
