extends Node3D
# The same petal geometry in rest, ascent, attack and return.
const PETAL=preload("res://lotus_battle/porcelain.gdshader")
const Escapement=preload("res://lotus_battle/escapement.gd")
var crown=[]
const LEVELS=[12,12,12,12,9,6]
const R=[4.67,3.52,2.61,1.86,1.26,.74]
const PHASE=[.0,.155,.324,.498,.672,.807]
const SPEED=[.227,-.297,.369,-.453,.553,-.533]
const SURVEY=34.7*PI/180.
const UP=Vector3.UP
const X=Vector3.RIGHT
const F=Vector3.BACK
var petals=[]
var figures=[]
var hub:Node3D
var heart:MeshInstance3D
var light:OmniLight3D
var fillets=[]
var tilt:=Basis.IDENTITY
var center:=Vector3.ZERO
var reveal:=0.
var beat:=0.
var glow:=0.
var lift_extra=.0
class Part:
	var node:MeshInstance3D
	var id:int
	var layer:int
	var slot:int
	var bearing:float
	var radius:float
	var level:float
	var pitch:float
	var half_size:float
	var home:Transform3D
	var track=[]
	var strength=0.
	var fired=false
	var firing_count=0
	var last=Vector3.ZERO
	var direction=Vector3.UP
	var pose:Transform3D
	func fly(tr:Transform3D,blend:float,heat:float,trail:float):
		if blend>0.:pose=home.interpolate_with(tr,clampf(blend,0.,1.))
		strength=heat
		if trail>.012:
			if not fired:firing_count+=1
			fired=true
		else:fired=false
		last=pose.origin
		direction=pose.basis.y

class Buffer:
	var data:PackedByteArray
	var i=0
	func _init(name):
		var raw=FileAccess.get_file_as_bytes(name)
		data=raw.slice(4).decompress(raw.decode_u32(0),FileAccess.COMPRESSION_DEFLATE)
		assert(data.slice(0,4).get_string_from_ascii()=="LOT1")
		i=4
	func integer():
		i+=4
		return data.decode_u32(i-4)
	func number():
		i+=4
		return data.decode_float(i-4)
	func packed(template,n,stride):
		var header=var_to_bytes(template)
		header.encode_u32(4,n)
		header.append_array(data.slice(i,i+n*stride))
		i+=n*stride
		return bytes_to_var(header)
func configure():
	for k in 6:crown.append(Escapement.new())
	var rd=Buffer.new("res://lotus_battle/petals.dat")
	var n=rd.integer()
	var count=rd.integer()
	var surface=ShaderMaterial.new()
	surface.shader=PETAL
	for i in n:
		var v=rd.integer();var ix=rd.integer()
		var row=[rd.number(),rd.number(),rd.number(),rd.number()]
		var a=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=rd.packed(PackedVector3Array(),v,12)
		a[Mesh.ARRAY_NORMAL]=rd.packed(PackedVector3Array(),v,12)
		a[Mesh.ARRAY_TEX_UV]=rd.packed(PackedVector2Array(),v,8)
		a[Mesh.ARRAY_INDEX]=rd.packed(PackedInt32Array(),ix,4)
		var m=ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		m.surface_set_material(0,surface)
		row.append(m);figures.append(row)
	for i in count:
		var data=figures[rd.integer()]
		var p=Part.new()
		p.id=i
		p.layer=rd.integer()
		p.slot=rd.integer()
		p.bearing=rd.number()+PI*.5-SURVEY
		p.radius=data[0];p.level=data[1];p.pitch=data[2];p.half_size=data[3]*.5
		p.node=MeshInstance3D.new()
		p.node.name="Petal_%02d_%02d"%[p.layer+1,p.slot+1]
		p.node.mesh=data[4];p.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		add_child(p.node)
		petals.append(p)
	assert(petals.size()==63 and rd.i==rd.data.size())
	create_center()

static func jewel(hex:String,e:float,metal=.66):
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(hex);m.metallic=metal;m.roughness=.22
	m.emission_enabled=true;m.emission=Color(hex);m.emission_energy_multiplier=e
	return m
func create_center():
	hub=Node3D.new();add_child(hub)
	heart=MeshInstance3D.new()
	var ball=SphereMesh.new()
	ball.radius=.497;ball.height=1.023;ball.radial_segments=40;ball.rings=22
	ball.material=jewel("#ff991c",2.83,.46)
	heart.mesh=ball
	hub.add_child(heart)
	var brass=jewel("#ffba57",1.865)
	for i in 3:
		var piece=MeshInstance3D.new()
		var ring=TorusMesh.new()
		ring.outer_radius=.624+.089*i;ring.inner_radius=ring.outer_radius-(.052 if i==0 else .026)
		ring.rings=72;ring.ring_segments=9;ring.material=brass
		piece.mesh=ring
		hub.add_child(piece);fillets.append(piece)
	light=OmniLight3D.new();light.light_color=Color("#ffac4b");light.omni_range=8.2;light.shadow_enabled=false
	hub.add_child(light)

static func orient(path:Vector3,facing:Vector3,spin:=0.):
	var y=path.normalized()
	if y.length_squared()<.5:y=Vector3.UP
	var x=y.cross(facing)
	if x.length_squared()<.001:x=y.cross(Vector3.RIGHT)
	if x.length_squared()<.001:x=y.cross(Vector3.UP)
	x=x.normalized()
	return Basis(x,y,x.cross(y).normalized())*Basis(Vector3.UP,spin)
func arrange(clock:float,exposure:float,hurt:float,azimuth:=0.):
	beat=clock
	glow=hurt
	reveal=smoothstep(.49,2.55,clock)
	var flare=smoothstep(3.03,4.735,clock)
	var surge=smoothstep(2.03,3.25,clock)
	var recoil=1.-smoothstep(3.25,4.93,clock)
	var pull=smoothstep(1.49,1.98,clock)*(1.-smoothstep(2.04,2.77,clock))
	var acceleration=smoothstep(.7,2.75,clock)*(1.-smoothstep(3.4,5.,clock))
	var overshoot=sin(PI*flare)*.147
	var opening=smoothstep(3.059,3.776,clock)*(1.-smoothstep(4.261,5.088,clock))
	var gather=smoothstep(2.323,2.861,clock)*(1.-smoothstep(2.906,3.23,clock))
	for k in 6:crown[k].sample(clock,k,SPEED[k])
	center=UP*(.96+surge*(5.19+recoil*1.84+.145*sin(2.164*clock))-.19*pull+opening*.993-.29*gather-.118*Escapement.ringdown(clock-Escapement.CLOSE,41.,9.)-.14*Escapement.ringdown(clock-Escapement.SEAT[0],33.,9.))
	# Keep the spread outer crown clear of the water. Let the moving hub
	# descend only after the last radial arm has contracted.
	lift_extra=.651*smoothstep(2.64,3.641,clock)+2.464*smoothstep(3.738,5.021,clock)*(1.-smoothstep(5.068,5.484,clock))
	center.y+=lift_extra
	tilt=Basis(UP,azimuth)*Basis(X,1.277*flare+overshoot)
	hub.position=center+tilt*UP*(1.07+.159*flare)
	hub.scale=Vector3.ONE*(.44+.56*reveal)*(1.+.061*sin(beat*6.)+.157*exposure)
	hub.rotation=Vector3(1.24*flare,azimuth+beat*.768,.136*sin(beat))
	light.light_energy=reveal*(1.82+.58*sin(beat*5.)+exposure*3.28)
	heart.mesh.material.emission_energy_multiplier=lerpf(.13,3.83+exposure*4.3,reveal)
	for j in 3:fillets[j].rotation=Vector3(.24+.762*j,.634*clock+.9*j,(.18+.15*j)*clock+.83*j)
	for p in petals:
		var k=p.layer
		var offset=k*.065+.067*sin(p.bearing*3.)
		var o=smoothstep(2.96+offset,4.70+offset,clock)
		var drive=crown[k]
		var fan=drive.throw_out
		var spread=sin(o*PI)*(.324+.08*k)+.22*acceleration-.102*pull-(.629-.088*k)*gather
		spread+=fan*(2.377-.251*k+.139*sin(3.*p.bearing))+drive.offset
		var angle=p.bearing+drive.twist+.077*sin(clock*1.29+.56*k)*o
		var radial=Basis(UP,angle)
		var radius=lerpf(p.radius,R[k]+.112*sin(clock*2.4+k+angle*2.),o)+spread
		var high=lerpf(p.level-.96,PHASE[k]+.133*sin(angle*3.-clock*1.68),o)
		high+=drive.lift+fan*.437*sin(p.bearing*3.+clock*3.23)
		var point=center+tilt*(radial.z*radius+UP*high)
		var pitch=drive.pitch+lerpf(p.pitch-.126*pull,1.27-.149*k+.119*sin(2.18*clock+k),o)
		var roll=drive.spin+(.293*sin(.872*clock+k)+.169)*o
		var axes=tilt*radial*Basis(X,pitch)*Basis(UP,roll)
		p.home=Transform3D(axes,point)
		p.pose=p.home;p.strength=.609*drive.flash+fan*(.278+.174*cos(angle));p.last=p.pose.origin;p.direction=p.pose.basis.y
func turbine(at:Vector3,bank:Basis,spin:float,amount:float,pressure:float):
	if amount<=.0001:return
	center=center.lerp(at,amount)
	tilt=tilt.slerp(bank,amount)
	hub.position=hub.position.lerp(at+bank.y*.658,amount)
	hub.rotation.y+=spin*amount
	for p in petals:
		var i=p.layer
		var angle=p.bearing+(1. if i%2==0 else -1.)*(spin*(1.+.037*i)+.217*i)
		var dir=Basis(UP,angle)
		var radial=(3.017-.501*i)+.16*pressure
		var destination=at+bank*(dir.z*radial+UP*(.096*i-.153+.098*cos(3.*angle)))
		var axis=bank*dir*Basis(UP,.337 if i%2==0 else -.337)*Basis(X,1.49-.071*i)
		p.home=p.home.interpolate_with(Transform3D(axis,destination),amount)
		p.pose=p.home
# The attack, warning decals and collision follow p.pose exactly. Only narrow
# the mesh near the first-person lens so a passing wing cannot fill the screen.
var lens_count=0
func display(camera:Camera3D=null):
	var eye=Vector3.ZERO
	var focus=Vector3.ZERO
	if camera:
		eye=to_local(camera.global_position)
		focus=to_local(camera.global_position-camera.global_basis.z*2.24)
	lens_count=0
	for p in petals:
		var render_pose=p.pose
		var show_part=true
		if camera and eye.distance_squared_to(p.pose.origin)<33.:
			var offset=p.pose.basis.y*p.half_size*1.17
			var near=Geometry3D.get_closest_points_between_segments(eye,focus,p.pose.origin-offset,p.pose.origin+offset)
			var width=smoothstep(.23,1.875,near[0].distance_to(near[1]))
			if width<.999:
				lens_count+=1
				show_part=width>.038
				if show_part:
					render_pose.basis=Basis(p.pose.basis.x*width,p.pose.basis.y,p.pose.basis.z*width)
		if p.node.visible!=show_part:p.node.visible=show_part
		p.node.transform=render_pose
		p.node.set_instance_shader_parameter("state",Vector4(p.layer,reveal,p.strength,glow))
func clear():
	for p in petals:
		p.track.clear()
		p.strength=0.;p.fired=false;p.firing_count=0
