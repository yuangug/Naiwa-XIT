extends Node3D
# Six flanged escapements and 63 telescopic pivots. Distances are local to the
# flower. Teeth, bronze shoulders and the inlaid enamel ride a single mesh.
const Spring=preload("res://lotus_battle/escapement.gd")
const UP=Vector3.UP
const GOLD=Color("#d48636")
const BRASS=Color("#f9c779")
const DEEP=Color("#543b29")
const SKY=Color("#87f7ef")
const ENAMEL=Color("#164955")
const RADII=[3.43,2.72,2.038,1.462,.958,.567]
var garden
var wheels=[]
var sleeves:MultiMesh
var shafts:MultiMesh
var pins:MultiMesh
var marks:MultiMesh
var band:SurfaceTool
static func polish(tint:Color,heat:float,metal:float):
	var m=StandardMaterial3D.new()
	m.albedo_color=tint;m.roughness=.285;m.metallic=metal
	m.emission_enabled=true;m.emission=tint;m.emission_energy_multiplier=heat
	return m
func batch(mesh:Mesh,count:int):
	var parts=MultiMesh.new()
	parts.transform_format=MultiMesh.TRANSFORM_3D
	parts.mesh=mesh;parts.instance_count=count
	var inst=MultiMeshInstance3D.new()
	inst.multimesh=parts;inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb=AABB(Vector3(-9.,-4.,-9.),Vector3(18.,9.,18.))
	add_child(inst)
	return parts
func barrel(n,tint,heat,metal):
	var cyl=CylinderMesh.new()
	cyl.top_radius=.475;cyl.bottom_radius=.5;cyl.height=1.
	cyl.radial_segments=n;cyl.rings=1;cyl.material=polish(tint,heat,metal)
	return batch(cyl,63)
func wall(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color):
	var n=(b-a).cross(c-a).normalized()
	band.set_color(tint);band.set_normal(n)
	for p in [a,c,b,c,a,d]:band.add_vertex(p)
func ring(k:int,m):
	var r=RADII[k]
	var w=.123-.009*k
	var n=garden.LEVELS[k]*(4 if k<3 else 3)
	band=SurfaceTool.new()
	band.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Low profile gear, chamfered edge, dark sockets and timing marks.
	var shift=TAU/n
	for j in n:
		var base=j*shift
		for l in 4:
			var side=[0.,.392,.502,.852,1.]
			var rise=[0.,0.,.613,.613,.0]
			var a=base+shift*side[l];var b=base+shift*side[l+1]
			var p=Vector3(sin(a),0,cos(a));var q=Vector3(sin(b),0,cos(b))
			var lip=r+w*(1.+rise[l])
			var tip=r+w*(1.+rise[l+1])
			var light=BRASS if l==2 else GOLD
			wall(p*lip-UP*w*.7,q*tip-UP*w*.7,q*tip+UP*w*.55,p*lip+UP*w*.55,DEEP if l==0 else GOLD)
			wall(p*lip+UP*w*.55,q*tip+UP*w*.55,q*(tip-w*.175)+UP*w*.73,p*(lip-w*.175)+UP*w*.73,BRASS)
			wall(p*(lip-w*.175)+UP*w*.73,q*(tip-w*.175)+UP*w*.73,q*r+UP*w*.73,p*r+UP*w*.73,light)
			var inlay=(SKY if k%2 else BRASS) if (l==2 and j%2==0) else ENAMEL
			wall(p*r+UP*w*.73,q*r+UP*w*.73,q*(r-w*.69)+UP*w*.73,p*(r-w*.69)+UP*w*.73,inlay)
			wall(p*(r-w*.69)+UP*w*.73,q*(r-w*.69)+UP*w*.73,q*(r-w)+UP*w*.73,p*(r-w)+UP*w*.73,BRASS)
			wall(p*(r-w)+UP*w*.73,q*(r-w)+UP*w*.73,q*(r-w)-UP*w*.7,p*(r-w)-UP*w*.7,DEEP)
			wall(p*(r-w)-UP*w*.7,q*(r-w)-UP*w*.7,q*tip-UP*w*.7,p*lip-UP*w*.7,GOLD)
	band.set_material(m)
	var mi=MeshInstance3D.new()
	mi.mesh=band.commit();mi.name="Escapement_%d"%(k+1)
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi);wheels.append(mi)
var mesh_library:Resource
func configure(flower):
	garden=flower
	var m=polish(Color.WHITE,.241,.665)
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true;m.emission_enabled=false
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	var data=preload("res://lotus_battle/orb.gd").fixed_parts()
	mesh_library=data
	if data:
		for mesh in data.get_meta("wheels"):
			var mi=MeshInstance3D.new()
			mi.mesh=mesh
			mi.material_override=m
			mi.name="Escapement_%d"%(wheels.size()+1)
			mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi);wheels.append(mi)
	else:
		for k in 6:ring(k,m)
	band=null
	sleeves=barrel(10,Color("#4c5251"),.13,.813)
	shafts=barrel(10,BRASS,.23,.712)
	pins=barrel(12,GOLD,.162,.683)
	marks=barrel(10,Color("#ffe097"),1.2,.25)
	hide()
static func rod(a:Vector3,b:Vector3,across:Vector3,d:float):
	var line=b-a
	var v=line.normalized()
	if line.length_squared()<.00001:return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.002),b)
	return Transform3D(Basis(across*d,line,across.cross(v)*d),(a+b)*.5)
func pose(t:float):
	if t<.096 or t>=6.008:
		if visible:hide()
		return
	show()
	transform=Transform3D(garden.tilt,garden.center)
	var inv=garden.tilt.transposed()
	var up=smoothstep(.082,.46,t)
	var phase=smoothstep(2.95,3.618,t)
	var stow=smoothstep(5.412,6.008,t)
	var opening=up*(1.-stow)
	for k in 6:
		var act=garden.crown[k]
		var r=lerpf([2.251,1.801,1.393,.938,.633,.285][k],RADII[k],phase)
		r=maxf(.038,r*opening+.089*act.throw_out+.1*act.kick)
		var size=r/RADII[k]
		var bearing=garden.petals[Spring.START[k]].bearing+act.twist
		var level=-.381+.168*k+act.lift*.33-.072*phase
		var rot=Basis(UP,bearing)
		var origin=UP*level
		wheels[k].transform=Transform3D(rot.scaled(Vector3.ONE*size),origin)
		var d=(1.-.069*k)*opening
		for i in range(Spring.START[k],Spring.START[k]+garden.LEVELS[k]):
			var p=garden.petals[i]
			var aim=inv*(p.pose.origin-garden.center)
			var radial=Vector3(aim.x,0.,aim.z).normalized()
			if radial.length_squared()<.6:radial=rot.z
			var normal=UP.cross(radial).normalized()
			var start=origin+radial*r
			var mount=(aim-UP*.153-radial*(.46-.047*k))*opening
			var middle=start.lerp(mount,.48+.142*act.seat)
			sleeves.set_instance_transform(i,rod(start,middle,normal,.162*d))
			shafts.set_instance_transform(i,rod(middle,mount,normal,.088*d))
			var pin_axis=Basis(radial,normal,UP)
			pins.set_instance_transform(i,Transform3D(pin_axis.scaled_local(Vector3(.243,.384,.243)*d),mount))
			var mark=mount+UP*.108*d
			marks.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3(.105,.056,.105)*d),mark))
