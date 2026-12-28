extends SceneTree
func _initialize():
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://campus/students.json"))
	var f=FileAccess.open("res://../checks/L/people.bin",FileAccess.READ)
	if not f:quit(1);return
	var total=0
	for row in data:
		var mesh=ArrayMesh.new()
		for layer in row.materials:
			var n=f.get_32()
			var ni=f.get_32()
			var src=[]
			src.resize(Mesh.ARRAY_MAX)
			src[Mesh.ARRAY_VERTEX]=f.get_buffer(n*12).to_vector3_array()
			src[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
			src[Mesh.ARRAY_TEX_UV]=f.get_buffer(n*8).to_vector2_array()
			src[Mesh.ARRAY_COLOR]=f.get_buffer(n*16).to_color_array()
			src[Mesh.ARRAY_BONES]=f.get_buffer(n*16).to_int32_array()
			src[Mesh.ARRAY_WEIGHTS]=f.get_buffer(n*16).to_float32_array()
			src[Mesh.ARRAY_INDEX]=f.get_buffer(ni*4).to_int32_array()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src)
			mesh.surface_set_name(mesh.get_surface_count()-1,layer.key)
			total+=ni/3
		print("STUDENT ",row.name," ",mesh.get_aabb()," ",row.bones.size())
		if mesh.get_surface_count()!=7:quit(2);return
		if ResourceSaver.save(mesh,"res://campus/student_"+row.name+".res",ResourceSaver.FLAG_COMPRESS)!=OK:quit(3);return
	if f.get_position()!=f.get_length():quit(4);return
	print("CLOTHED ",data.size()," / ",total)
	quit()
