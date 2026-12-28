extends RefCounted
# A moving patch, snapped to the SAME spacing used by the shader. No geometry on paths.
# Sampling the highest surface includes revised grading at Shide Road and the stepped plaza.
var layer:ImageTexture
var tufts:MultiMeshInstance3D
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
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=model
	mm.instance_count=SIZE*SIZE
	# Fill from inside to outside. Lower settings only draw the inner cells.
	var done=0
	for r in range(1,SIZE/2+1):
		for j in range(-r,r):
			mm.set_instance_transform(done,Transform3D(Basis.IDENTITY,Vector3(j,0.,-r)*PITCH))
			mm.set_instance_transform(done+1,Transform3D(Basis.IDENTITY,Vector3(j,0.,r-1)*PITCH))
			done+=2
		for j in range(1-r,r-1):
			mm.set_instance_transform(done,Transform3D(Basis.IDENTITY,Vector3(-r,0.,j)*PITCH))
			mm.set_instance_transform(done+1,Transform3D(Basis.IDENTITY,Vector3(r-1,0.,j)*PITCH))
			done+=2
	assert(done==SIZE*SIZE)
	tufts=MultiMeshInstance3D.new()
	tufts.name="LawnDetail"
	tufts.multimesh=mm
	tufts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tufts.custom_aabb=AABB(Vector3(-17.,-21.,-17.),Vector3(34.,26.,34.))
	world.add_child(tufts)
	print("TURF ",w," x ",h," / ",done)

func quality(i):
	if not shader:return
	tufts.multimesh.visible_instance_count=[0,MEDIUM*MEDIUM,SIZE*SIZE][i]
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

func damage(enabled:bool,cut):
	if shader:
		shader.set_shader_parameter("disturbed",enabled)
		if cut:shader.set_shader_parameter("cut",cut)
