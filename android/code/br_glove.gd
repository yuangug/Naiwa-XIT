extends RefCounted
const RUBBER=Color("#22272a")
const LEATHER=Color("#383a36")
const PALM=Color("#47483f")
const FABRIC=Color("#59594b")
const SLATE=Color("#3d494c")
const TRIM=Color("#71694f")
const STITCH=Color("#978b6b")
const TAG=Color("#c1954b")
const RIP=Color("#2b3030")
const SOLE=Color("#202427")
var paint=ShaderMaterial.new()
var st
var cache={}
var profile=0
# The selection follows the actual viewed player, also while spectating.
const Looks=preload("res://code/br_modes.gd")
var skin=0
var parts=[]
var building_hand=false
func set_skin(which):
	var next=clampi(int(which),0,Looks.MODELS.size()-1)
	if skin==next:return
	skin=next
	for i in range(parts.size()-1,-1,-1):
		var spec=parts[i]
		var node=spec[0].get_ref()
		if node==null or node.is_queued_for_deletion():
			parts.remove_at(i)
		else:
			node.mesh=geometry(spec[1],spec[2])

# Use the same finger animation and attachment points, but remove the
# knuckle guards and padding for the character's slender hands.
func hand_tone(c):
	var base=Color("#eed4c8") if skin==10 else Color("#e6e5eb")
	if c==PALM:return base.darkened(.055)
	if c==FABRIC:return base.lerp(Color("#fde4dc"),.22 if skin==10 else .0)
	return base
func polar(a,r,z):
	return Vector3(cos(a)*r,sin(a)*r,z)
func facing(a):
	return Vector3(cos(a),sin(a),0.)
func ring(z,r,half,c):
	tube([[0,0,z-half,r-1.],[0,0,z-half*.53,r],[0,0,z+half*.53,r],[0,0,z+half,r-1.]],c,32,2.)

# Satin skirt or cuff, with independently waved hem and contrasting edge.
func drape(track,c,pleats,seg):
	var prior=[]
	for row in track:
		var rim=[]
		for j in seg:
			var a=TAU*j/seg
			var phase=a*pleats+row[3]
			var rad=row[1]+row[2]*cos(phase)
			var n=facing(a)+facing(a+PI*.5)*(row[2]*pleats*sin(phase)/rad)
			n.z=row[4]
			var p=polar(a,rad,row[0]+row[5]*sin(phase+.6))
			rim.append([p,n.normalized(),c.darkened(maxf(.0,-cos(phase))*.09)])
		if not prior.is_empty():
			for j in seg:
				var k=(j+1)%seg
				for v in [prior[j],rim[j],rim[k],prior[j],rim[k],prior[k]]:
					vertex(v[0],v[1],v[2],1.)
		prior=rim
func crystal(a,z,r,w,h,depth,c):
	var normal=facing(a)
	var lateral=facing(a+PI*.5)
	var center=polar(a,r,z)
	var facets=[]
	for j in 8:
		var t=TAU*float(j)/8.
		var side=absf(cos(t))+absf(sin(t))*.67
		facets.append((lateral*(cos(t)*w)+Vector3.BACK*(sin(t)*h))/side)
	for j in 8:
		var l=facets[j];var q=facets[(j+1)%8]
		var normal3=(q-l).cross(normal*depth-l).normalized()
		if normal3.dot(normal)<0.:normal3=-normal3
		var shade=c.lightened(.17*(j%3))
		for pos in [l,q,normal*depth]:vertex(center+pos,normal3,shade,2.)
func dragon_sleeve():
	# Bare wrist, white-metal lozenge bracelet, amethyst cabochons and
	# lavender bell sleeves inspired by the two-tone dress and wing trim.
	var silk=Color("#cec2ed")
	var edge=Color("#ece7f8")
	var metal=Color("#b39cba")
	var gold=Color("#d5bb8f")
	var violet=Color("#73509e")
	tube([[0,0,-15,22,20],[0,0,3,28,25],[0,0,32,29,26],[0,0,72,33,32],[0,0,116,37,36]],Color("#eed4c8"),26)
	for z in [23.,40.]:ring(z,31.5,1.54,gold)
	for j in 10:
		var a=TAU*j/10.+PI*.5
		var b=a+PI*.1
		for k in [-1.,1.]:
			welt(polar(a,32,31.5),polar(b,32,31.5+k*9.5),edge,2.4)
			welt(polar(a,32,31.5),polar(a-PI*.1,32,31.5+k*9.5),metal,2.)
		crystal(a,31.5,32.,6.4,8.2,3.3,edge)
		crystal(a,31.5,33.8,4.8,6.5,4.2,violet)
	drape([[64,34,1,0,-.7,0],[70,44,2,.2,-.7,1],[78,48,4,.4,-.4,2],[104,49,4,.5,-.1,1],[160,52,4,1,-.08,2],[235,57,4,2,-.1,2],[339,63,5,2.9,-.06,0],[445,67,4,4,0,0]],silk,7,56)
	# A two-tone, scalloped hem above the bracelet.
	drape([[53,54,6,.1,.4,6],[57,53,5,.23,.3,5],[70,47,4,.32,.35,3],[81,46,3,.4,0,0]],edge,7,56)
	drape([[53,54.5,6,.1,.45,6],[55,54,5.5,.17,.35,5.5]],gold,7,56)
	for j in 7:
		var a=TAU*(float(j)/7.)+.05
		var braid=[]
		for k in 30:
			var t=float(k)/29.
			var radius=54.+10.*t
			var p=polar(a-(.4+2.52*t)/7.,radius,80.+t*259.)
			braid.append([p.x,p.y,p.z,1.6])
		tube(braid,edge,5,2.)
		crystal(a-.08,103.,53.,7.6,12.,3.,gold)
		crystal(a-.08,103.,54.5,5.5,9.,4.,violet)
		crystal(a-.13,129.,55.,3.7,4.,2.,edge)
func fish_sleeve():
	var navy=Color("#222047")
	var lace=Color("#e3dfe8")
	var blue=Color("#35315b")
	var pearl=Color("#e1c59d")
	tube([[0,0,-16,23,20],[0,0,0,30,27],[0,0,49,32,29],[0,0,90,33,33]],lace,26,1.)
	drape([[20,52,7,.17,.5,3],[24,51,7,.17,.52,3],[37,41,4,.12,.56,2],[46,34,2,0,.23,.5],[63,35,2,0,-.21,.5],[74,43,4,.3,-.45,1],[85,50,6,.4,-.62,2]],lace,12,72)
	drape([[40,39,1,0,0,0],[43,40,1,0,0,0],[63,40,1,0,0,0],[66,38,1,0,0,0]],navy,6,36)
	for z in [44.,62.]:ring(z,41.,1.,blue)
	drape([[65,34,0,0,0,0],[78,42,1,.2,-.2,1],[106,46,2,.45,-.08,1],[188,52,1,1,-.04,1],[250,56,2,1.6,-.03,0],[445,62,2,2,0,0]],navy,6,36)
	for j in 6:
		var a=TAU*j/6.+PI*.5
		var p=polar(a,41.,53.)
		oval(p.x,p.y,p.z,4.8,4.8,4.8,pearl,2.)
		# The original sleeve's fine metallic cross embroidery.
		welt(polar(a,49.7,108),polar(a,52,139),pearl,1.14)
		welt(polar(a-.2,50.6,118),polar(a+.2,50.6,118),pearl,1.25)
		crystal(a,118,50.,3.,3.6,2.,pearl)

func _init():
	paint.shader=preload("res://code/br_fabric.gdshader")
func vertex(p,n,c,f):
	if skin>=9:
		var value=.61 if skin==10 else .69
		c=Color(c.r*value,c.g*value,c.b*value)
	st.set_normal(n);st.set_color(c);st.set_uv(Vector2(f,.0));st.add_vertex(p*.001)
func tube(track,c=LEATHER,seg=14,f=0.):
	var shaped=building_hand and skin>=9
	if shaped:
		c=hand_tone(c)
		f=0. if skin==10 else 1.
	var up=Vector3.UP
	var last_t=Vector3.ZERO
	var ends=[]
	for q in track:ends.append(Vector3(q[0],q[1],q[2]))
	var prior=[]
	for i in ends.size():
		var a=ends[maxi(i-1,0)]
		var b=ends[mini(i+1,ends.size()-1)]
		var t=(b-a).normalized()
		if i>0:up=Quaternion(last_t,t)*up
		if absf(t.dot(up))>.97:up=Vector3.RIGHT
		var side=t.cross(up).normalized()
		up=side.cross(t).normalized()
		last_t=t
		var p=ends[i]
		var r=track[i][3]
		var h=track[i][4] if track[i].size()>4 else r
		if shaped:
			r*=.86;h*=.87
		var row=[]
		for j in seg:
			var angle=TAU*j/seg
			var value=side*cos(angle)*r+up*sin(angle)*h
			var normal=(side*cos(angle)/maxf(r,.24)+up*sin(angle)/maxf(h,.24)).normalized()
			if i==0:normal=(normal-t).normalized()
			if i==ends.size()-1:normal=(normal+t).normalized()
			row.append([p+value,normal])
		if i>0:
			for j in seg:
				var k=(j+1)%seg
				for x in [prior[j],row[k],row[j],prior[j],prior[k],row[k]]:vertex(x[0],x[1],c,f)
		prior=row
func oval(x,y,z,rx,ry,rz,c=LEATHER,f=0.,t=0.):
	if building_hand and skin>=9:return
	var rings=[]
	for i in 11:
		var a=PI*(float(i)/10.-.5)
		rings.append([x+t*rz*sin(a),y,z+rz*sin(a),maxf(.032,rx*cos(a)),maxf(.032,ry*cos(a))])
	tube(rings,c,16,f)
func welt(a,b,c=STITCH,r=.49):
	if building_hand and skin>=9:return
	var path=[]
	for u in [0.,.09,.91,1.]:
		var p=a.lerp(b,u)
		path.append([p.x,p.y,p.z,.08 if u==0. or u==1. else r])
	tube(path,c,5)
func seam(a,b,c=STITCH):
	if building_hand and skin>=9:return
	var count=maxi(2,roundi(a.distance_to(b)/4.5))
	for j in count:
		welt(a.lerp(b,float(j)/count),a.lerp(b,(j+.58)/count),c)
func right_grip():
	# In the weapon's grip frame, +Z points back toward the player's wrist.
	tube([[25,6,75,.2],[26,5,66,26,29],[27,2,51,23,33],[26,1,35,24,39],[25,0,12,22,43],[26,1,-10,18,41],[26,1,-23,13,34],[28,2,-31,3,28]],PALM,24,1.)
	oval(38,2,22,12,35,41,LEATHER,1.,-.09)
	for j in 3:
		var y=(0 if profile in [3,4] else 10)-19*j
		var z=[[6.,18.,27.],[13.,21.,27.],[1.,11.,18.],[8.,24.,42.],[9.,24.,39.],[.0,14.,20.]][profile][j]
		var r=10.7-j*.72
		tube([[35,y,z+5,7.],[30,y,z-12,r],[26,y,z-24,r],[18,y,z-35,r*.92],[8,y,z-39,r],[-1,y,z-40,r*.88],[-12,y,z-37,r*.92],[-19,y,z-30,r*.84],[-21,y,z-20,7.],[-19,y,z-15,3.],[-17,y,z-13,.1]],LEATHER)
		oval(34,y,z-18,5.7,r*.88,12.,RUBBER)
		oval(5,y-.2,z-45,10.,r*.89,4.3,RIP)
		for k in [-1.,1.]:welt(Vector3(31,y+r*k,z-14),Vector3(13,y+r*.78*k,z-35),TRIM,.55)
	if profile in [3,4]:
		tube([[34,9,42,5],[30,24,35,18],[25,33,26,16],[14,39,19,14],[-2,42,17,13],[-14,39,12,12],[-22,32,4,12],[-25,20,-4,11],[-24,14,-14,9],[-22,12,-17,.5]],PALM)
		oval(-28,23,-1,5,11,9,RIP)
		return
	tube([[31,19,52,4],[26,22,41,17],[18,26,35,17],[3,29,34,15],[-9,31,26,13],[-21,38,18,12],[-27,42,1,11.5],[-23,43,-12,9.4],[-18,43,-17,.5]],PALM)
	oval(-27,43,5,6,9,15,RIP)
	seam(Vector3(43,-25,12),Vector3(40,-25,52))
	seam(Vector3(43,21,12),Vector3(40,24,52))
func trigger():
	if profile in [3,4]:
		tube([[30,16,6,5],[28,16,-12,11],[23,15,-28,11],[21,13,-41,10],[17,11,-56,9.7],[13,9,-71,8.7],[8,7,-78,8.3],[-1,6,-83,7.],[-5,6,-83,.5]],LEATHER)
		oval(26,15,-39,6,7,13,RIP)
		return
	tube([[35,27,4,6],[30,30,-10,12],[24,32,-24,10.6],[21,32,-38,10],[17,32,-52,9.7],[8,32,-66,9.2],[-1,32,-71,7.],[-6,32,-71,2.]],LEATHER)
	oval(25,35,-32,5.9,7.,14,SOLE)
	oval(8,33,-71,9.,8.,4.7,GRIP())
func GRIP():return RUBBER
func support(open=false):
	# Left hand under the fore-end. Knuckles, padded palm and independent thumb.
	tube([[-48,-35,75,1],[-45,-32,58,28,29],[-35,-25,42,34,30],[-18,-21,24,42,22],[-11,-18,5,44,21],[-13,-18,-19,38,19],[-10,-16,-35,29,15],[-6,-15,-43,7,8]],PALM,20,1.)
	oval(-34,-15,27,17,20,40,FABRIC,1.,-.32)
	for j in 4:
		var z=-33+j*21.
		var r=10.4 if j<3 else 9.2
		var dx=[3,5,2,-4][j]
		var reach=1. if not open else .28
		tube([[-13,-18,z,5.],[3,-23,z,10.7],[17+dx,-21,z,r],[29+dx,-14,z,r],[36+dx,-3,z,r*.96],[36+dx+14*(1.-reach),12,z,r*.88],[35+dx+21*(1.-reach),24,z,r*.95],[26+dx+36*(1.-reach),35 if j<3 else 29,z,r*.82],[16+dx+48*(1.-reach),40 if j<3 else 36,z,r*.59],[14+dx+52*(1.-reach),41 if j<3 else 38,z,.5]],LEATHER)
		oval(35+dx,-15,z,8.,9.,r*.85,RIP)
		oval(20+dx,-29,z,9.6,5.,r*.9,RUBBER)
		welt(Vector3(29+dx,-20,z+r),Vector3(36+dx,-2,z+r),TRIM)
	tube([[-50,-22,47,2.],[-41,-6,33,17],[-38,5,22,15],[-38,17,11,13],[-38,23,-8,11],[-34,25,-20,10.],[-28,26,-28,8],[-25,26,-31,.6]],FABRIC,18)
	oval(-45,16,8,7.,11.,18.,LEATHER)
	oval(-43,23,-13,5.,9.,12.,RIP)
	for j in 3:welt(Vector3(-50,13+j*3,14),Vector3(-50,13+j*3,3),RIP,1.)
	seam(Vector3(-49,-12,29),Vector3(-37,-9,-23))
	seam(Vector3(-44,-34,12),Vector3(-59,-27,45))
func wrinkle(a,z):
	var s=smoothstep(47.,78.,z)*(1.-smoothstep(230.,303.,z))
	var wave=z*.145+2.87*cos(a*2.+z*.023)+1.83*sin(a*3.-z*.018)
	var fold=3.4*sin(wave)+1.4*sin(wave*2.+.3)+1.21*sin(z*.22+5.*a)
	var weave=1.43*sin(a*7.+z*.043)+.78*cos(a*15.-.03*z)
	var r=30.+33.*(1.-exp(-maxf(0.,z-22.)*.012)) + s*(fold*.8+weave)
	var dr=smoothstep(252.,419.,z)
	return Vector3(r*cos(a)*(1.-.11*dr),r*sin(a)*(1.+dr*.05),z)
func sleeve():
	# +Z from hand toward elbow.
	var prior=[]
	var count=42
	for z in range(-15,446,4):
		var row=[]
		for j in count:
			var a=TAU*j/count
			var n=(wrinkle(a+.017,z)-wrinkle(a-.017,z)).cross(wrinkle(a,z+.09)-wrinkle(a,z-.09)).normalized()
			var c=Color(Looks.COATS[skin]).darkened(.195).lerp(RIP,(.06+.02*sin(z*.16+a*5.)))
			row.append([wrinkle(a,z),n,c])
		if not prior.is_empty():
			for j in count:
				var k=(j+1)%count
				for v in [prior[j],row[j],row[k],prior[j],row[k],prior[k]]:vertex(v[0],v[1],v[2],1.)
		prior=row
	for a in [1.86,1.93]:
		var line=[]
		for z in range(59,254,2):
			var point=wrinkle(a,z)+Vector3(cos(a),sin(a),0.)*.03
			line.append([point.x,point.y,point.z,1.1])
			if z%6==1:
				welt(point+Vector3.UP,wrinkle(a,z+3)+Vector3.UP,TRIM,.42)
		tube(line,RIP,6,1.)
	tube([[0,0,-4,34],[0,0,1,39],[0,0,4,40],[0,0,33,41],[0,0,41,38]],RUBBER,26)
	for i in [3.,31.]:tube([[0,0,i,40],[0,0,i+.9,41.1],[0,0,i+2.4,40.1]],TRIM,26)
	tube([[0,0,36,39],[0,0,44,44],[0,0,48,47],[0,0,59,46],[0,0,63,41]],LEATHER,24)
	oval(0,39,16,20,3,14,LEATHER)
	for x in range(-9,12,6):welt(Vector3(x,42,22),Vector3(x+4,42,12),TAG,1.1)
func geometry(id,type=0):
	profile=maxi(type,0)
	var idx=id+profile*8 if id<=1 else id
	idx+=64*(skin if id>=4 or skin>=9 else 0)
	if not cache.has(idx):
		building_hand=id<4
		st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match id:
			0:right_grip()
			1:trigger()
			2:support()
			3:support(true)
			_:
				if skin==10:dragon_sleeve()
				elif skin==9:fish_sleeve()
				else:sleeve()
		st.index()
		var a=st.commit()
		a.surface_set_material(0,paint)
		cache[idx]=a
		st=null
	return cache[idx]
func part(id,type=0):
	for j in range(parts.size()-1,-1,-1):
		if parts[j][0].get_ref()==null:parts.remove_at(j)
	var mesh=MeshInstance3D.new()
	parts.append([weakref(mesh),id,type])
	mesh.mesh=geometry(id,type);mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mesh.ignore_occlusion_culling=true
	return mesh
