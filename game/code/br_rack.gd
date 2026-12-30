extends RefCounted
const BASE="res://code/fps/"
const Arsenal=preload("res://code/br_arsenal.gd")
const AXES=[.102,.09,.098,.037,.031,.085]
const REACH=[.5731,.6,.385,.73,.737,.446]
const SUPPORT=[.285,.315,.255,.408,.366,.315]
const LEVEL=[.074,.068,.075,.006,.029,.054]
const SIGHTS=[.16569,.14148,.1507,.062,.088,.156]
var builder
var kits={}
var world_copies={}
var active=-1
var next_id=-1
var pending=-1
var result=[]
var hi=[]
var loader:Thread
var fresh=[]
var staging=[]
var dynamic=not OS.has_feature("web")
func _init():
	builder=Arsenal.new()
func maps(id,full):
	var path=BASE+("map" if full else "fastmap")+str(id)+".dat"
	var f=FileAccess.open(path,FileAccess.READ)
	if f==null:return []
	var sources=[]
	var output=[]
	while f.get_position()<f.get_length():
		var size=f.get_32()
		if size==0:
			output.append(sources[f.get_32()])
			continue
		var image=Image.new()
		var buf=f.get_buffer(size)
		var status=image.load_jpg_from_buffer(buf)
		if status!=OK:return []
		if image.get_format()!=Image.FORMAT_RGB8:image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps()
		sources.append(image);output.append(image)
	return output
func hydrate(id):
	if kits.has(id):return
	var model_path=BASE+"rig"+str(id)+".scn"
	if not ResourceLoader.exists(model_path):return
	var scene=load(model_path)
	var low=maps(id,false)
	var library=[]
	var mats=[]
	for i in low.size():
		var exists=low.find(low[i])
		library.append(ImageTexture.create_from_image(low[i]) if i==exists else library[exists])
	for i in low.size()/3:
		var finish=StandardMaterial3D.new()
		finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		finish.metallic=1.;finish.roughness=1.
		finish.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		finish.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		finish.ao_enabled=true;finish.normal_enabled=true
		finish.normal_scale=.91
		finish.ao_light_affect=.52
		mats.append(finish)
	kits[id]={scene=scene,mat=mats,low=library}
	install(id,library)
func install(id,tex):
	for idx in kits[id].mat.size():
		var a=kits[id].mat[idx]
		a.albedo_texture=tex[idx*3];a.metallic_texture=tex[idx*3+1];a.roughness_texture=tex[idx*3+1]
		a.ao_texture=tex[idx*3+1];a.normal_texture=tex[idx*3+2]
func finish_job():
	if loader:
		loader.wait_to_finish()
		loader=null
func use(id):
	next_id=id
func tick():
	if not dynamic:return
	if loader:
		if loader.is_alive():return
		result=loader.wait_to_finish();loader=null
	if active!=next_id and active>=0:
		install(active,kits[active].low);hi=[];active=-1
	if not result.is_empty():
		if next_id!=pending:result=[];staging=[];return
		var n=staging.size()
		var i=result.find(result[n])
		staging.append(ImageTexture.create_from_image(result[n]) if n==i else staging[i])
		if staging.size()==result.size():
			active=pending;hi=staging;staging=[];result=[]
			install(active,hi)
		return
	if next_id>=0 and active!=next_id and kits.has(next_id) and FileAccess.file_exists(BASE+"map"+str(next_id)+".dat"):
		pending=next_id
		loader=Thread.new()
		loader.start(maps.bind(pending,true),Thread.PRIORITY_LOW)
func make(id,animate=false):
	if id>=6:return builder.instance(id)
	hydrate(id)
	if not kits.has(id):return builder.instance(id)
	if not animate and world_copies.has(id):return world_copies[id].duplicate()
	var holder=Node3D.new()
	var rig=kits[id].scene.instantiate()
	rig.name="Model"
	rig.rotation.y=PI
	holder.add_child(rig)
	var objects=rig.find_children("*","MeshInstance3D",true,false)
	for item in objects:
		for k in item.mesh.get_surface_count():
			var ref=item.mesh.surface_get_material(k)
			var ix=int(ref.resource_name.trim_prefix("surface_").left(2))
			item.set_surface_override_material(k,kits[id].mat[ix])
		if animate:
			item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			item.ignore_occlusion_culling=true
			item.custom_aabb=AABB(Vector3(-1,-1,-1),Vector3(2,2,2))
			continue
		# Reuse full-resolution rest meshes without a Skeleton3D on stationary pickups.
		item.skin=null
		item.skeleton=NodePath("")
		var orig=item.transform
		item.owner=null
		item.get_parent().remove_child(item);holder.add_child(item)
		item.transform=Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)*orig
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if id==4:
		var scope=MeshInstance3D.new()
		scope.name="HighZoom"
		scope.mesh=load(BASE+"scope.res")
		scope.scale=Vector3.ONE*.76
		scope.rotation.y=PI
		scope.position=Vector3(0.,.0112,-.032)
		holder.add_child(scope)
	if not animate:
		rig.free()
		world_copies[id]=holder
		return holder.duplicate()
	return holder
func close():
	finish_job()
	for obj in world_copies.values():obj.free()
	world_copies.clear();kits.clear()
