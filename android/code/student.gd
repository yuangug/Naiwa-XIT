extends Node3D
# Coordinates follow the shared neutral skin. All quaternions below are in the joint frame.
var bones={}
var skel:Skeleton3D
var model:MeshInstance3D
var female=false
var kind=""
var turns=0.
var offset=0.
var peak=1.7
var anchor:=Vector3.ZERO
var index=0
var speed=0.
var central=0.
var track=[]
var phase=0.
var clock=0.
var faced=0.
var course=""
static var baggage={}
var soles=[]
var ground_offset=0.
var foot_margin=0.
var props
var destination:Vector3
var strength=.0
var cycle=.0
var vectors={}
const SURFACE=preload("res://materials/walker.gdshader")
const TONE=["#c9c5b2","#f9f5ed","#78a5b7","#697366","#b7694e","#b6a185","#d3ddeb","#4d5a79","#aeb5b6","#f3e8cf"]
const LEG=["#e2e4e5","#d6d1cf","#99979c","#ece5d8","#afafb4","#828082"]
static func load_mesh(row):
	var mesh:Mesh=load("res://campus/student_"+row.name+".res")
	for i in row.materials.size():
		var part=row.materials[i]
		var mat=ShaderMaterial.new()
		mat.shader=SURFACE
		mat.set_shader_parameter("component",int(part.type))
		mat.set_shader_parameter("solid",part.key in ["male_casualsuit06","female_casualsuit01"])
		mat.set_shader_parameter("albedo",load("res://art/walkers/"+part.diffuse))
		if part.normal!="":
			mat.set_shader_parameter("mapped",true)
			mat.set_shader_parameter("relief",load("res://art/walkers/"+part.normal))
		mesh.surface_set_material(i,mat)
	return mesh

func setup(row,mesh,ordinal:int):
	index=ordinal
	name=row.name+"_"+str(ordinal)
	kind=row.name
	female=row.body=="female"
	peak=row.height
	offset=fmod(float(ordinal)*5.486,TAU)
	skel=Skeleton3D.new()
	skel.name="Joints"
	add_child(skel)
	var bind:=Skin.new()
	for k in row.bones:
		var id=skel.get_bone_count()
		bones[k[0]]=id
		skel.add_bone(k[0])
		var p=int(k[1])
		var origin=Vector3(k[2][0],k[2][1],k[2][2])
		var delta=origin
		if p>=0:
			skel.set_bone_parent(id,p)
			var parent=row.bones[p][2]
			delta-=Vector3(parent[0],parent[1],parent[2])
		skel.set_bone_rest(id,Transform3D(Basis.IDENTITY,delta))
		bind.add_bind(id,Transform3D(Basis.IDENTITY,-origin))
	skel.reset_bone_poses()
	for side in ["_l","_r"]:
		for k in ["lowerarm","hand"]:
			vectors[k+side]=skel.get_bone_rest(bones[k+side]).origin.normalized()
	model=MeshInstance3D.new()
	model.name="Clothed"
	skel.add_child(model)
	model.mesh=mesh
	model.skin=bind
	model.skeleton=NodePath("..")
	model.custom_aabb=AABB(Vector3(-.67,-.19,-.85),Vector3(1.34,2.21,1.7))
	model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	model.set_instance_shader_parameter("outfit",Color(TONE[(ordinal*3+1)%TONE.size()]))
	model.set_instance_shader_parameter("lower",Color(LEG[ordinal%LEG.size()]))
	model.set_instance_shader_parameter("complexion",.946+.125*sin(offset*1.614))
	if ordinal%5 in [0,1,3] and kind in ["jun","yi","an","shen"]:
		var link=BoneAttachment3D.new()
		skel.add_child(link)
		link.bone_name="spine_03"
		var style=ordinal%6
		var cache_key=style+int(female)*6
		if not baggage.has(cache_key):baggage[cache_key]=preload("res://code/rucksack.gd").new().create(female,style)
		props=MeshInstance3D.new()
		props.mesh=baggage[cache_key]
		props.position.y=0.
		props.position.z=0.
		link.add_child(props)
	for side in ["_l","_r"]:
		for tip in ["foot","ball"]:
			var id=bones[tip+side]
			var ankle=skel.get_bone_global_rest(id).origin
			soles.append([id,Vector3(.0,-ankle.y,-.043 if tip=="foot" else .032)])
	posture(.0,.0,0.)

func rotate_bone(key:String,x:float,y:float,z:float):
	var r=Quaternion.from_euler(Vector3(x,y,z)*.01745329252)
	skel.set_bone_pose_rotation(bones[key],r)

func posture(t:float,stride:float,pacing:float):
	var a=sin(stride)
	var walking=pacing>.05
	var inhale=sin(t*1.86+offset)
	var sway=sin(t*.957+offset*1.304)
	var glance=sin(t*.382+offset)*sin(t*.764+offset*1.741)
	var lift=absf(a)
	var moving=clampf(pacing/1.21,0.,1.)
	var jog=clampf((pacing-1.69)/1.47,0.,1.)
	var weight=.96*sin(t*.502+offset)
	var bias=weight*1.91*(1.-moving)
	var pelvis=skel.get_bone_rest(bones["pelvis"]).origin
	pelvis.y+=moving*(.014-.032*lift)+.005*inhale-.011
	pelvis.x+=bias*.006+cos(stride)*moving*.017
	skel.set_bone_pose_position(bones["pelvis"],pelvis)
	rotate_bone("pelvis",0.,a*moving*3.,-.32*bias)
	rotate_bone("spine_01",1.+jog*7.,-a*moving*4.,bias*.61)
	rotate_bone("spine_03",1.4+.46*inhale,-a*moving*6.+sway*2.3,-bias*.61)
	rotate_bone("neck_01",1.7+.787*inhale,3.61*glance,bias)
	rotate_bone("head",.731+sway*1.78+glance*2.13,12.8*glance-1.34*sway,-1.45*glance)
	for side in [-1.,1.]:
		var end="_l" if side>0. else "_r"
		var foot=a*side
		var forward=clampf(cos(stride)*side,0.,1.)
		var knee=4.+(36.+jog*32.)*forward*forward*moving
		var hip=-(19.194+jog*13.)*foot*moving-knee*.43+1.53*side*(1.-moving)
		rotate_bone("thigh"+end,hip,2.45*side,(-3.52-.73*moving)*side)
		rotate_bone("calf"+end,knee,0.,0.)
		rotate_bone("foot"+end,-(knee+hip)*.847+forward*moving*11.,1.39*side,3.46*side)
		rotate_bone("clavicle"+end,0.,.457*inhale,.61*side*inhale)
		var spread=.242 if kind in ["chen","lin","qiu"] else .197
		var swing=deg_to_rad(5.3+foot*moving*22.+sway*2.62)
		var curl=deg_to_rad(-13.-13.*moving-41.*jog+glance*3.9)
		var upper=Vector3(side*spread,-cos(swing),-sin(swing)).normalized()
		var lower=Vector3(side*(.056+.073*sway),-cos(swing+curl),-sin(swing+curl)).normalized()
		var arm=Quaternion(vectors["lowerarm"+end],upper)
		var fore=Quaternion(arm*vectors["hand"+end],lower)*arm
		skel.set_bone_pose_rotation(bones["upperarm"+end],arm)
		skel.set_bone_pose_rotation(bones["lowerarm"+end],arm.inverse()*fore)
		rotate_bone("hand"+end,2.43,-3.8*side,-.4*side)
	# A pose can be running on either foot. Use the actual skinned support foot
	# to keep the neutral sole just above the sampled walking plane.
	var low=1.
	for point in soles:
		var support=skel.get_bone_global_pose(point[0])*point[1]
		low=minf(low,support.y)
	ground_offset=.0025-low+jog*.024*pow(absf(a),4.)
	skel.position.y=ground_offset
	foot_margin=low+ground_offset
