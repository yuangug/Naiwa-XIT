extends Node3D
# Two spiral streams rise from the actual pond. The cylindrical ward and
# movement limit use the same radius supplied by the encounter.
const WARD=preload("res://lotus_battle/ward.gdshader")
const SIGN=preload("res://lotus_battle/taiji.gdshader")
const STREAM=preload("res://lotus_battle/plume.gdshader")
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
var wall:MeshInstance3D
var water:MeshInstance3D
var sky:MeshInstance3D
var streams=[]
var impact_age=100.
var impact_at=Vector2.UP
var fx
var radius=0.
var raised=0.
func addshape(obj,program):
	var node=MeshInstance3D.new()
	var mat=ShaderMaterial.new()
	mat.shader=program
	node.mesh=obj;node.material_override=mat;node.extra_cull_margin=14.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
func tube():
	var m=CylinderMesh.new()
	m.radial_segments=144;m.rings=20;m.top_radius=1.;m.bottom_radius=1.;m.height=1.
	m.cap_top=false;m.cap_bottom=false
	return m
func configure(effects,r):
	fx=effects;radius=r
	var q=QuadMesh.new()
	q.size=Vector2.ONE*2.
	water=addshape(q,SIGN)
	sky=addshape(q,SIGN)
	sky.material_override.set_shader_parameter("halo",true)
	wall=addshape(tube(),WARD)
	wall.scale=Vector3(r,9.64,r);wall.position.y=-.235
	for i in 2:
		var jet=addshape(tube(),STREAM)
		jet.material_override.set_shader_parameter("ink",float(i))
		streams.append(jet)
	reset()
func heat(amount):
	for n in [wall,water,sky]:n.material_override.set_shader_parameter("inferno",amount)
func reset():
	heat(.0)
	for m in [wall,sky,water,streams[0],streams[1]]:m.hide()
	impact_age=100.;raised=0.
func rebound(here):
	impact_at=Vector2(here.x,here.z).normalized();impact_age=0.
func sign_at(node,p:Vector3,face:Basis,r:float,t:float,opacity:float,lash:float):
	node.visible=opacity>.005
	if not node.visible:return
	node.transform=Transform3D(Basis(face.x*r,face.y*r,face.z),p)
	var mat=node.material_override
	mat.set_shader_parameter("theta",t);mat.set_shader_parameter("age",fx.time)
	mat.set_shader_parameter("power",opacity);mat.set_shader_parameter("wave",lash)
func rise(t:float,top:float):
	var rush=smoothstep(1.68,2.33,t)*(1.-smoothstep(2.62,4.3,t))
	var draw=smoothstep(.1,1.71,t)*(1.-smoothstep(2.02,2.74,t))
	var opacity=smoothstep(.4,1.62,t)*(1.-smoothstep(2.7,4.19,t))
	var height=1.+draw*2.11+rush*9.32
	for j in 2:
		var s=streams[j]
		s.visible=opacity>.005
		if not s.visible:continue
		var r=.36+.355*draw+.76*rush
		s.scale=Vector3(r,height,r)
		s.position.y=.36
		s.material_override.set_shader_parameter("distance0",(4.08-1.144*rush-.81*draw)/r)
		s.material_override.set_shader_parameter("power",opacity)
		s.material_override.set_shader_parameter("clock",t)
	if opacity<=.0:return
	for n in 8:
		var tint=[fx.ICE,fx.GOLD,fx.PEARL,fx.ICE][n%4]
		var line=[]
		for k in 34:
			var q=k/33.
			var a=TAU*n/8.+q*4.32-t*3.89
			var rad=3.74+.45*sin(n+q*4.81)-sin(PI*q)*1.29*draw
			line.append(Vector3(cos(a)*rad,.64+q*height*.846,sin(a)*rad))
		fx.ribbon(line,.042+.073*rush,tint,opacity*.74)
	for n in 96:
		var a=2.3999*n-t*1.26
		var y=fposmod(n*.23137+.55*t,1.)
		var r=4.38-.8*y+.48*sin(n)
		var spot=Vector3(cos(a)*r,.48+y*height,sin(a)*r)
		fx.ray(spot-UP*(.28+.53*rush),spot,.029,fx.PEARL if n%3 else fx.GOLD,opacity*.693*sin(y*PI))
	var age=t-2.06
	if age>.0 and age<1.84:
		var k=age/1.84
		var o=UP*(.35+.46*sin(PI*k))
		fx.arc(o,X,Z,2.+18.*(1.-pow(1.-k,2.)),0.,TAU,.245*(1.-k)+.046,fx.PEARL,1.-k,108,false)
		fx.arc(o+UP*.01,X,Z,1.76+17.3*(1.-pow(1.-k,2.)),0.,TAU,.086,fx.GOLD,1.-k,108,false)
		fx.flare(UP*top,8.4,fx.PEARL,.59*pow(1.-k,3.),1.41)
func paint(t:float,dt:float,garden,modal,fall:float):
	impact_age+=dt
	var rush=smoothstep(1.14,2.42,t)*(1.-smoothstep(2.72,4.86,t))
	var f=smoothstep(.05,1.12,t)*(1.-fall)
	var submerge=1.-smoothstep(2.47,5.47,t)
	var strength=maxf(submerge,modal)
	sign_at(water,UP*.857,Basis(X,-PI*.5),4.92+1.17*f,t*.45+smoothstep(.2,3.76,t)*5.1,f*(.775+.17*strength),rush)
	var ch=Basis(garden.tilt.x,-garden.tilt.z,garden.tilt.y)
	sign_at(sky,garden.center-garden.tilt.y*.73,ch,5.19+2.49*modal,-t*.617,f*(.108+.24*rush+modal*.62)*smoothstep(2.61,4.39,t),modal)
	if t<4.81:rise(t,garden.center.y)
	else:
		for s in streams:s.hide()
	raised=smoothstep(5.78,7.31,t)*(1.-fall)
	wall.visible=raised>.003
	if not wall.visible:return
	var m=wall.material_override
	var flash=exp(-maxf(.0,t-6.58)*2.21)
	var eye=Vector2(fx.eye.x,fx.eye.z).normalized()
	m.set_shader_parameter("clock",t);m.set_shader_parameter("raised",raised)
	m.set_shader_parameter("surge",flash);m.set_shader_parameter("eye",eye)
	m.set_shader_parameter("impact_at",impact_at);m.set_shader_parameter("impact_age",impact_age)
	for i in 14:
		var a=TAU*i/14.+.082*t
		var top=raised*(1.32+flash*6.76+.25*sin(t+i))
		var b=Vector3(sin(a),0.,cos(a))
		var vis=1.-smoothstep(.42,.77,Vector2(b.x,b.z).dot(eye))
		var base=b*(radius-.03)+UP*.32
		fx.ray(base,base+UP*top,.063+flash*.14,fx.ICE,raised*(.45+flash*.41)*vis)
		fx.arc(UP*(.325+.14*sin(a*2.+t)),X,Z,radius-.125,a,.55,.086,fx.ICE,raised*.73,13)
	if t<7.5:
		var r=4.8+(radius-4.8)*smoothstep(5.48,6.53,t)
		fx.arc(UP*.347,X,Z,r,.0,TAU,.127,fx.GOLD,raised*(1.-smoothstep(6.72,7.5,t)),116,false)
