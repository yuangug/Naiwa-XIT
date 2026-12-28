extends SceneTree
# Prepack the colour, tangent-space normals and ambient / roughness / metal layers with mipmaps.
# Packed bytes, not imported texture stubs, work in both the headless QA project and release.
func _initialize():
	var src=ProjectSettings.globalize_path("res://../checks/L/finishes/")
	var ops=JSON.parse_string(FileAccess.get_file_as_string(src+"used.json"))
	if not ops or ops.layers.size()!=16:
		push_error("Missing surface sources")
		quit(1);return
	var dest=ProjectSettings.globalize_path("res://campus/fabric.dat")
	var pack=FileAccess.open(dest+".tmp",FileAccess.WRITE)
	pack.store_32(ops.layers.size())
	for kind in ["Diffuse","nor_gl","arm"]:
		var fmt=-1
		for entry in ops.layers:
			var tile=Image.load_from_file(src+entry[kind])
			if not tile or tile.get_size()!=Vector2i(1024,1024):
				push_error(entry[kind]);quit(2);return
			var normal=kind=="nor_gl"
			tile.convert(Image.FORMAT_RGB8)
			if tile.generate_mipmaps(normal)!=OK:
				push_error("mips: "+entry[kind]);quit(3);return
			if normal:tile.convert(Image.FORMAT_RG8)
			var result=tile.compress(Image.COMPRESS_S3TC,Image.COMPRESS_SOURCE_GENERIC)
			if result!=OK:
				push_error("compression: "+entry[kind]+" "+str(result));quit(4);return
			var buf=tile.get_data()
			if fmt<0:
				fmt=tile.get_format()
				print(kind, " format ", fmt, " bytes ",buf.size())
				pack.store_32(fmt)
			if fmt!=tile.get_format() or not tile.has_mipmaps():
				push_error("formats: "+entry[kind]);quit(5);return
			pack.store_32(buf.size())
			pack.store_buffer(buf)
	pack.close()
	if DirAccess.rename_absolute(dest+".tmp",dest)!=OK:
		push_error("cannot install material data");quit(6);return
	print("Completed ",ops.layers.size()," materials, ",ops.layers.size()*3," maps.")
	quit()
