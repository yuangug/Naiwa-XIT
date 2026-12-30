extends RefCounted
# Joined mesh for all parts sharing a joint. Distances here use millimetres.
const Formats=preload("res://code/br_modes.gd")
static var cache={}
static var mat
var builder
var palette
var team_color
var depth=.0
const BLACK="#1c252c"
const BAND="#303c40"
const EDGE="#697570"
const GLASS="#235461"
const SNAP="#a1a99f"
const WHITE="#eaf6f1"
const ICE="#80eddf"
const MARINE="#1160a5"
const NAVY="#143c67"
func start():
	builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
func face(a,b,c):
	builder.add_index(a);builder.add_index(b);builder.add_index(c)
func vertex(p,n,col,f):
	builder.set_color(col)
	builder.set_normal(n)
	builder.set_uv(Vector2(f,0.))
	builder.add_vertex(p*.001)
var verts=0
func ring(origin,axes,rot,rows,cols,col,f,flat):
	var begin=verts
	var color=Color(col) if col is String else col
	for i in rows:
		var a=PI*(float(i)/(rows-1)-.5)
		for j in cols:
			var theta=TAU*j/cols
			var norm=Vector3(cos(a)*cos(theta),sin(a),cos(a)*sin(theta))
			var v=Vector3.ZERO;var n=Vector3.ZERO
			for k in 3:
				v[k]=signf(norm[k])*pow(absf(norm[k]),flat)
				n[k]=signf(norm[k])*pow(absf(norm[k]),2.-flat)
			vertex(origin+rot*(axes*v),rot*(n/axes).normalized(),color,f)
			verts+=1
			if i>0:
				var lo=begin+(i-1)*cols
				var u=lo+j;var w=lo+(j+1)%cols
				face(u,w,u+cols);face(u+cols,w,w+cols)
func pill(x,y,z,w,h,d,c,r=.31,rx=.0,ry=.0,rz=.0,metal=.0):
	ring(Vector3(x,y,z),Vector3(w,h,d)*.5,Basis.from_euler(Vector3(rx,ry,rz)),7 if r<.68 else 11,12 if r<.65 else 24,c,metal,r)
func build_head(whale):
	if whale:
		# A constellation diving hood, twin water jets and a broad white mouth.
		pill(0,110,-41,298,231,350,MARINE,.85)
		pill(0,87,-51,301,77,361,WHITE,.94)
		pill(0,91,87,229,17,104,NAVY,.86)
		for j in [-1.,1.]:
			pill(j*110,137,57,35,44,34,NAVY,.94)
			pill(j*110,141,73,14,14,8,WHITE,.94)
			pill(j*100,109,92,25,10,9,"#ff9588",.96)
			pill(j*145,46,-74,59,122,172,MARINE,.81,.23,0.,.42*j)
			pill(j*134,5,-37,39,73,98,ICE,.84)
			pill(j*32,247,-44,27,98,31,ICE,.96,0.,0.,-.62*j)
			pill(j*77,271,-44,53,28,30,"#d1f6ff",.98,0.,0.,-.36*j)
		return
	pill(0,96,-28,249,167,294,palette,.84,.11)
	pill(0,67,-32,252,34,296,BLACK,.56,.076)
	pill(0,78,-30,255,14,298,EDGE,.68,.074)
	pill(0,70,92,194,16,92,BAND,.5,-.064)
	pill(0,74,110,62,42,17,BLACK,.23)
	pill(0,75,121,34,18,6,GLASS,.21,0.,0.,0.,2.)
	pill(0,78,125,26,3,2,ICE,.4)
	for j in [-1.,1.]:
		pill(109*j,19,-43,45,98,78,BLACK,.71)
		pill(127*j,21,-42,24,75,61,palette,.59)
		pill(138*j,22,-42,9,43,41,BAND,.8)
		pill(118*j,82,-29,12,22,109,BAND,.38,.12)
		pill(120*j,86,-13,11,9,36,team_color)
		pill(j*43,150,-31,11,31,123,BAND,.58)
		for zz in [-62,-5]:pill(j*125,82,zz,6,8,8,SNAP,.84)
	pill(-115,-10,6,8,11,107,BLACK,.58,.32)
	pill(-88,-34,82,84,9,9,BLACK,.91,.0,-.69)
	pill(-49,-34,105,36,18,21,BLACK,.69)
func build_vest(whale):
	var core=MARINE if whale else palette
	var dark=NAVY if whale else BLACK
	var strap=WHITE if whale else BAND
	pill(0,0,0,338,320,260,dark,.53)
	pill(0,24,72,324,301,139,core,.34)
	pill(0,9,-158,300,390,162,dark,.42)
	pill(0,12,-207,272,348,104,core,.4)
	pill(0,-51,-257,244,153,48,dark,.45)
	pill(0,-45,-270,218,119,35,palette,.44)
	pill(0,160,-198,118,61,41,dark,.54)
	for j in [-1.,1.]:
		var x=j*117
		pill(x,138,-12,65,182,195,dark,.52,.08,.0,-j*.093)
		pill(x,115,77,68,168,74,strap,.42,-.21)
		pill(x,87,120,59,132,39,core,.29,-.21)
		pill(x,77,140,64,38,15,dark,.31)
		pill(x,77,149,51,20,9,EDGE)
		pill(x,77,155,31,13,6,dark)
		pill(x,118,138,41,11,6,team_color)
		pill(x,25,-252,21,290,19,strap)
		pill(x,11,-261,31,46,19,dark)
		for y in [-111,-67,-24,21]:
			pill(j*165,y,4,21,27,145,strap,.37)
	for y in [14,56,98]:
		pill(0,y,142,177,19,10,strap)
		for x in [-63,-28,28,63]:pill(x,y,149,6,15,3,EDGE)
	for i in 4:
		var x=(i-1.5)*74.
		pill(x,-81,142,68,134,66,dark,.38)
		pill(x,-97,171,68,82,27,core,.26)
		pill(x,-54,173,71,49,30,strap,.31)
		pill(x,-49,190,49,6,4,EDGE)
		pill(x,-80,189,19,29,9,dark)
		pill(x,-77,195,9,9,4,SNAP,.86)
	pill(0,99,151,107,47,14,dark)
	pill(0,98,160,90,30,4,team_color)
	for j in [-1.,1.]:pill(12*j,98,164,23,7,3,dark,.29,0.,0.,-.5*j)
	if whale:
		for j in [-1.,1.]:
			pill(j*133,-31,-228,161,260,67,MARINE,.9,.23,.0,-j*.49)
			pill(j*128,-40,-252,94,169,45,ICE,.96,.23,.0,-j*.49)
			pill(j*71,-154,-344,178,91,65,MARINE,.9,.42,0.,j*.39)
		pill(0,-78,-290,84,185,92,NAVY,.89,.63)
func mount(body,id,team,head):
	var whale=id==9
	var key=Vector3i(id,team,int(head))
	if not mat:
		mat=ShaderMaterial.new();mat.shader=preload("res://code/br_fabric.gdshader")
	if not cache.has(key):
		start();verts=0
		palette=Color(Formats.COATS[id]).darkened(.24) if not whale else Color(MARINE)
		team_color=Formats.color_for(team) if team>=0 else Color("#d3b47d")
		if head:build_head(whale)
		else:build_vest(whale)
		var mesh=builder.commit()
		mesh.surface_set_material(0,mat)
		cache[key]=mesh
	var attach=BoneAttachment3D.new()
	var bone="head" if head else "spine_03"
	body.skel.add_child(attach);attach.bone_name=bone
	var geo=MeshInstance3D.new();geo.mesh=cache[key];attach.add_child(geo)
	var rest=body.skel.get_bone_global_rest(body.bones[bone]).origin
	if head:
		geo.position=Vector3(0.,body.peak-rest.y-.133,.009)
	else:
		var neck=body.skel.get_bone_global_rest(body.bones.neck_01).origin
		geo.position=Vector3(0.,neck.y-rest.y-.205,-rest.z+.014)
		geo.scale=Vector3(.95 if body.female else 1.04,.96 if body.female else 1.,1.03)
