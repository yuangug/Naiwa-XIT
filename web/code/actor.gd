extends Node3D

var avatars:Array
var index := -1
var key := ""
var title := ""
var label := ""
var model:Node3D
var body:MeshInstance3D
var material:ShaderMaterial
var foot:=0.
var effort:=0.
var age:=0.
var hop:=0.
var pop:=0.
var lean:=0.
var form:=0
var over:=0.
var goal_height:=1.52
var default_scale=Vector3.ONE
var facing:=0.
var mode:=0
var start_y:=0.
var height:=1.52
var no_walk:=false
var mesh_box:AABB

func _init():
	avatars=JSON.parse_string(FileAccess.get_file_as_string("res://actors/list.json"))

func select(i:int, immediate:=false):
	var choice=posmod(i,avatars.size())
	if index==choice:return
	if is_instance_valid(model):
		remove_child(model)
		model.queue_free()
	index=choice
	var record=avatars[choice]
	key=record.key;title=record.name;label=record.label
	form=3 if key in ["fish","sigma","poop","egg","bottle"] else (2 if key=="dog" else (1 if key in ["little","chicken","cow","pink","bean","side","capy","tea","kangaroo"] else 0))
	var scene:PackedScene=load("res://actors/"+key+".glb")
	model=scene.instantiate()
	add_child(model)
	body=model if model is MeshInstance3D else model.find_children("*","MeshInstance3D",true,false)[0]
	mesh_box=body.get_aabb()
	var old:StandardMaterial3D=body.get_active_material(0)
	material=ShaderMaterial.new()
	material.shader=load("res://materials/actor.gdshader")
	material.set_shader_parameter("paint",old.albedo_texture)
	material.set_shader_parameter("finish_map",old.roughness_texture if old.roughness_texture else old.metallic_texture)
	material.set_shader_parameter("form",form)
	body.material_override=material
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	default_scale=model.scale
	height=goal_height*(.854 if key in ["little","egg","cat","mouse","tea","bean","dog","poop","chicken","capy","sigma"] else 1.)
	start_y=-mesh_box.position.y*height/2.15
	over=0.
	pop=.0 if immediate else 1.
	update_pose(0.,0.,0.,0.,0)

func update_pose(delta:float,speed:float,vertical:float,turn:float,riding:int,landing:=0.):
	if not body:return
	age+=delta
	mode=riding
	lean=lerpf(lean,clampf(turn,-1.,1.),minf(1.,delta*8.))
	effort=move_toward(effort,clampf(absf(speed)/3.,0.,1.) if riding==0 and not no_walk else 0.,delta*7.)
	foot=fmod(foot+delta*(4.2+absf(speed)*1.239),TAU)
	var roll=sin(foot)
	var bounce=absf(cos(foot))
	var breathe=sin(age*2.847+index*.605)
	hop=maxf(hop-delta*4.2,landing)
	pop=maxf(0.,pop-delta*2.86)
	var step=effort*bounce*(.143 if form==3 else .069)
	var squash=hop+.228*effort*(1.-bounce)+.612*sin(pop*PI)
	var air=clampf(vertical/9.,-.85,1.) if riding==0 else 0.
	var smile=sin((1.-pop)*PI)
	var scale_y=(height/2.15)*(1.+smile*.102)
	model.scale=default_scale*scale_y
	model.position=Vector3(0.,start_y+step+.112*smile,0.)
	model.rotation=Vector3(.079*effort-.088*air+.014*breathe,.066*roll*effort,.089*roll*effort-.111*lean+.01*breathe)
	if riding==2:
		model.position.y+=sin(age*3.01)*.024
		model.rotation.x=.212+.155*absf(speed)*.026
	if riding==1:
		model.rotation.x=.034+sin(age*4.)*.014
	material.set_shader_parameter("effort",effort)
	material.set_shader_parameter("phase",foot)
	material.set_shader_parameter("squash",squash)
	material.set_shader_parameter("breathe",breathe)
	material.set_shader_parameter("carried",1. if riding==2 else 0.)
	material.set_shader_parameter("pop",pop)
