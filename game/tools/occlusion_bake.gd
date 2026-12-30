extends SceneTree
func _initialize():
	var rows=JSON.parse_string(FileAccess.get_file_as_string("res://campus/architecture_data.json"))
	var out=FileAccess.open("res://campus/occlusion.dat",FileAccess.WRITE)
	var total=0
	var records=0
	for item in rows:
		var id=int(item.file.trim_prefix("block"))
		if maxf(item.size[0],item.size[2])<5.2:continue
		var m=load("res://campus/"+item.file+".res")
		var faces=PackedVector3Array()
		for i in m.get_surface_count():
			if m.surface_get_name(i)!="0":continue
			var arr=m.surface_get_arrays(i)
			var vertices:PackedVector3Array=arr[0]
			var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
			if indices==null:continue
			for j in range(0,indices.size(),3):
				var a=vertices[indices[j]]
				var b=vertices[indices[j+1]]
				var c=vertices[indices[j+2]]
				var normal=(b-a).cross(c-a)
				var area=normal.length()
				if area<9. or normal.abs().max_axis_index()==1 and area<65.:continue
				var side=maxf(a.distance_squared_to(b),maxf(b.distance_squared_to(c),a.distance_squared_to(c)))
				if side*1.35>area*area:continue
				faces.append(a)
				faces.append(b)
				faces.append(c)
		if faces.size()>=6:
			out.store_32(id)
			out.store_32(faces.size())
			out.store_buffer(faces.to_byte_array())
			total+=faces.size()/3
			records+=1
	print("OPAQUE ",records," tiles, ",total," original opaque triangles")
	out.close()
	quit()
