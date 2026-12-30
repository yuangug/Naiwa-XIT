extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var source=OS.get_environment("XIT_MODELS")
	var out=OS.get_environment("XIT_PC_HD")
	var dest=OS.get_environment("XIT_LO")
	for where in [out,dest]:DirAccess.make_dir_recursive_absolute(where)
	for n in [4]:
		var doc=GLTFDocument.new()
		var state=GLTFState.new()
		var status=doc.append_from_file(source+"/rig"+str(n)+".glb",state)
		if status!=OK:
			print("bad ",n,status);quit(2);return
		var scene=doc.generate_scene(state,30,true,true)
		root.add_child(scene)
		var anim=scene.find_child("AnimationPlayer",true,false)
		var skeleton=scene.find_children("*","Skeleton3D",true,false)[0]
		if not anim:
			anim=AnimationPlayer.new();scene.add_child(anim)
		print(n," rig ",skeleton.get_bone_count()," inspect ",anim.has_animation("inspect")," reload ",anim.has_animation("reload"))
		for name in ["BOLT","MAGAZINE","FX_FIRE","TRIGGER"]:
			var i=skeleton.find_bone(name)
			if i>=0:print("  ",name," ",skeleton.get_bone_global_rest(i).origin)
		for ob in scene.find_children("*","MeshInstance3D",true,false):
			var list=[]
			for i in ob.mesh.get_surface_count():list.append(ob.mesh.surface_get_material(i).resource_name)
			print(ob.name," ",list," ",ob.mesh.get_aabb())
		var bag=PackedScene.new()
		if bag.pack(scene)!=OK:quit(3);return
		var file=out+"/rig"+str(n)+".scn"
		var ok=ResourceSaver.save(bag,file,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
		print("saved ",ok)
		scene.queue_free()
		if OS.get_environment("XIT_TEX")=="0":continue
		var file_a=FileAccess.open(source+"/pbr"+str(n)+".dat",FileAccess.READ)
		var pc=FileAccess.open(out+"/map"+str(n)+".dat",FileAccess.WRITE)
		var lo=FileAccess.open(dest+"/map"+str(n)+".dat",FileAccess.WRITE)
		var seen={}
		while file_a.get_position()<file_a.get_length():
			var size=file_a.get_32()
			var raw=file_a.get_buffer(size)
			var h=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw)
			var key=h.finish().hex_encode()
			if seen.has(key):
				pc.store_32(0);pc.store_32(seen[key])
				lo.store_32(0);lo.store_32(seen[key])
				continue
			seen[key]=seen.size()
			var image=Image.new()
			if image.load_jpg_from_buffer(raw)!=OK:quit(4);return
			pc.store_32(size);pc.store_buffer(raw)
			image.resize(768,768,Image.INTERPOLATE_LANCZOS)
			var buf=image.save_jpg_to_buffer(.92)
			lo.store_32(buf.size());lo.store_buffer(buf)
		file_a.close();lo.close();pc.close()
		print("ready ",n)
	var doc=GLTFDocument.new()
	var st=GLTFState.new()
	doc.append_from_file(source+"/scope.glb",st)
	var scope=doc.generate_scene(st)
	root.add_child(scope)
	var parts={}
	var total=0
	for item in scope.find_children("*","MeshInstance3D",true,false):
		if "clamp" in item.name or "coated" in item.name:print(item.name," ",item.global_transform*item.mesh.get_aabb())
		for k in item.mesh.get_surface_count():
			var surface=item.mesh.surface_get_material(k)
			if not parts.has(surface):
				parts[surface]=SurfaceTool.new()
				parts[surface].begin(Mesh.PRIMITIVE_TRIANGLES)
				parts[surface].set_material(surface)
			parts[surface].append_from(item.mesh,k,item.global_transform)
	var result=ArrayMesh.new()
	for m in parts:
		var tool=parts[m]
		tool.commit(result)
		m.albedo_color=Color.from_string("#"+m.resource_name.split(":")[0],Color.DARK_SLATE_GRAY)
		m.metallic=.81
		m.roughness=.32
		if m.resource_name.ends_with(":3"):
			m.albedo_color=Color("#192e3f")
			m.roughness=.116
		if m.resource_name.ends_with(":4"):m.metallic=.48
		result.surface_set_material(result.get_surface_count()-1,m)
	for k in result.get_surface_count():total+=result.surface_get_array_index_len(k)/3
	print("scope ",result.get_aabb()," tri ",total)
	ResourceSaver.save(result,out+"/scope.res",ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("IMPORT_OK")
	quit()
