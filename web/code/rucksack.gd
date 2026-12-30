extends RefCounted
# Stitched, rounded campus bags. One shared mesh per body fit. All coordinates in metres.
var st:SurfaceTool
var chest:float
var width:float
var top:float
var depth:float
var cloth:Color
var dark:Color
static func curve(x):
	return signf(x)*pow(absf(x),.594)
func patch(p:Vector3,q:Vector3,r:Vector3,s:Vector3,col:Color):
	st.set_color(col)
	for v in [p,q,r,r,s,p]:st.add_vertex(v)
func shape(base:Vector3,x:float,h:float,d:float,col):
	var faces=[]
	for line in [[-.49,.64],[-.482,.858],[-.427,.973],[-.287,.996],[.149,1.],[.341,.939],[.438,.797],[.489,.529],[.5,.27]]:
		var yy=h*line[0]
		var rad=line[1]
		var points=[]
		for i in 18:
			var a=TAU*i/18.
			points.append(base+Vector3(x*rad*curve(cos(a)),yy,d*rad*curve(sin(a))+.037*yy))
		faces.append(points)
	for j in range(faces.size()-1):
		for i in 18:
			var k=(i+1)%18
			patch(faces[j][i],faces[j+1][i],faces[j+1][k],faces[j][k],col*(.92+.08*float(j)/8.))
	for j in [0,faces.size()-1]:
		for i in range(1,17):patch(faces[j][0],faces[j][i],faces[j][i+1],faces[j][0],col)
func tape(points:Array,half:float,col:Color,basis=Vector3.RIGHT):
	var before=[]
	for j in points.size():
		var dir=points[mini(j+1,points.size()-1)]-points[maxi(0,j-1)]
		var side=dir.normalized().cross(basis).normalized()
		var current=[]
		for z in [-1.,1.]:
			for x in [-1.,1.]:current.append(points[j]+half*x*basis+.004*z*side)
		if j>0:
			for ab in [[0,1],[1,3],[3,2],[2,0]]:
				var a=ab[0]
				var b=ab[1]
				patch(before[a],before[b],current[b],current[a],col)
		before=current
func create(small:bool,style:int):
	st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	cloth=Color(["#3d5367","#977e64","#454648","#5b4e47","#284240","#2c3445"][style%6]).srgb_to_linear()
	dark=cloth*.55
	top=.316 if small else .349
	depth=-.159 if small else -.143
	width=.135 if small else .151
	chest=.171 if small else .196
	var center=Vector3(.0,.036,depth)
	shape(center,width,.409,.079,cloth)
	shape(center+Vector3(0.,-.083,-.074),width*.831,.19,.052,cloth*1.118)
	for side in [-1.,1.]:
		var u=side*(.092 if small else .115)
		var f=side*.164
		var s=top
		var path=[Vector3(u,s*.467,depth),Vector3(u,s*.827,-.101),Vector3(u,s*.954,-.058),Vector3(u,s*.999,.024),Vector3(u,s*.972,.079),Vector3(u,s*.831,chest*.77),Vector3(u,s*.568,chest-.006),Vector3(u*.977,s*.38,chest),Vector3(u*.994,.036,chest),Vector3(f,-.018,.122),Vector3(f,-.027,.057),Vector3(f,-.084,-.048),Vector3(u,-.097,depth)]
		tape(path,.019,cloth)
		tape([Vector3(u-.012,.068,chest+.002),Vector3(u+.012,.068,chest+.002)],.011,dark,Vector3.UP)
		tape([Vector3(u,.169,depth-.031),Vector3(u,.118,depth-.067),Vector3(u*.873,.05,depth-.084)],.004,dark)
	# Piping, zip pull, loop, stitched badge and bottle pocket.
	tape([Vector3(-.056,.211,depth),Vector3(-.041,.261,depth),Vector3(0.,.273,depth),Vector3(.041,.261,depth),Vector3(.056,.211,depth)],.009,dark,Vector3.FORWARD)
	tape([Vector3(-.103,.011,depth-.104),Vector3(-.076,.011,depth-.12),Vector3(.061,.011,depth-.121),Vector3(.102,.011,depth-.105)],.004,dark,Vector3.UP)
	tape([Vector3(-.061,.011,depth-.121),Vector3(-.058,-.023,depth-.129)],.005,Color(.39,.4,.43))
	shape(Vector3(0.,.131,depth-.076),.022,.019,.005,Color(.46,.366,.26))
	st.index()
	st.generate_normals()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.867
	mat.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	st.set_material(mat)
	return st.commit()
