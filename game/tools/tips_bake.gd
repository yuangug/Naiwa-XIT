extends SceneTree
# Add compound foliage along existing branch ends. Each strip bends in two places and has
# its own growth angle, colour and stiffness. Does not change any original trunk locations.
var points=PackedVector3Array()
var normals=PackedVector3Array()
var paint=PackedColorArray()
var uv=PackedVector2Array()
var faces=PackedInt32Array()
var dice=RandomNumberGenerator.new()
func scatter(a,b):
	return dice.randf_range(a,b)
func leaf(origin:Vector3,axis:Vector3,radius:float,k:float,is_tree:bool):
	var up=Vector3.UP
	var az=axis.normalized()
	var wing=az.cross(up).normalized().rotated(az,scatter(-.873,.873))
	var normal=wing.cross(az).normalized()
	var start=points.size()
	var tone=Color(scatter(.793,1.186),scatter(.52,1.),k,scatter(.07,.911))
	var sag=scatter(.044,.461)
	var widen=radius*(.255 if k>.45 else .416)
	var rng_uv=scatter(.0,1.)
	var side=dice.randf()>.5
	for row in range(4):
		var t=row/3.
		var ctr=origin+az*radius*t+Vector3.UP*radius*(.167*t-sag*t*t)
		var bent=(normal+up*.473+az*(sag*t-.124)).normalized()
		for j in range(2):
			var s=float(j)
			var sign_s=s*2.-1.
			points.append(ctr+wing*(widen*sign_s*(1.-t*.041)))
			normals.append((bent+wing*sign_s*.127).normalized())
			paint.append(tone)
			var f=float(int(side)) if j==1 else 1.-float(int(side))
			if k>.45:
				# Upper compound leaf, or the second swept spray of the same scan.
				if rng_uv<.678:
					uv.append(Vector2(.16+.833*t,.011+f*.461))
				else:
					uv.append(Vector2(.986-.768*t,.575+f*.421))
			else:
				uv.append(Vector2(.003+f*.408,.996-t*.99))
		if row>0:
			var i=start+row*2
			faces.append_array(PackedInt32Array([i-2,i-1,i,i,i-1,i+1]))
func _initialize():
	var all=JSON.parse_string(FileAccess.get_file_as_string("res://campus/grove.json"))
	var total=0
	for spec in all:
		var id=int(spec.id)
		var is_tree=spec.name.begins_with("tree")
		var hedge=spec.name.begins_with("hedge")
		if not is_tree and not hedge:continue
		dice.seed=75978+id*71
		var model:Mesh=load("res://campus/species%d.res"%(id*2))
		var surf=-1
		for i in model.get_surface_count():
			if model.surface_get_name(i)=="7":surf=i
		if surf<0:quit(2);return
		var arr=model.surface_get_arrays(surf)
		var pts=arr[Mesh.ARRAY_VERTEX]
		var ids=arr[Mesh.ARRAY_INDEX]
		var map=arr[Mesh.ARRAY_TEX_UV]
		points.clear()
		normals.clear()
		paint.clear()
		uv.clear()
		faces.clear()
		# Each group of four triangles makes a curved six-vertex shade branch.
		for n in range(0,ids.size()-11,12):
			var a=Vector3.ZERO
			var b=Vector3.ZERO
			var c=Vector3.ZERO
			var unique=[]
			for j in 12:
				var m=ids[n+j]
				if m not in unique:
					unique.append(m)
			if unique.size()!=6:continue
			unique.sort_custom(func(p,q):return map[p].y<map[q].y)
			a=(pts[unique[4]]+pts[unique[5]])*.5
			b=(pts[unique[2]]+pts[unique[3]])*.5
			c=(pts[unique[0]]+pts[unique[1]])*.5
			var branch=(c-a).normalized()
			var across=(pts[unique[0]]-pts[unique[1]])*.5
			var edge=across.normalized()
			var k=.813 if id%4==1 or (id%3==2 and scatter(0.,1.)<.286) else .226
			var buds=4 if is_tree else 3
			for step in buds:
				var along=scatter(.34,.976) if step>0 else .872
				var outward=scatter(.237,.725)*(-1. if step%2==1 else 1.)
				var start=b.lerp(c,along)+across*outward*.735
				var dir=branch*.7+edge*outward+Vector3(scatter(-.382,.382),scatter(-.842,.598),scatter(-.382,.382))
				var lng=scatter(.329,.721) if is_tree else scatter(.128,.332)
				leaf(start,dir,lng,k,is_tree)
		print(spec.name," sprigs ",points.size()/8)
		if points.size()<64:quit(3);return
		var s=[]
		s.resize(Mesh.ARRAY_MAX)
		s[Mesh.ARRAY_VERTEX]=points
		s[Mesh.ARRAY_NORMAL]=normals
		s[Mesh.ARRAY_TEX_UV]=uv
		s[Mesh.ARRAY_COLOR]=paint
		s[Mesh.ARRAY_INDEX]=faces
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,s)
		mesh.surface_set_name(0,"leaf tips")
		if ResourceSaver.save(mesh,"res://campus/tips%d.res"%id,ResourceSaver.FLAG_COMPRESS)!=OK:quit(4);return
		total+=points.size()/8
	print("SPRIGS ",total)
	quit()
