extends Node3D
# Pooled, reusable 3-D props for phase two, in the same pool frame as the core.
const Orb=preload("res://lotus_battle/orb.gd")
const Sigil=preload("res://lotus_battle/relic.gdshader")
const UP=Vector3.UP
const Z=Vector3.BACK
const X=Vector3.RIGHT
const HOT=Color(1.,.099,.009)
const AMBER=Color(1.,.551,.103)
const GOLD=Color(1.,.881,.464)
const JADE=Color(.039,1.,.836)
const VIOLET=Color(.748,.128,1.)
var fx
var sun
var b
var faces=[]
var doubles=[]
var shapes=[]
var strings
var shards
var crystals=[]
var coins=[]
var rings=[]
var glow
var mesh0
var used=0
var active=false
var is_wing=false
func ink(tint,emission,light,metal=.771):
	var mat=StandardMaterial3D.new()
	mat.albedo_color=tint
	mat.metallic=metal;mat.roughness=.282
	mat.emission_enabled=true;mat.emission=emission
	mat.emission_energy_multiplier=light
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat
func crystal():
	var p=sun.piece()
	for j in 6:
		var a=TAU*j/6.
		var b0=TAU*(j+1)/6.
		var u=Vector3(sin(a)*.461,.11,cos(a)*.461)
		var v=Vector3(sin(b0)*.461,.11,cos(b0)*.461)
		var n=Vector3(sin((a+b0)*.5),0.,cos((a+b0)*.5))
		sun.polygon(p,[u,UP*1.06,v],(n+UP*.48).normalized())
		sun.polygon(p,[v,-UP,u],(n-UP*.401).normalized())
	return sun.buildmesh(p)
func batch(mesh,material,count):
	var scatter=MultiMesh.new()
	scatter.transform_format=MultiMesh.TRANSFORM_3D
	scatter.mesh=mesh
	scatter.instance_count=count;scatter.visible_instance_count=0
	var obj=MultiMeshInstance3D.new();obj.multimesh=scatter
	obj.material_override=material
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.extra_cull_margin=36.
	add_child(obj)
	return scatter
func configure(ref):
	fx=ref.fx;sun=ref.sun;b=ref.b
	glow=ink(Color("#60d9cf"),JADE,.759,.428)
	mesh0=crystal()
	strings=batch(sun.torus(.138,.044,14),ink(Color("#dc9d62"),Color("#fb5c13"),.317),120)
	shards=batch(mesh0,ink(Color("#36435e"),Color("#ba5025"),.267),72)
	var q=QuadMesh.new();q.size=Vector2.ONE*2.
	for j in [0,1,2,3,4,4]:
		var mat=fx.make_shader(Sigil);mat.set_shader_parameter("glyph",j)
		faces.append(sun.node(q,mat,self))
	for i in 3:
		crystals.append(sun.node(mesh0,glow,self))
		coins.append(sun.node(sun.torus(.462,.038,28),ink(GOLD,AMBER,.985),self))
	for i in 2:
		var ghost=Orb.new()
		add_child(ghost);ghost.configure(fx)
		ghost.face_ink.set_shader_parameter("mimic",1.)
		doubles.append(ghost)
		var body=StaticBody3D.new()
		body.collision_layer=0;body.collision_mask=0
		body.set_meta("black_sun_false",i)
		var collider=CollisionShape3D.new()
		collider.shape=SphereShape3D.new()
		collider.shape.radius=1.54
		body.add_child(collider);add_child(body)
		shapes.append(body)
	reset()
func veil(i,p,axes,s,alpha,t,q,f):
	if alpha<.003 or s<.001:return
	var unit=faces[i]
	unit.transform=Transform3D(axes.scaled(Vector3.ONE*s),p)
	unit.material_override.set_shader_parameter("source",Vector4(t,alpha,q,f))
	unit.show()
func clean_draw():
	for item in faces:item.hide()
	for c in crystals:c.hide()
	for c in coins:c.hide()
	strings.visible_instance_count=0;used=0
	shards.visible_instance_count=0
func hide_twins():
	active=false
	for copy in doubles:copy.shut()
	for c in shapes:c.collision_layer=0
func reset():
	clean_draw();hide_twins();wing(false)
	sun.face_ink.set_shader_parameter("eyelid",1.)
	sun.face_ink.set_shader_parameter("eclipse",.0)
func wing(on):
	if on==is_wing:return
	is_wing=on
	if b.hero.vehicles.size()>=4:
		b.hero.vehicles[3].visible=on
func twins(m):
	if m.index!=5 or b.ended:
		if active:hide_twins()
		return
	active=true
	var k=m.split
	var slot=0
	for j in 3:
		if j==m.real:continue
		var p=m.slot_position(j)
		var part=doubles[slot]
		var shape=shapes[slot]
		shape.position=p
		shape.collision_layer=2 if m.picking() else 0
		if k<.01:part.shut()
		else:
			var hurt=exp(-maxf(0.,m.time-m.bad_at[slot])*10.693)
			part.pose(m.e.age,p,m.base-.148*(j-1.),k*.634,.386,hurt,.0,.0,.0,Vector3(-m.time*.271,.0,.0))
		slot+=1
func tether(start,end,t,a,slack,break_t,seed0):
	if a<.005:return
	var span=end-start
	# The fade starts before the chain begins to extend. Root and tip coincide then.
	if not span.is_finite() or span.length_squared()<.000004:return
	var dir=span.normalized()
	var side=(UP if absf(dir.y)<.99995 else X).cross(dir).normalized()
	var normal=dir.cross(side).normalized()
	var n=clampi(int(ceil(span.length()/.383)),7,30)
	for i in n:
		var u=(float(i)+.5)/n
		var point=start.lerp(end,u)
		point+=sin(PI*u)*(-UP*.746*slack+side*.254*sin(9.*u+t*4.+seed0)*slack)
		var twist=(PI*.5)*(i%2)+t*.729+seed0
		var axes=Basis(dir,twist)*Basis(dir,normal,side)
		var scale0=Vector3(maxf(.191,span.length()/float(n)/.221),1.,1.)
		if break_t>.0:
			var blast=side*cos(i*9.77)*3.7+UP*(4.3+sin(1.899*i)*2.74)+dir*((u-.5)*11.)
			point+=blast*break_t-UP*(8.24*break_t*break_t)
			axes=axes.rotated(normal,(i%5+1)*break_t*3.443)
		var mat=Basis(axes.x*scale0.x,axes.y,axes.z)
		strings.set_instance_transform(used,Transform3D(mat.scaled(Vector3.ONE*a),point))
		used+=1
		if i%3==0:fx.flare(point,.284,AMBER,.413*a)
	strings.visible_instance_count=used
func jewel(j,spot,t,on):
	if on<=.003:return
	var rot=Basis(UP,t*2.+j*.823)*Basis(X,.13*sin(3.48*t))
	var n=crystals[j]
	n.transform=Transform3D(rot.scaled(Vector3.ONE*(.665*on)),spot)
	n.show()
	var belt=coins[j]
	belt.transform=Transform3D((rot*Basis(X,.627*sin(j+t*2.136))).scaled(Vector3.ONE*on),spot)
	belt.show()
	fx.flare(spot,.985,JADE,.842*on,1.577)
	fx.flare(spot,2.,GOLD,.538*on,.084)
	fx.arc(Vector3(spot.x,.222,spot.z),X,Z,.872,t*2.,TAU,.106,JADE,on,31,false)
	var tail=[]
	for k in 11:
		var v=float(k)/10.
		tail.append(spot+UP*(.271+v*.857)+X*(.188*sin(t*7.+v*5.22)*v))
	fx.ribbon(tail,.46,JADE,on)
	for j0 in 9:
		var a=j0*2.4+t
		var y=fposmod(.623*j0+t,1.)
		fx.flare(spot+Vector3(.449*cos(a),1.247*y-.3,.449*sin(a)),.136,GOLD,on*sin(PI*y))
func fragments(origin,axes,dt,energy):
	if dt<.0 or dt>1.467 or axes.z.length_squared()<.000004:return
	var spin=axes.z.normalized()
	var fade=(1.-smoothstep(.593,1.386,dt))*energy
	shards.visible_instance_count=42
	for j in 42:
		var a=.392699*(j%16)+.036*sin(53.*j)
		var n=axes*Vector3(sin(a),cos(a),.32+.195*sin(14.*j))
		var vel=n*(2.71+2.133*absf(sin(j)))+UP*3.19
		var p=origin+n*(.821+1.866*sin(j+1.223)*sin(j+1.223))+vel*dt-UP*8.289*dt*dt
		var m=Basis(spin,a+3.*dt)*axes*Basis(X,4.174*dt+j)
		shards.set_instance_transform(j,Transform3D(m.scaled(Vector3.ONE*.44*fade),p))
		if j%3==0:fx.flare(p,.677,JADE,fade)
func stones(o,angle,t,f,orbit):
	if f<=.001:return
	shards.visible_instance_count=68
	for j in 68:
		var u=fposmod(j*.755+t*(.34+.097*cos(11.*j)),1.)
		var a=2.39996*j+angle+t*.44+u*u*2.84
		var speed=1.-smoothstep(.734,.995,u)
		var rad=lerpf(11.476,2.43,u) if orbit else 3.44+2.46*sin(a*.972)
		var p=o+Vector3(sin(a)*rad,lerpf(-o.y+.245,.629,u*u),cos(a)*rad)
		if not orbit:
			p.y=.32+5.932*u
		var scale0=f*speed*(.077+.21*absf(sin(j*14.77)))
		var m=Basis(UP,a)*Basis(X,3.69*t+1.27*j)
		shards.set_instance_transform(j,Transform3D(m.scaled(Vector3.ONE*scale0),p))
		if j%4==0:fx.flare(p,scale0*2.68,AMBER,scale0*2.)
