extends RefCounted
# Packed offline. Leave each layer in its own mip chain, avoiding atlas bleed over joints.
const MAPS=["fabric_color","fabric_bump","fabric_arm"]
static func install(base:ShaderMaterial):
	var file=FileAccess.open("res://campus/fabric.dat",FileAccess.READ)
	if file==null:
		push_error("Missing surface layers")
		return
	var layers=file.get_32()
	var common:Array[Image]=[]
	for key in MAPS:
		var fmt=file.get_32()
		var imgs:Array[Image]=[]
		for i in layers:
			var data=file.get_buffer(file.get_32())
			var img=Image.create_from_data(256,256,true,fmt,data)
			if not img or img.is_empty():
				push_error("Unreadable surface layer "+key+" "+str(i))
				return
			if img.is_compressed():img.decompress()
			img.convert(Image.FORMAT_RG8 if fmt==Image.FORMAT_RGTC_RG else Image.FORMAT_RGBA8)
			imgs.append(img)
		if key=="fabric_color":
			common=imgs
			continue
		if key=="fabric_arm":
			common.append_array(imgs)
			imgs=common
		var stack=Texture2DArray.new()
		var err=stack.create_from_images(imgs)
		if err!=OK:
			push_error("Unable to bind surface family "+key+" "+str(err))
			return
		base.set_shader_parameter("fabric_bump" if key=="fabric_bump" else "fabric_color",stack)
	print("SURFACES ",layers," x ",MAPS.size(),"   ",file.get_position()," bytes")
