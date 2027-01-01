extends RefCounted
# Maps share one texture array, irrespective of the number of original materials.
# This keeps the old sunlight, fracture, weather and room textures in their existing slots.
static func maps() -> Texture2DArray:
	var f=FileAccess.open("res://campus/nature.dat",FileAccess.READ) if FileAccess.file_exists("res://campus/nature.dat") else FileAccess.open_compressed("res://campus/nature.gcz",FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if f==null:
		push_error("Missing local campus material array")
		return null
	var side=f.get_32()
	var count=f.get_32()
	if count!=38 or not side in [512,1024,2048]:
		push_error("Invalid nature map pack")
		return null
	var stack:Array[Image]=[]
	for i in count:
		var tex=Image.create_from_data(side,side,true,Image.FORMAT_DXT5,f.get_buffer(f.get_32()))
		if tex==null or tex.is_empty():
			push_error("Invalid natural surface "+str(i))
			return null
		if side<=512 or (OS.has_feature("web") and not OS.has_feature("s3tc")):
			tex.decompress()
		stack.append(tex)
	f.close()
	var bank=Texture2DArray.new()
	if bank.create_from_images(stack)!=OK:
		push_error("Failed to create local campus materials")
		return null
	print("NATURE_LOCAL ",side," px, ",bank.get_layers()," layers")
	return bank
