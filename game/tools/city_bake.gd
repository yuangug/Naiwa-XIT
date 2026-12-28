extends SceneTree
var file
func read_vec(prototype,n,width):
	var head=var_to_bytes(prototype)
	head.encode_u32(4,n)
	head.append_array(file.get_buffer(n*width))
	return bytes_to_var(head)
func _initialize():
	file=FileAccess.open(ProjectSettings.globalize_path("res://../checks/game/v32/city.bin"),FileAccess.READ)
	var records=JSON.parse_string(FileAccess.get_file_as_string("res://campus/district.json"))
	if not file:
		printerr("No city stream");quit(1);return
	var size=file.get_32()
	assert(size==records.size())
	var total=0
	for i in size:
		var name=records[i].key
		var vc=file.get_32();var ic=file.get_32();var mask=file.get_32()
		var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
		var v=read_vec(PackedVector3Array(),vc,12)
		arrays[Mesh.ARRAY_VERTEX]=v
		arrays[Mesh.ARRAY_NORMAL]=read_vec(PackedVector3Array(),vc,12)
		arrays[Mesh.ARRAY_TEX_UV]=read_vec(PackedVector2Array(),vc,8)
		var idx=file.get_buffer(ic*4).to_int32_array()
		arrays[Mesh.ARRAY_INDEX]=idx
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var status=ResourceSaver.save(mesh,"res://campus/"+name+".res",ResourceSaver.FLAG_COMPRESS)
		assert(status==OK)
		if mask:
			var positions=PackedVector3Array();positions.resize(ic)
			for n in ic:positions[n]=v[idx[n]]
			var shape=ConcavePolygonShape3D.new()
			shape.backface_collision=true
			shape.set_faces(positions)
			status=ResourceSaver.save(shape,"res://campus/"+name+"_hit.res",ResourceSaver.FLAG_COMPRESS)
			assert(status==OK)
		total+=ic
	assert(file.get_position()==file.get_length())
	print("CITY_BAKE_OK ",size," / ",total/3)
	file.close()
	quit()
