extends SceneTree
var file
func read_vec(prototype,n,width):
	var head=var_to_bytes(prototype)
	head.encode_u32(4,n)
	head.append_array(file.get_buffer(n*width))
	return bytes_to_var(head)
func _initialize():
	file=FileAccess.open("res://../checks/game/v31/horizon.bin",FileAccess.READ)
	if not file: file=FileAccess.open(ProjectSettings.globalize_path("res://../checks/game/v31/horizon.bin"),FileAccess.READ)
	for group in ["perimeter","skyline"]:
		var vc=file.get_32();var ic=file.get_32();var hc=file.get_32()
		var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
		var v=read_vec(PackedVector3Array(),vc,12)
		arrays[Mesh.ARRAY_VERTEX]=v
		arrays[Mesh.ARRAY_NORMAL]=read_vec(PackedVector3Array(),vc,12)
		arrays[Mesh.ARRAY_TEX_UV]=read_vec(PackedVector2Array(),vc,8)
		arrays[Mesh.ARRAY_INDEX]=file.get_buffer(ic*4).to_int32_array()
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var status=ResourceSaver.save(mesh,"res://campus/"+group+".res",ResourceSaver.FLAG_COMPRESS)
		assert(status==OK)
		print(group," verts ",vc," / indices ",ic," / hits ",hc)
		if hc:
			var index=file.get_buffer(hc*4).to_int32_array()
			var positions=PackedVector3Array();positions.resize(hc)
			for n in hc:positions[n]=v[index[n]]
			var shape=ConcavePolygonShape3D.new()
			shape.backface_collision=true
			shape.set_faces(positions)
			assert(ResourceSaver.save(shape,"res://campus/"+group+"_hit.res",ResourceSaver.FLAG_COMPRESS)==OK)
	file.close()
	quit()
