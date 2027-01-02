extends Node3D
# The sphere is a real set of curved, bevel-edged stone plates. Gaps expose
# a continuous molten body. Its gilded armillary and iris move independently.
const CRUST=preload("res://lotus_battle/cinder.gdshader")
const CAP_DEPTH=2.575
const CAP_RADIUS=1.334
const EYE=preload("res://lotus_battle/sun_eye.gdshader")
const AURA=preload("res://lotus_battle/corona.gdshader")
const X=Vector3.RIGHT
const UP=Vector3.UP
const Z=Vector3.BACK
const GOLD=Color(1.,.406,.061)
const FIRE=Color(1.,.056,.008)
const DUST=Color(1.,.725,.241)
const COOL=Color(.131,.891,1.)
var shell=Node3D.new()
var axis=Node3D.new()
var rim=Node3D.new()
var pupil=Node3D.new()
var plates=[]
var guards=[]
var rings=[]
var glyphs=[]
var paints=[]
var samples=[]
var sun
var lamp
var face
var glow
var face_ink
var fire_ink
var fx
var center=UP*6.1
var tilt=Basis(X,1.78)
var disc
var ink=0.
var azimuth=0.
var facing=Basis.IDENTITY
var size_value=.0
var seed_pose=Vector3.ZERO
var talismans
var sparks=[]
var satellites=[]
var masks=[]
var texts=[]
var embers
var ground_heat
var health=1.
func node(mesh,paint,parent):
	var n=MeshInstance3D.new()
	n.mesh=mesh;n.material_override=paint
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n
func shader(program):
	var a=ShaderMaterial.new();a.shader=program
	return a
func sphere(r,segments=32):
	var m=SphereMesh.new()
	m.radius=r;m.height=r*2.;m.radial_segments=segments;m.rings=segments/2
	return m
func torus(r,w,steps=92):
	var m=TorusMesh.new()
	m.inner_radius=r-w;m.outer_radius=r+w;m.rings=steps;m.ring_segments=10
	return m
func piece():
	return [PackedVector3Array(),PackedVector3Array(),PackedVector2Array()]
func vertex(p,v,n,t):
	p[0].append(v);p[1].append(n);p[2].append(t)
func polygon(p,ls,normal):
	for i in range(1,ls.size()-1):
		for j in [0,i,i+1]:
			vertex(p,ls[j],normal,Vector2(.25 if j<2 else .0,j/4.))
func buildmesh(p):
	var arr=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=p[0];arr[Mesh.ARRAY_NORMAL]=p[1];arr[Mesh.ARRAY_TEX_UV]=p[2]
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return m
func plate(a:Vector3,b:Vector3,c:Vector3):
	var p=piece()
	var center0=(a+b+c).normalized()
	var links=[a,b,c,a]
	# Three edge samples per side, two bevel strips and a curved cap.
	var ring=[.995,.965,.918,.64,.32,.0]
	var radii=[2.081,2.336,2.387,2.393,2.396,2.397]
	var weights=[.0,.011,.19,.51,.78,1.]
	var r=[]
	for idx in ring.size():
		var poly=[]
		for j in 12:
			var side=floori(j/4.)
			var a0=links[side].slerp(links[side+1],(j%4)*.25)
			var normal=center0.lerp(a0,ring[idx]).normalized()
			var n=normal if idx>=2 else ((a0-center0).normalized()*.7+.28*normal).normalized()
			poly.append([normal*radii[idx],n,Vector2(weights[idx],sin(plates.size()))])
		r.append(poly)
	for j in 12:
		var k=(j+1)%12
		for i in range(1,ring.size()):
			var tri=[r[i-1][j],r[i-1][k],r[i][j]]
			if i!=ring.size()-1:tri.append_array([r[i][j],r[i-1][k],r[i][k]])
			for v in tri:vertex(p,v[0],v[1],v[2])
	var n=node(buildmesh(p),paints[0],shell)
	plates.append([n,center0,center0.cross(UP if absf(center0.y)<.97 else Z).normalized()])
func armor():
	var g=(1.+sqrt(5.))*.5
	var pts=[Vector3(-1,g,0),Vector3(1,g,0),Vector3(-1,-g,0),Vector3(1,-g,0),Vector3(0,-1,g),Vector3(0,1,g),Vector3(0,-1,-g),Vector3(0,1,-g),Vector3(g,0,-1),Vector3(g,0,1),Vector3(-g,0,-1),Vector3(-g,0,1)]
	var tris=[[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	for t in tris:
		var a=pts[t[0]].normalized();var b=pts[t[1]].normalized();var c=pts[t[2]].normalized()
		var d=(a+b).normalized();var e=(b+c).normalized();var f=(c+a).normalized()
		plate(a,d,f);plate(b,e,d);plate(c,f,e);plate(d,e,f)
func crescent():
	var p=piece()
	var past
	for j in 17:
		var t=j/16.
		var angle=.57*t+.36*t*t
		var r=2.81+.81*t+1.85*t*t
		var w=.011+.55*pow(sin(PI*t),.84)*(1.31-t)
		var rise=.047+.331*sin(PI*t)
		var arm=Basis(Z,-angle)
		var root=arm.y*r+Z*(.3+.45*t)
		var lane=[root-arm.x*w,root+Z*rise,root+arm.x*w,root-Z*rise*.45]
		if j>0:
			for i in 4:
				var k=(i+1)%4
				var n=(lane[i]-past[i]).cross(past[k]-past[i]).normalized()
				var values=[past[i],past[k],lane[i],lane[i],past[k],lane[k]]
				for v in values:
					var x=.0 if v in [lane[1],past[1]] else .76
					vertex(p,v,n,Vector2(x,t))
		past=lane
	return buildmesh(p)
func seal_bar(p,center0:Vector3,b:Basis,half:Vector3):
	for i in 3:
		var dx=b[(i+1)%3]*half[(i+1)%3]
		var dy=b[(i+2)%3]*half[(i+2)%3]
		for d in [-1,1]:
			var pos=center0+b[i]*half[i]*d
			polygon(p,[pos-dx-dy,pos-dx+dy,pos+dx+dy,pos+dx-dy],b[i]*d)
func trigrams():
	var p=piece()
	for j in 8:
		var b=Basis(Z,j*TAU/8.)
		for i in 3:
			var place=b.y*(4.06+.176*i)
			if j&(1<<i):seal_bar(p,place,b,Vector3(.46,.056,.043))
			else:
				for k in [-1,1]:seal_bar(p,place+b.x*.279*k,b,Vector3(.184,.056,.043))
		for k in [-1,1]:
			seal_bar(p,b.y*4.223+b.x*.598*k,b,Vector3(.021,.256,.033))
	return buildmesh(p)
# The generator writes the exact same ArrayMesh surfaces as subresources.
# Geometry is immutable. Transform, material and attack state stay instance-local.
static func fixed_parts():
	var path="res://lotus_battle/drive.res"
	if ResourceLoader.exists(path):return load(path)
	return null
var mechanism:Resource
func configure(effects):
	fx=effects
	add_child(axis);axis.add_child(shell);axis.add_child(pupil);axis.add_child(rim)
	for kind in 4:
		var m=shader(CRUST);m.set_shader_parameter("kind",kind)
		paints.append(m)
	face_ink=shader(EYE);fire_ink=shader(AURA)
	sun=node(sphere(2.312,72),paints[1],axis)
	mechanism=fixed_parts()
	if mechanism:
		for row in mechanism.get_meta("plates"):
			plates.append([node(row[0],paints[0],shell),row[1],row[2]])
	else:armor()
	face=node(sphere(1.,64),face_ink,pupil)
	var ornaments=mechanism.get_meta("ornaments") if mechanism else []
	if mechanism:face.mesh=ornaments[0]
	else:
		# Project the lens as a convex cap. Its UV is local to the aperture.
		var p=piece()
		var prev=[]
		for i in 11:
			var row=[]
			for j in 97:
				var angle=j*TAU/96.
				var v=Vector2(cos(angle),sin(angle))*float(i)*.1
				var local=Vector3(v.x*CAP_RADIUS,v.y*CAP_RADIUS,sqrt(CAP_DEPTH*CAP_DEPTH-v.length_squared()*CAP_RADIUS*CAP_RADIUS))
				row.append([local,local.normalized(),Vector2(.5+.5*v.x,.5-.5*v.y)])
				if i>0 and j>0:
					for item in [prev[j-1],row[j-1],prev[j],row[j-1],row[j],prev[j]]:vertex(p,item[0],item[1],item[2])
			prev=row
		face.mesh=buildmesh(p)
	for k in 2:
		var gold=node(torus(1.32-.17*k,.048-.028*k),paints[2],pupil)
		gold.position.z=2.208+.08*k;gold.rotation.x=PI*.5
	for i in 3:
		var n=node(torus([2.669,2.867,3.156][i],[.067,.032,.044][i]),paints[2],axis)
		rings.append(n)
	var blade=ornaments[1] if mechanism else crescent()
	for i in 12:guards.append(node(blade,paints[3],rim))
	talismans=node(ornaments[2] if mechanism else trigrams(),paints[2],axis)
	var plate0=QuadMesh.new();plate0.size=Vector2.ONE*14.21
	glow=node(plate0,fire_ink,axis);glow.position.z=-1.61
	for k in 2:
		var belt=node(torus(4.57 if k else 3.837,.041 if k else .065),paints[2],axis)
		belt.position.z=-1.529;belt.rotation.x=PI*.5
	lamp=fx.make_light(Color("#ff4715"),13.41)
	ground_heat=fx.make_light(Color("#fd651f"),7.829)
	# Pooled thrown cores and small broken hulls, shared by all eight skills.
	var bullet=sphere(1.,24)
	for j in 26:
		var n=node(bullet,paints[1 if j<19 else 0],self)
		n.hide();satellites.append(n)
	shut()
func shut():
	hide()
	axis.hide()
	if lamp:lamp.light_energy=.0
	if ground_heat:ground_heat.light_energy=.0
	clear_shots()
func clear_shots():
	for n in satellites:n.visible=false
func core(j,pos,r,light=.71):
	if r<=.003:return
	var s=satellites[j]
	s.visible=true;s.position=pos;s.scale=Vector3.ONE*r
	fx.flare(pos+(.44*r)*(fx.eye-pos).normalized(),r*2.84,GOLD,light)
func pose(t,where,angle,size0,charge,wound,breach,release,shatter,mode):
	show()
	axis.visible=size0>.005
	center=where
	azimuth=angle
	var roll=.085*sin(t*1.93)+mode.z
	facing=Basis(UP,angle)*Basis(X,.134+mode.y)*Basis(Z,roll)
	tilt=facing*Basis(X,PI*.5)
	size_value=size0
	var f=charge
	ink=breach
	axis.transform=Transform3D(facing.scaled(Vector3.ONE*maxf(.001,size0)),center)
	for s in paints:
		s.set_shader_parameter("seconds",t)
		s.set_shader_parameter("fissure",f)
		s.set_shader_parameter("wound",wound)
		s.set_shader_parameter("death",release)
	var blink=1.-exp(-pow(absf(fposmod(t+1.68,4.926)-2.06)/.103,2.))
	face_ink.set_shader_parameter("seconds",t)
	face_ink.set_shader_parameter("blink",clampf((.88+.12*blink)*blink*(1.-wound*.33)+f*.51+breach*.6,.05,1.))
	face_ink.set_shader_parameter("burn",charge+.33*breach)
	face_ink.set_shader_parameter("hurt",wound)
	face_ink.set_shader_parameter("release",release)
	fire_ink.set_shader_parameter("seconds",t)
	fire_ink.set_shader_parameter("power",.78+charge*.22)
	fire_ink.set_shader_parameter("charge",charge)
	fire_ink.set_shader_parameter("fracture",breach)
	shell.rotation=Vector3(t*.091,t*.254+.133*sin(t),t*.153)
	for j in plates.size():
		var p=plates[j]
		var face_dir=(shell.basis*p[1]).z
		var spread=(.019+.059*f+.044*wound+.011*sin(2.94*t+j*.632))*(1.-smoothstep(.54,.95,face_dir))
		var split=(1.-smoothstep(.41,.924,face_dir))
		spread+=.474*split*breach+shatter*(1.55+2.48*absf(sin(j*2.994)))
		var spin=shatter*2.59+.127*breach*split
		p[0].transform=Transform3D(Basis(p[2],spin).scaled(Vector3.ONE*(1.-shatter*.37)),p[1]*spread)
	pupil.position.z=.067+.294*breach
	for i in 3:
		rings[i].basis=Basis(Z,t*(.36+.281*i)+i*2.094)*Basis(X,1.1+.17*sin(t*1.4+i*1.7)+mode.x*.84)
	rim.position.z=-2.03
	talismans.position.z=-1.461
	talismans.rotation.z=-.31*t+mode.x*.604
	for i in guards.size():
		var offset=(i%2)*.15
		var theta=TAU*i/12.-.88+t*.236+mode.x
		var b=Basis(Z,theta)
		var spread=(.11*sin(t*3.+i)+.149+charge*.442+breach*.237)
		var v=b.y*spread+Z*(.131*sin(t*3.+i*1.23)-offset)
		guards[i].transform=Transform3D(b*Basis(X,offset-.071+sin(t*1.47)*.142+charge*.185)*Basis(Z,-.067*f),v)
	lamp.position=center+facing.z*1.04
	lamp.light_energy=size0*(4.3+f*5.9+1.96*wound)*(1.-release)
	ground_heat.position=Vector3(center.x,1.024,center.z)
	ground_heat.light_energy=size0*(2.046+2.41*charge)*(1.-release)
	lamp.light_color=Color("#ff4614").lerp(Color("#ffb348"),breach)
func traces(t,charge,alpha):
	if alpha<.004:return
	var x=facing.x;var y=facing.y;var z=facing.z
	var scale0=size_value
	var front=center+z*2.596*scale0
	for d in [-1.,1.]:
		var corner=front+x*d*1.15*scale0
		fx.flare(corner,scale0*(.58+charge),GOLD,alpha*(.35+.364*charge),.121)
		fx.flare(corner,scale0*(.91+.4*charge),FIRE,alpha*(.217+.375*charge),.043)
	for j in 3:
		var ring=rings[j].global_basis
		var a=inverse_world(ring.x).normalized()
		var b=inverse_world(ring.z).normalized()
		var theta=t*1.71+j*TAU/3.
		var r=scale0*(2.66+.24*j)
		fx.arc(center,a,b,r+.077,theta,1.529,.086,DUST,alpha*.527,27)
		fx.flare(center+(a*cos(theta+1.529)+b*sin(theta+1.529))*(r+.077),.49,DUST,alpha*.87)
	for j in 12:
		var offset=guards[j].transform*(Basis(Z,-.93).y*5.47+Z*.3)+rim.position
		var top=center+facing*offset*scale0
		var side=(top-center).cross(z).normalized()
		fx.flare(top,.225+.253*charge,GOLD,alpha*.89)
		var tail=[]
		for i in 8:
			var age=(7.-i)/7.
			var diff=side*age*(1.36+.386*charge)+UP*age*age*(.981+.31*cos(11.1*t+j))+x*age*.148*cos(t*7.+age*4.+j*5.12)
			tail.append(top+diff*scale0)
		fx.ribbon(tail,.138+.066*charge,FIRE,alpha*.74)
		fx.ribbon(tail,.046+.027*charge,GOLD,alpha*.87)
	for i in 89:
		var phi=2.399963*i+.126*t
		var k=fposmod(i*.793+t*(.29+.085*sin(i)),1.)
		var p=center+(x*cos(phi)+y*sin(phi))*(2.021+k*2.713)*scale0
		p+=UP*(k*k*2.27)+z*(sin(i*17.81)*1.87-.44)
		var co=FIRE if i%3==0 else GOLD
		fx.flare(p,.047+.088*absf(sin(i*.268)),co,sin(k*PI)*alpha,1.76)
		if i%3==0:fx.ray(p,p+UP*(.26+.41*k),.042,co,.67*alpha*sin(k*PI))
func inverse_world(d):return global_basis.inverse()*d
