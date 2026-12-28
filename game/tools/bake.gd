extends SceneTree

const OUT := "res://campus/"
var f: FileAccess
var prev := -1
var mesh: ArrayMesh
var faces := PackedVector3Array()
var info: Array = []
var piece := 0
var stem := ""
var stats := {"vertices":0,"triangles":0,"intersections":0}

func packed(prototype, n:int, width:int):
	var head := var_to_bytes(prototype)
	assert(head.size() == 8)
	head.encode_u32(4,n)
	head.append_array(f.get_buffer(n*width))
	return bytes_to_var(head)

func save_one():
	if prev < 0:
		return
	var id := stem+str(prev)
	var box := mesh.get_aabb()
	var result = ResourceSaver.save(mesh,OUT+id+".res",ResourceSaver.FLAG_COMPRESS)
	assert(result == OK,"saving mesh")
	if not faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		result = ResourceSaver.save(shape,OUT+id+"_hit.res",ResourceSaver.FLAG_COMPRESS)
		assert(result == OK,"saving collider")
	info.append({"file":id,"piece":piece,"hit":not faces.is_empty(),"center":[box.get_center().x,box.get_center().y,box.get_center().z],"size":[box.size.x,box.size.y,box.size.z]})
	faces.clear()
	mesh = null

func read_meshes(base:String):
	var src=base+"_ao" if base=="campus" else base
	var root="res://../checks/game/v35/raw/" if "L" in OS.get_cmdline_user_args() else "res://../checks/game/v34/raw/" if "K" in OS.get_cmdline_user_args() else "res://../checks/game/v33/raw/" if "J" in OS.get_cmdline_user_args() else "res://../checks/game/raw/"
	f = FileAccess.open(ProjectSettings.globalize_path(root)+src+".bin",FileAccess.READ)
	assert(f!=null)
	assert(f.get_buffer(4).get_string_from_ascii()=="XIT2","asset header")
	var n = f.get_32()
	info.clear()
	prev = -1
	stem = {"campus":"cell","nursery":"species","architecture":"block","site":"tile","orchard":"orchard"}[base]
	for si in n:
		var index := f.get_32()
		if prev != index:
			save_one()
			prev = index
			mesh = ArrayMesh.new()
			mesh.resource_name = stem+str(prev)
		piece = f.get_32()
		var finish := f.get_32()
		var verts := f.get_32()
		var indices := f.get_32()
		var num_lods := f.get_32()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = packed(PackedVector3Array(),verts,12)
		arrays[Mesh.ARRAY_NORMAL] = packed(PackedVector3Array(),verts,12)
		arrays[Mesh.ARRAY_COLOR] = packed(PackedColorArray(),verts,16)
		arrays[Mesh.ARRAY_TEX_UV] = packed(PackedVector2Array(),verts,8)
		arrays[Mesh.ARRAY_INDEX] = f.get_buffer(indices*4).to_int32_array()
		var lods := {}
		for h in num_lods:
			var dist = f.get_float()
			lods[dist] = f.get_buffer(f.get_32()*4).to_int32_array()
		var num = f.get_32()
		if num>0:
			faces.append_array(packed(PackedVector3Array(),num,12))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
		mesh.surface_set_name(mesh.get_surface_count()-1,str(finish))
		stats.vertices+=verts
		stats.triangles+=indices/3
		stats.intersections+=num/3
		if si%35==0: print("Baking ",si," / ",n," ",stats)
	save_one()
	assert(f.get_position()==f.get_length(),"binary alignment")
	f.close()
	var output=FileAccess.open(OUT+base+"_data.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(info))
	output.close()
	print("Baked ",base," ",info.size()," meshes ",stats)
func _initialize():
	for category in ["site","architecture","nursery","orchard"]:
		if OS.get_cmdline_user_args().is_empty() or category in OS.get_cmdline_user_args():
			read_meshes(category)
	quit()
