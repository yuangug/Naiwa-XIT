extends MeshInstance3D
# One batch for the broken granite ring, inner bed, fallen porcelain and water.
# A stable seed keeps the settled debris identical on reconnect and on mobile.
const MAT=preload("res://lotus_battle/basin.gdshader")
const UP=Vector3.UP
const SLAB=.151
var rng=RandomNumberGenerator.new()
var st=SurfaceTool.new()
var origin2=Vector2.ZERO
var timing=Vector2.ZERO
var m=ShaderMaterial.new()
var settled=false

func r(a,b):return rng.randf_range(a,b)
func polar(a):return Vector3(cos(a),0.,sin(a))
func bind(p:Vector3,delay,height):
	origin2=Vector2(p.x,p.z)
	timing=Vector2(delay,height)
func tri(a:Vector3,b:Vector3,c:Vector3,col:Color):
	var normal=(c-a).cross(b-a)
	if normal.length_squared()<=.000000000001:return
	st.set_normal(normal.normalized())
	st.set_uv(origin2);st.set_uv2(timing);st.set_color(col)
	st.add_vertex(a);st.add_vertex(b);st.add_vertex(c)
func face(a,b,c,d,col):
	tri(a,b,c,col);tri(a,c,d,col)
func stone(a:float,b:float,inner:float,outer:float,off:Vector3,dt:float,h:float,tint:float):
	var height=SLAB+off.y
	var ia=polar(a+r(-.006,.001))*inner+off
	var ib=polar(b+r(.0,.009))*inner+off
	var oa=polar(a+r(-.006,.007))*outer+off
	var ob=polar(b+r(-.003,.004))*outer+off
	var corner=[ia,oa,ob,ib]
	var center:Vector3=(ia+ib+oa+ob)*.25
	var upper=[];var edge=[];var lower=[]
	var tilt=r(-.072,.072)
	for p in corner:
		var top=p+UP*(SLAB+h+r(-.015,.012)+tilt*(p-center).dot(polar(a)))
		upper.append(top.lerp(center+UP*(SLAB+h),.067))
		edge.append(top-UP*.019)
		lower.append(Vector3(p.x,SLAB-.023,p.z))
	bind(center,dt,r(.21,.83)+off.y*2.)
	var bright=Color(.398,.371,.329,.61)*tint
	var wall=Color(.164,.158,.15,.32)*tint
	face(upper[0],upper[1],upper[2],upper[3],bright)
	for i in 4:
		var j=(i+1)%4
		face(upper[i],upper[j],edge[j],edge[i],bright*.85)
		face(edge[i],edge[j],lower[j],lower[i],wall)
	face(lower[3],lower[2],lower[1],lower[0],wall)
func spill(p:Vector3,rx:float,rz:float):
	bind(p,-12.,.0)
	var count=42
	var v=[]
	for i in count:
		var a=float(i)*TAU/count
		var f=1.+.14*sin(a*3.)+.049*cos(7.*a)+r(-.05,.05)
		v.append(p+Vector3(cos(a)*rx,.0,sin(a)*rz)*f)
	for i in count:tri(p,v[i],v[(i+1)%count],Color(.034,.089,.1,0.))
func shard(pos:Vector3,l:float,w:float,h:float,a:float,white:bool):
	var dir=polar(a)
	var side=UP.cross(dir)
	var tip=pos+dir*l*.61+UP*h*.32
	var rear=pos-dir*l*.39+UP*h*.28
	var mid=pos+UP*h
	var v=[rear-side*.21*w, pos-side*w*.62+UP*h*.62, tip-side*.27*w,
		tip+dir*r(-.175,.169)*l+side*.19*w+UP*h*.26, pos+side*w*.53+UP*h*.83,rear+side*w*.31]
	var col=(Color(.679,.72,.694,.96) if white else Color(.273,.245,.215,.43))*r(.64,1.14)
	bind(pos,r(.04,.57),r(.76,2.49) if white else r(.14,1.27))
	for j in v.size():
		var v1=v[j];var v2=v[(j+1)%v.size()]
		tri(v1,mid,v2,col)
		tri(v1,v2,pos-UP*.02,col*.59)
func build():
	name="BrokenWhiteLotus"
	position=Vector3(35.512314,-2.95,109.45903)
	rng.seed=75260763
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	m.shader=MAT
	st.set_material(m)
	# The original surveyed 12.77 m basin, with three blown-out gaps.
	for row in 2:
		var count=46 if row==0 else 39
		for i in count:
			var a=(float(i)+row*.411)*TAU/count
			var k=sin(3.*a+.854)+.27*sin(7.*a)
			if k>(.834 if row==0 else .68) or rng.randf()<.128:continue
			var delta=r(.012,.12) if k<.432 else r(.15,.68)
			var off=polar(a)*delta+UP*(r(.0,.047) if k<.68 else r(.0,.123))
			var low=5.944 if row==0 else 5.413
			stone(a+.003,a+(TAU/count)-r(.003,.024),low,low+.427,off,r(.192,.493),r(.092,.214) if row==0 else r(.04,.111),r(.58,1.16))
	# Dark stone bed. Its fractured radial pieces are held down, even in the initial burst.
	for i in 47:
		var a=TAU*i/47.
		var b=TAU*(i+1)/47.
		var cells=[.056,1.49,2.737,4.09,5.574]
		for j in 4:
			var lo=cells[j]+r(.014,.05);var hi=cells[j+1]-r(.017,.06)
			var shift=UP*(SLAB+r(.003,.013))
			var pa=polar(a+.002)
			var pb=polar(b-.002)
			bind(pa*(lo+hi)*.5,-12.,.0)
			face(pa*lo+shift,pa*hi+shift,pb*hi+shift,pb*lo+shift,Color(.104,.119,.121,.542)*r(.61,1.11))
	for i in 6:
		var p=polar(i*2.334)*[.12,2.2,2.91,3.61,4.24,4.659][i]
		p.y=SLAB+.017+.0014*i
		spill(p,r(.71,1.57),r(.574,1.337))
	for j in 222:
		var a=r(0.,TAU)
		var radius=pow(rng.randf(),.65)*6.87
		var p=polar(a)*radius+UP*(SLAB+.019)
		var porcelain=j<45
		var length0=(r(.496,1.731) if porcelain else r(.074,.52))
		shard(p,length0,length0*r(.27,.676),length0*r(.096,.278),a+r(-2.6,2.6),porcelain)
	mesh=st.commit()
	st=null
	extra_cull_margin=5.
func advance(t:float):
	if settled:return
	m.set_shader_parameter("clock",maxf(.0,t))
	if t>3.2:settled=true
