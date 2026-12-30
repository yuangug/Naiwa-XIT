extends Node3D
# A fictional east–west field outside the surveyed footprint.
const CENTER=Vector3(55.,-7.55,2720.)
const HALF=560.
const WIDE=22.
const START=Vector3(-455.,-7.55,2720.)
const GATE=Vector3(-847.,-7.55,2720.)
const LAYER=16384
const EXITS=[-494.,-323.,-86.,86.,323.,494.]
var fixtures=[]
var decor
var pad_shader:ShaderMaterial
var lamps=[]
var sheets:ShaderMaterial
var bloom:ShaderMaterial
var lens:StandardMaterial3D

static func on_strip(point:Vector3,margin=0.):
	return absf(point.z-CENTER.z)<=WIDE-margin and absf(point.x-CENTER.x)<=HALF-margin

static func on_apron(point:Vector3):
	var p=point-CENTER
	if absf(p.x)<519. and p.z>55. and p.z<77.:return true
	if absf(p.x)<152. and p.z>=76. and p.z<115.:return true
	if p.z>21. and p.z<=56.:
		for x in EXITS:
			if absf(p.x-x)<11.:return true
	return false

func lights(mode):
	var value=[.84,1.24,1.12,2.9][mode]
	lens.emission_energy_multiplier=value
	bloom.set_shader_parameter("intensity",[.051,.318,.156,1.26][mode])
	sheets.set_shader_parameter("night",float(mode==3))
	pad_shader.set_shader_parameter("night",float(mode==3))
	decor.set_time(mode)

func block(location:Vector3,extent:Vector3,shader,solid):
	var base=MeshInstance3D.new()
	var surface=BoxMesh.new()
	surface.size=extent
	surface.material=shader
	base.mesh=surface
	base.position=location
	base.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)
	if solid:
		var static_base=StaticBody3D.new()
		static_base.collision_layer=1|32|8192
		static_base.collision_mask=0
		base.add_child(static_base)
		var collider=CollisionShape3D.new()
		var shape=BoxShape3D.new()
		shape.size=extent
		collider.shape=shape;static_base.add_child(collider)

func bulbs(x,z,tone:String,width=.283):
	lamps.append([Transform3D(Basis.from_scale(Vector3(width,.139,width)),Vector3(x,.077,z)),Color(tone)])

func build(w):
	name="Field_09_27";position=CENTER
	sheets=w.sh("airfield")
	sheets.set_shader_parameter("surf",w.lm[0].get_shader_parameter("asphalt"))
	sheets.set_shader_parameter("normal_map",w.lm[0].get_shader_parameter("roadn"))
	block(Vector3(0.,-.143,0.),Vector3(1120.,.286,52.),sheets,true)
	pad_shader=w.sh("taxi")
	pad_shader.set_shader_parameter("surf",w.lm[0].get_shader_parameter("asphalt"))
	pad_shader.set_shader_parameter("normal_map",w.lm[0].get_shader_parameter("roadn"))
	block(Vector3(0.,-.143,66.),Vector3(1044.,.286,24.),pad_shader,true)
	block(Vector3(0.,-.143,99.),Vector3(308.,.286,42.),pad_shader,true)
	for x in EXITS:
		block(Vector3(x,-.143,40.),Vector3(24.,.286,28.),pad_shader,true)
		for t in [-11.,11.]:
			bulbs(x+t,40.,"367fff",.314)
		bulbs(x,34.3,"5cde9b",.226)
		bulbs(x,48.3,"5cde9b",.226)
	for i in range(-25,26):
		var mx=i*20.
		bulbs(mx,66.,"61e4af",.192)
		if absf(mx)>157.:bulbs(mx,77.3,"488cff",.263)
		var present=true
		for x in EXITS:
			if absf(x-mx)<13.:present=false
		if present:bulbs(mx,54.7,"488cff",.263)
	decor=preload("res://code/field_decor.gd").new()
	add_child(decor)
	decor.build(self)
	for edge in [-1.,1.]:
		for i in range(-27,28):
			var x=i*20.
			if edge>0.:
				var link=false
				for exit_x in EXITS:
					if absf(exit_x-x)<12.:link=true
				if link:continue
			bulbs(x,edge*22.44,"ffa545" if absf(x)>421. else "e7f6ff",.347)
			bulbs(x,edge*25.31,"6092ff",.197)
		for j in range(-7,8):
			bulbs(edge*554.,j*2.83,"48ff94",.418)
			bulbs(edge*558.,j*2.83,"ff5138",.366)
		for k in range(1,9):
			var span=4 if k in [4,8] else 1
			for d in range(-span,span+1):
				bulbs(edge*(558.+k*15.),d*2.88,"ffdf9a",.473)
	for x in range(-420,421,15):bulbs(x,0.,"d3e8ff",.214)
	lens=StandardMaterial3D.new()
	lens.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lens.vertex_color_use_as_albedo=true
	lens.emission_enabled=true
	lens.emission=Color.WHITE
	lens.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	var bulb=SphereMesh.new()
	bulb.height=1.;bulb.radius=.5;bulb.radial_segments=8;bulb.rings=3;bulb.material=lens
	var cloud=MultiMesh.new()
	cloud.transform_format=MultiMesh.TRANSFORM_3D
	cloud.use_colors=true;cloud.mesh=bulb;cloud.instance_count=lamps.size()
	for i in lamps.size():
		cloud.set_instance_transform(i,lamps[i][0]);cloud.set_instance_color(i,lamps[i][1])
	var bank=MultiMeshInstance3D.new()
	bank.multimesh=cloud
	bank.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bank)
	bloom=w.sh("beacon")
	var quad=QuadMesh.new()
	quad.size=Vector2(1.,1.);quad.material=bloom
	var halos=MultiMesh.new()
	halos.transform_format=MultiMesh.TRANSFORM_3D;halos.use_colors=true;halos.mesh=quad
	halos.instance_count=lamps.size()
	for i in lamps.size():
		var bulb_pose=Transform3D(Basis.IDENTITY,lamps[i][0].origin+Vector3.UP*.069)
		halos.set_instance_transform(i,bulb_pose)
		halos.set_instance_color(i,lamps[i][1])
	var glow=MultiMeshInstance3D.new()
	glow.multimesh=halos;glow.extra_cull_margin=7.
	glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	lights(w.time_id)
